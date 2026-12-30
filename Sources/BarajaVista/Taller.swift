import Baraja
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The cards, painted as they are needed, and the Spanish voice. Made once and shared by every screen.
@MainActor @Observable public final class Taller {
    public private(set) var cartas: [Carta] = []
    public private(set) var fallo: String?
    public private(set) var medidas: [String: Double] = [:]
    public private(set) var coleccion: Coleccion?
    private var chicas: [String: Pintura] = [:]
    private var grandes: [String: Pintura] = [:]
    @ObservationIgnored private var pintando: Set<String> = []
    /// Lemmas in the order they were last looked at, the most recent last.
    @ObservationIgnored private var usoChicas: [String] = []
    @ObservationIgnored private var usoGrandes: [String] = []
    @ObservationIgnored private var estampas: [String: Task<CGImage?, Never>] = [:]
    @ObservationIgnored private var usoEstampas: [String] = []
    @ObservationIgnored private lazy var voz = Voz()
    /// What the player has said and how well he remembers it: the more forgotten a word, the more worn its picture.
    public let diario = Diario()
    public private(set) var memoria: Memoria
    /// What explains the game, a little at a time.
    public let guia = Guia()
    /// No voice, for matches nobody is listening to. BARAJA_CALLADO=1 starts that way.
    public var callado = ProcessInfo.processInfo.environment["BARAJA_CALLADO"] == "1"
    /// Whether the player wants to hear the game. Kept from one day to the next.
    public var sonido = UserDefaults.standard.object(forKey: "sonido") as? Bool ?? true {
        didSet { UserDefaults.standard.set(sonido, forKey: "sonido"); if !callado { if sonido { _ = voz } else { voz.calla() } } }
    }

    #if os(iOS)
    // A small picture is about 1.5 MB, a big one 4, a small finished card 1.7.
    static let cabenChicas = 30, cabenGrandes = 5, cabenEstampas = 24
    #else
    static let cabenChicas = 200, cabenGrandes = 4, cabenEstampas = 0
    #endif

    /// `pinta` starts painting every card at once.
    public init(pinta: Bool = true) {
        memoria = Memoria(diario.respuestas)
        do { let c = try Coleccion(); coleccion = c; cartas = c.cartas.filter { $0.ficha != true && $0.tipo != "Gramática" }; medidas = c.medidas } catch { fallo = "\(error)" }
        guard pinta else { return }
        // The model takes a moment to load, so it starts before anything is said.
        if sonido, !callado { _ = voz }
        #if os(iOS)
        // The first launch after an installation paints every small card and puts it on disk.
        Task { for c in cartas where !Self.enDisco(archivo(c)) { _ = await estampa(c); try? await Task.sleep(for: .milliseconds(30)) } }
        #else
        for c in cartas { _ = pintura(c) }
        #endif
    }

    /// The picture, at the size for a table or a shelf, or for an open card. The first call starts painting it, and the view that asked is drawn again when it is ready.
    public func pintura(_ c: Carta, grande: Bool = false) -> Pintura? {
        if grande { Self.usa(c.clave, &usoGrandes) } else { Self.usa(c.clave, &usoChicas) }
        pinta(c, grande: grande)
        return grande ? grandes[c.clave] ?? chicas[c.clave] : chicas[c.clave]
    }

    /// A worn copy looks nearly lost, however well its word is known.
    private func desgaste(_ c: Carta) -> Double { c.gastada == true ? 0.92 : memoria.desgaste(c.lema) }

    private static func usa(_ l: String, _ uso: inout [String]) {
        if uso.last != l { uso.removeAll { $0 == l }; uso.append(l) }
    }

    private func pinta(_ c: Carta, grande: Bool) {
        guard let col = coleccion, pintando.insert("\(c.clave)\(grande)").inserted else { return }
        let desgaste = desgaste(c)
        Task.detached(priority: grande ? .userInitiated : .utility) {
            do {
                let p = try Pintura(col.arte(c), escala: grande ? 2 : 1.25, desgaste: desgaste)
                await MainActor.run { if grande { self.guarda(c.clave, p, &self.grandes, &self.usoGrandes, Self.cabenGrandes, grande) } else { self.guarda(c.clave, p, &self.chicas, &self.usoChicas, Self.cabenChicas, grande) } }
            } catch { await MainActor.run { self.fallo = "\(error)" } }
        }
    }

    /// Keeps a picture, and lets go of the ones not looked at for longest.
    private func guarda(_ l: String, _ p: Pintura, _ caja: inout [String: Pintura], _ uso: inout [String], _ caben: Int, _ grande: Bool) {
        caja[l] = p
        while uso.count > caben { let v = uso.removeFirst(); caja[v] = nil; pintando.remove("\(v)\(grande)") }
    }

