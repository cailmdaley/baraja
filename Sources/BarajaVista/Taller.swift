import AVFoundation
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
    private var quietas: [String: Pintura] = [:]
    private var vivas: [String: Pintura] = [:]
    @ObservationIgnored private var pintando: Set<String> = []
    /// Lemmas in the order they were last looked at, the most recent last.
    @ObservationIgnored private var usoQuietas: [String] = []
    @ObservationIgnored private var usoVivas: [String] = []
    @ObservationIgnored private var estampas: [String: Task<CGImage?, Never>] = [:]
    @ObservationIgnored private var usoEstampas: [String] = []
    private let voz = Voz()
    /// What the player has said and how well he remembers it: the more forgotten a word, the more worn its picture.
    public let diario = Diario()
    public private(set) var memoria: Memoria
    /// No voice, for matches nobody is listening to. BARAJA_CALLADO=1 starts that way.
    public var callado = ProcessInfo.processInfo.environment["BARAJA_CALLADO"] == "1"

    #if os(iOS)
    // A still picture is 1.5 MB, a moving one 23 to 46 MB, a small finished card 1.7 MB.
    static let cabenQuietas = 30, cabenVivas = 3, cabenEstampas = 24
    #else
    static let cabenQuietas = 200, cabenVivas = 4, cabenEstampas = 0
    #endif

    /// `pinta` starts painting every card at once.
    public init(pinta: Bool = true) {
        memoria = Memoria(diario.respuestas)
        do { let c = try Coleccion(); coleccion = c; cartas = c.cartas.filter { $0.ficha != true }; medidas = c.medidas } catch { fallo = "\(error)" }
        guard pinta else { return }
        #if os(iOS)
        // The first launch after an installation paints every small card and puts it on disk.
        Task { for c in cartas where !Self.enDisco(archivo(c)) { _ = await estampa(c); try? await Task.sleep(for: .milliseconds(30)) } }
        #else
        for c in cartas { _ = quieta(c) }
        #endif
    }

    /// The still picture. The first call starts painting it, and the view that asked is drawn again when it is ready.
    public func quieta(_ c: Carta) -> Pintura? {
        Self.usa(c.lema, &usoQuietas); pinta(c, viva: false)
        return quietas[c.lema]
    }
    /// The moving picture, in the same way.
    public func viva(_ c: Carta) -> Pintura? {
        Self.usa(c.lema, &usoVivas); pinta(c, viva: true)
        return vivas[c.lema]
    }

    private static func usa(_ l: String, _ uso: inout [String]) {
        if uso.last != l { uso.removeAll { $0 == l }; uso.append(l) }
    }

    private func pinta(_ c: Carta, viva: Bool) {
        guard let col = coleccion, pintando.insert("\(c.lema)\(viva)").inserted else { return }
        let desgaste = memoria.desgaste(c.lema)
        Task.detached(priority: viva ? .userInitiated : .utility) {
            do {
                let p = try Pintura(col.arte(c), viva: viva, escala: viva ? 2 : 1.25, desgaste: desgaste)
                await MainActor.run { if viva { self.guarda(c.lema, p, &self.vivas, &self.usoVivas, Self.cabenVivas, viva) } else { self.guarda(c.lema, p, &self.quietas, &self.usoQuietas, Self.cabenQuietas, viva) } }
            } catch { await MainActor.run { self.fallo = "\(error)" } }
        }
    }

    /// Keeps a picture, and lets go of the ones not looked at for longest.
    private func guarda(_ l: String, _ p: Pintura, _ caja: inout [String: Pintura], _ uso: inout [String], _ caben: Int, _ viva: Bool) {
        caja[l] = p
        while uso.count > caben { let v = uso.removeFirst(); caja[v] = nil; pintando.remove("\(v)\(viva)") }
    }

    /// Writes an answer down, and restores or wears the picture of its word.
    public func anota(_ r: Respuesta) {
        diario.escribe(r, en: "formas.jsonl"); memoria.anota(r)
        guard r.intento == 1, let col = coleccion, let c = col.cartas.first(where: { $0.lema == r.carta }) else { return }
        vivas[c.lema] = nil; pintando.remove("\(c.lema)true"); estampas[c.lema] = nil
        guard quietas[c.lema] != nil else { return }
        // The old picture stays until the new one is dry.
        let desgaste = memoria.desgaste(c.lema)
        Task.detached(priority: .utility) {
            guard let p = try? Pintura(col.arte(c), viva: false, escala: 1.25, desgaste: desgaste) else { return }
            await MainActor.run { if self.quietas[c.lema] != nil { self.quietas[c.lema] = p } }
        }
    }

    // MARK: small finished cards

    /// The whole card, small, as one image: what a phone shows on the shelves. Painted once and then read from disk.
    func estampa(_ c: Carta) async -> CGImage? {
        Self.usa(c.lema, &usoEstampas)
        while usoEstampas.count > Self.cabenEstampas { estampas[usoEstampas.removeFirst()] = nil }
        if let t = estampas[c.lema] { return await t.value }
        let t = Task<CGImage?, Never> {
            let u = archivo(c), desgaste = memoria.desgaste(c.lema)
            if let i = await Task.detached(operation: { Self.lee(u) }).value { return i }
            guard let col = coleccion, let p = try? await Task.detached(operation: { try Pintura(col.arte(c), viva: false, escala: 1.25, desgaste: desgaste) }).value else { return nil }
            let i = autoreleasepool { let r = ImageRenderer(content: CartaView(c, p).background(Marco.mesa)); r.scale = 1.5; r.isOpaque = true; return r.cgImage }
            guard let i else { return nil }
            Task.detached(priority: .utility) { Self.escribe(i, u) }
            return i
        }
        estampas[c.lema] = t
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
    private func archivo(_ c: Carta) -> URL { Self.carpeta.appendingPathComponent("\(c.lema)-\(Int(memoria.desgaste(c.lema) * 9.99)).jpg") }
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

    public func di(_ s: String) { if !callado { voz.di(s) } }
}

/// The best voice from Spain on this machine.
@MainActor private final class Voz: NSObject, AVSpeechSynthesizerDelegate {
    private let voz = AVSpeechSynthesizer()
    override init() { super.init(); voz.delegate = self }

    /// Premium, then enhanced, then Mónica. The small robotic voices claim the same quality as she does, so they are left out.
    private static func mejor() -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "es-ES" && !$0.identifier.contains("eloquence") && $0.voiceTraits.isEmpty }
            .max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "es-ES")
    }

    func di(_ s: String) {
        #if os(iOS)
        // Heard with the ring switch off, over whatever music is playing.
        let a = AVAudioSession.sharedInstance()
        try? a.setCategory(.playback, mode: .spokenAudio, options: .duckOthers); try? a.setActive(true)
        #endif
        voz.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: s)
        u.voice = Self.mejor(); u.rate = 0.42
        voz.speak(u)
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}