    /// Writes an answer down, and restores or wears the picture of its word.
    public func anota(_ r: Respuesta) {
        diario.escribe(r, en: "formas.jsonl"); memoria.anota(r)
        guard r.intento == 1, r.clase != Respuesta.presentada, r.clase != Respuesta.jugada, let col = coleccion, let c = col.cartas.first(where: { $0.lema == r.carta }) else { return }
        grandes[c.lema] = nil; pintando.remove("\(c.lema)true"); estampas[c.lema] = nil
        guard chicas[c.lema] != nil else { return }
        // The old picture stays until the new one is dry.
        let desgaste = memoria.desgaste(c.lema)
        Task.detached(priority: .utility) {
            guard let p = try? Pintura(col.arte(c), escala: 1.25, desgaste: desgaste) else { return }
            await MainActor.run { if self.chicas[c.lema] != nil { self.chicas[c.lema] = p } }
        }
    }

    // MARK: his cards

    /// Records that a card was cast in a match, graduating it into future draft recall.
    func juega(_ c: Carta) {
        guard !memoria.jugadas.contains(c.lema), c.ficha != true, c.tipo != "Lugar", c.tipo != "Gramática" else { return }
        anota(Respuesta(carta: c.lema, clase: Respuesta.jugada, pedida: c.palabra, dada: "", bien: true, deMemoria: false, intento: 1, frase: ""))
    }
    /// Clears word-memory history and cached wear paintings while preserving matches, drafts and the card collection.
    func reiniciaMemoria() {
        diario.reiniciaMemoria()
        memoria = Memoria()
        chicas = [:]; grandes = [:]; pintando = []; usoChicas = []; usoGrandes = []; estampas = [:]; usoEstampas = []
    }
    /// The draft is over: its cards are his.
    func recoge(_ d: Draft) {
        diario.coleccion += d.tomas.map { Ejemplar($0.lema, gastada: $0.gastada) }
        diario.escribe(d, en: "drafts.jsonl")
    }
    /// One use of a worn card without a mistake. How many are still needed, or nil if he has no worn copy.
    func restaura(_ lema: String) -> Int? {
        var c = diario.coleccion
        guard let k = c.indices.filter({ c[$0].lema == lema && c[$0].gastada }).max(by: { c[$0].usos < c[$1].usos }) else { return nil }
        c[k].usos += 1
        let faltan = Ejemplar.paraRestaurar - c[k].usos
        if faltan == 0 {
            c[k].gastada = false; c[k].usos = 0
            if var d = diario.draft { d.restaura(lema); diario.draft = d }
        }
        diario.coleccion = c
        return faltan
    }

    // MARK: small finished cards

    /// The whole card, small, as one image: what a phone shows on the shelves. Painted once and then read from disk.
    func estampa(_ c: Carta) async -> CGImage? {
        Self.usa(c.clave, &usoEstampas)
        while usoEstampas.count > Self.cabenEstampas { estampas[usoEstampas.removeFirst()] = nil }
        if let t = estampas[c.clave] { return await t.value }
        let t = Task<CGImage?, Never> {
            let u = archivo(c), desgaste = desgaste(c)
            if let i = await Task.detached(operation: { Self.lee(u) }).value { return i }
            guard let col = coleccion, let p = try? await Task.detached(operation: { try Pintura(col.arte(c), escala: 1.25, desgaste: desgaste) }).value else { return nil }
            let i = autoreleasepool { let r = ImageRenderer(content: CartaView(c, p).background(Marco.mesa)); r.scale = 1.5; r.isOpaque = true; return r.cgImage }
            guard let i else { return nil }
            Task.detached(priority: .utility) { Self.escribe(i, u) }
            return i
        }
        estampas[c.clave] = t
        return await t.value
    }

    /// Named after the moment the app was built, so that a new version paints its cards again.
    private static let carpeta: URL = {
        let f = FileManager.default, raiz = f.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("estampas")
        let fecha = (try? f.attributesOfItem(atPath: Bundle.main.executablePath!)[.modificationDate] as? Date) ?? .distantPast
        let u = raiz.appendingPathComponent("\(Int(fecha.timeIntervalSince1970))")
        if !f.fileExists(atPath: u.path) { try? f.removeItem(at: raiz); try? f.createDirectory(at: u, withIntermediateDirectories: true) }
        return u
    }()
    /// One file for each of ten degrees of wear, so a card is painted again as its word fades.
    private func archivo(_ c: Carta) -> URL { Self.carpeta.appendingPathComponent("\(c.clave)-\(Int(desgaste(c) * 9.99)).jpg") }
    private static func enDisco(_ u: URL) -> Bool { FileManager.default.fileExists(atPath: u.path) }
    nonisolated private static func lee(_ u: URL) -> CGImage? {
        CGImageSourceCreateWithURL(u as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) }
    }
    nonisolated private static func escribe(_ i: CGImage, _ u: URL) {
        let d = NSMutableData()
        guard let w = CGImageDestinationCreateWithData(d, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(w, i, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        if CGImageDestinationFinalize(w) { try? d.write(to: u, options: .atomic) }
    }

    // MARK: the voice

    public func di(_ s: String, _ quien: Papel = .palabra) { if sonido, !callado { voz.di(s, quien) } }
    public func calla() { if !callado { voz.calla() } }
}
