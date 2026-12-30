import Foundation

/// One form chosen, right or wrong: a small test of memory.
public struct Respuesta: Codable, Hashable, Sendable {
    public var carta: String
    /// What kind of choice it was: an article, a person of the verb, ser or estar…
    public var clase: String
    public var pedida: String, dada: String
    public var bien: Bool
    /// Typed whole, without seeing the forms.
    public var deMemoria: Bool
    /// 1 for the first try; only that one says anything about memory.
    public var intento: Int
    public var frase: String
    public var cuando: Date
    /// Cast in a match (graduates the word), recognition/listening (Stage 1), word typing (Stage 2), living grammar (Stage 3), and passing-pack flip.
    public static let presentada = "presentada", jugada = "jugada", reconoce = "reconoce", palabra = "palabra", forma = "forma", repaso = "repaso"
    public init(carta: String, clase: String, pedida: String, dada: String, bien: Bool, deMemoria: Bool, intento: Int, frase: String, cuando: Date = .now) {
        self.carta = carta; self.clase = clase; self.pedida = pedida; self.dada = dada; self.bien = bien; self.deMemoria = deMemoria; self.intento = intento; self.frase = frase; self.cuando = cuando
    }
}

/// Which draft recall stage a due card asks for next.
public enum Etapa: Int, Hashable, Sendable {
    /// Stage 1: recognize the word by ear (when sound is on) or from its Spanish name.
    case reconoce = 1
    /// Stage 2: produce the Spanish word (with article and accents) from its picture.
    case palabra = 2
    /// Stage 3: produce an inflected form in context (plural, verb conjugation, or ser/estar + agreement).
    case forma = 3
}

/// How well each word is remembered. Recall fades as exp(−t/S) since the last test; S, the stability, is in days.
public struct Memoria: Sendable {
    public struct Recuerdo: Sendable, Hashable {
        public var estabilidad: Double, desde: Date
        /// Recall right after the last test: full after a right answer, less after a wrong one.
        public var nivel: Double
        public func recuerda(_ t: Date) -> Double { nivel * exp(-max(0, t.timeIntervalSince(desde)) / 86400 / estabilidad) }
    }
    public private(set) var palabras: [String: Recuerdo] = [:]
    /// Words that have been cast in a match and graduated into draft recall.
    public private(set) var jugadas: Set<String> = []
    /// Highest draft recall stage passed for each word (1 = recognition, 2 = word, 3 = grammar form).
    private var superadas: [String: Int] = [:]
    /// How many Stage 3 grammar prompts a word has had, to rotate subjects cleanly.
    private var vecesForma: [String: Int] = [:]
    /// How hard the clues are, 1 to 3: three understood in a row raise it, two missed in a row lower it.
    public private(set) var nivelDePistas = 1
    private var racha = 0
    /// How far the ways of going to a place have come, 1 to 4: two said without a mistake raise it, two missed in a row lower it.
    public private(set) var nivelDeViaje = 1
    private var rachaDeViaje = 0
    public static let viaje = "viaje"
    private static let claveReto = "reto"
    public init(_ r: [Respuesta] = []) { for x in r { anota(x) } }

    public mutating func anota(_ x: Respuesta) {
        if x.clase == Self.viaje {
            rachaDeViaje = x.bien ? max(0, rachaDeViaje) + 1 : min(0, rachaDeViaje) - 1
            if abs(rachaDeViaje) == 2 { nivelDeViaje = min(4, max(1, nivelDeViaje + rachaDeViaje.signum())); rachaDeViaje = 0 }
            return
        }
        if x.clase == Respuesta.jugada { jugadas.insert(x.carta); return }
        if x.clase == Respuesta.presentada { return }
        guard x.intento == 1 else { return }
        if x.clase == "comprensión" {
            racha = x.bien ? max(0, racha) + 1 : min(0, racha) - 1
            if racha == 3 { nivelDePistas = min(3, nivelDePistas + 1); racha = 0 } else if racha == -2 { nivelDePistas = max(1, nivelDePistas - 1); racha = 0 }
        }
        let esReto = x.clase == Respuesta.reconoce || x.clase == Respuesta.palabra || x.clase == Respuesta.forma
        if esReto {
            jugadas.insert(x.carta)
            if x.clase == Respuesta.forma { vecesForma[x.carta, default: 0] += 1 }
            if x.bien {
                let nivel = x.clase == Respuesta.reconoce ? 1 : x.clase == Respuesta.palabra ? 2 : 3
                superadas[x.carta] = max(superadas[x.carta] ?? 0, nivel)
            }
        }
        let claves = esReto ? [x.carta, x.carta + "/" + x.clase, x.carta + "/" + Self.claveReto] : [x.carta, x.carta + "/" + x.clase]
        let inicialBien = x.clase == Respuesta.reconoce ? 0.5 : 1.0
        for k in claves {
            guard var m = palabras[k] else { palabras[k] = Recuerdo(estabilidad: x.bien ? inicialBien : 0.25, desde: x.cuando, nivel: x.bien ? 1 : 0.5); continue }
            // A right answer teaches more the closer the word was to being lost, and more when nothing prompted it.
            if x.bien { m.estabilidad *= 1 + 3 * (1 - m.recuerda(x.cuando)) * (x.deMemoria ? 1.5 : 1) } else { m.estabilidad = max(0.1, m.estabilidad * 0.4) }
            m.nivel = x.bien ? 1 : 0.5; m.desde = x.cuando
            palabras[k] = m
        }
    }
    /// The chance of remembering a word now; nil if it has never been tried.
    public func recuerda(_ carta: String, _ t: Date = .now) -> Double? { palabras[carta]?.recuerda(t) }
    /// The word itself is due: it has been cast in a match, and has not been recalled lately or may be slipping away.
    public func toca(_ carta: String, _ t: Date = .now) -> Bool { jugadas.contains(carta) && (palabras[carta + "/" + Self.claveReto]?.recuerda(t) ?? 0) < 0.9 }
    /// Which draft recall stage a due card asks for, or nil if it is unplayed or still fresh.
    public func etapa(_ c: Carta, _ t: Date = .now) -> Etapa? {
        guard toca(c.lema, t) else { return nil }
        switch superadas[c.lema] ?? 0 {
        case 0: return .reconoce
        case 1: return .palabra
        default: return c.tieneForma ? .forma : .palabra
        }
    }
    /// Highest draft recall stage already passed (0 = cast only, 1 = recognition, 2 = word, 3 = form).
    public func progreso(_ carta: String) -> Int { superadas[carta] ?? 0 }
    /// How many Stage 3 grammar prompts have been answered for this card.
    public func pasoForma(_ carta: String) -> Int { vecesForma[carta] ?? 0 }
    /// Worth turning over in passing: cast in a match and neither recalled nor flipped lately.
    public func repasa(_ carta: String, _ t: Date = .now) -> Bool { toca(carta, t) && (palabras[carta + "/" + Respuesta.repaso]?.recuerda(t) ?? 0) < 0.9 }
    /// How worn its picture is: 0 just restored, 1 nearly lost. A word never used is at 0.3, a well-kept church.
    public func desgaste(_ carta: String, _ t: Date = .now) -> Double { recuerda(carta, t).map { 1 - $0 } ?? 0.3 }
    /// A form so well known that asking for it again would teach nothing.
    public func segura(_ q: Prueba, _ t: Date = .now) -> Bool { palabras[q.carta + "/" + q.clase.rawValue].map { $0.estabilidad > 4 && $0.recuerda(t) > 0.85 } ?? false }
}

/// A finished match, for the record.
public struct Resultado: Codable, Hashable, Sendable {
    public var cuando = Date.now
    public var mios: [Mana], suyos: [Mana], nivel: Rival.Nivel
    public var gana: Bool, turnos: Int, vida: Int, vidaRival: Int, como: String
    /// Cards that started in the deck, came to the hand, and were said.
    public var mazo: [String], mazoRival: [String], robadas: [String], dichas: [String]
    /// Optional provenance: the draft seed or saved collection deck this match was played with.
    public var draftSemilla: UInt64?
    public var mazoId: UUID?
    public init(mios: [Mana], suyos: [Mana], nivel: Rival.Nivel, gana: Bool, turnos: Int, vida: Int, vidaRival: Int, como: String, mazo: [String], mazoRival: [String], robadas: [String], dichas: [String], draftSemilla: UInt64? = nil, mazoId: UUID? = nil) {
        self.mios = mios; self.suyos = suyos; self.nivel = nivel; self.gana = gana; self.turnos = turnos; self.vida = vida; self.vidaRival = vidaRival; self.como = como
        self.mazo = mazo; self.mazoRival = mazoRival; self.robadas = robadas; self.dichas = dichas
        self.draftSemilla = draftSemilla; self.mazoId = mazoId
    }
}

/// A match under way, as the deals and the decisions that lead to where it is. Playing them again gives the same match.
public struct Apunte: Codable, Sendable {
    public var mios: [Mana], suyos: [Mana], nivel: Rival.Nivel, mazos: [[String]], empieza: Int, semilla: UInt64
    public var acciones: [Accion] = []
    /// What each begins with, when it isn't twenty.
    public var vidas: [Int]?
    /// He walked away from it. If not, the app was closed under him, and it opens again by itself.
    public var dejada = false
    /// The cards and rules it was played with; with others the decisions could mean something else.
    public var version: String
    public var draftSemilla: UInt64?
    public var mazoId: UUID?
    public init(mios: [Mana], suyos: [Mana], nivel: Rival.Nivel, mazos: [[String]], empieza: Int, semilla: UInt64, version: String, draftSemilla: UInt64? = nil, mazoId: UUID? = nil) {
        self.mios = mios; self.suyos = suyos; self.nivel = nivel; self.mazos = mazos; self.empieza = empieza; self.semilla = semilla; self.version = version
        self.draftSemilla = draftSemilla; self.mazoId = mazoId
    }
}

/// A card that belongs to the player.
public struct Ejemplar: Codable, Hashable, Sendable {
    public static let paraRestaurar = 3
    public var lema: String, gastada: Bool
    /// Times a worn copy has been said without a mistake.
    public var usos = 0
    public var desde = Date.now
    public init(_ lema: String, gastada: Bool) { self.lema = lema; self.gastada = gastada }
    public var clave: String { gastada ? lema + "*" : lema }
}

/// A constructed 40-card deck built from the player's own collection (22–25 spells + auto-proportioned places).
public struct MazoGuardado: Codable, Identifiable, Hashable, Sendable {
    public static let limiteCopias = 4, minimo = 22, maximo = 25, total = 40
    public var id: UUID
    public var nombre: String
    /// Non-place card lemmas; fresh copies are chosen before worn copies at match time.
    public var cartas: [String]
    public var creada: Date
    public var editada: Date

    public init(id: UUID = UUID(), nombre: String, cartas: [String], creada: Date = .now, editada: Date = .now) {
        self.id = id; self.nombre = nombre; self.cartas = cartas; self.creada = creada; self.editada = editada
    }

    public var vale: Bool {
        guard (Self.minimo...Self.maximo).contains(cartas.count) else { return false }
        var cuenta: [String: Int] = [:]
        for l in cartas {
            let n = (cuenta[l] ?? 0) + 1
            if n > Self.limiteCopias { return false }
            cuenta[l] = n
        }
        return true
    }
    public var lugares: Int { max(0, Self.total - cartas.count) }

    /// Resolves spell lemmas against the live collection, prioritizing fresh copies over worn ones.
    public func claves(coleccion: [Ejemplar]) -> [String] {
        var sanas: [String: Int] = [:], gastadas: [String: Int] = [:]
        for e in coleccion { if e.gastada { gastadas[e.lema, default: 0] += 1 } else { sanas[e.lema, default: 0] += 1 } }
        return cartas.compactMap { l in
            if let s = sanas[l], s > 0 { sanas[l] = s - 1; return l }
            if let g = gastadas[l], g > 0 { gastadas[l] = g - 1; return l + "*" }
            return nil
        }
    }

    /// How many copies in this deck will enter worn given the player's current collection.
    public func cuantasGastadas(coleccion: [Ejemplar]) -> Int {
        claves(coleccion: coleccion).filter { $0.hasSuffix("*") }.count
    }

    /// How many copies of `lema` currently in this deck will enter worn (clamped to owned worn copies).
    public func copiasGastadas(de lema: String, coleccion: [Ejemplar]) -> Int {
        let usadas = cartas.filter { $0 == lema }.count
        var sanas = 0, gastadas = 0
        for e in coleccion where e.lema == lema { if e.gastada { gastadas += 1 } else { sanas += 1 } }
        return min(gastadas, max(0, usadas - sanas))
    }

    /// Up to two colors actually represented in this deck (0 for colorless, 1 for mono-color, 2 for two-color+).
    public func coloresActuales(_ cat: Catalogo) -> [Mana] {
        var w = [Int](repeating: 0, count: 5)
        for l in cartas {
            guard let idx = cat.indice[l] else { continue }
            for c in cat[idx].carta.colores { w[c.rawValue] += 1 }
        }
        return Array(Mana.allCases.filter { w[$0.rawValue] > 0 }.sorted { (-w[$0.rawValue], $0.rawValue) < (-w[$1.rawValue], $1.rawValue) }.prefix(2))
    }

    /// The playable 40-card deck, its present colors (0–2), and the breakdown of places by color.
    public func construido(_ cat: Catalogo, coleccion: [Ejemplar], semilla: UInt64 = 1) -> (cartas: [String], colores: [Mana], lugares: [(mana: Mana, n: Int)]) {
        let ks = claves(coleccion: coleccion)
        let base = ks.map { $0.hasSuffix("*") ? String($0.dropLast()) : $0 }
        let faltan = max(0, Self.total - ks.count)
        var z = Azar(s: semilla &+ 13)
        var sitios = Draft.lugares(para: base, faltan, cat, &z)
        if sitios.isEmpty, faltan > 0 {
            let todos = cat.fichas.filter { $0.tipo == .Lugar && ($0.da.map { $0 >= 0 && $0 < 5 } ?? false) }.map(\.carta.lema)
            sitios = (0..<faltan).compactMap { _ in todos.randomElement(using: &z) }
        }
        var cuentaLugar: [Mana: Int] = [:]
        for l in sitios {
            if let idx = cat.indice[l], let d = cat[idx].da, let m = Mana(rawValue: d) { cuentaLugar[m, default: 0] += 1 }
        }
        let desglose = Mana.allCases.compactMap { m in cuentaLugar[m].map { (m, $0) } }.sorted { $0.1 > $1.1 }
        var w = [Int](repeating: 0, count: 5)
        for l in base { guard let idx = cat.indice[l] else { continue }; for c in cat[idx].carta.colores { w[c.rawValue] += 1 } }
        let presentes = Array(Mana.allCases.filter { w[$0.rawValue] > 0 }.sorted { (-w[$0.rawValue], $0.rawValue) < (-w[$1.rawValue], $1.rawValue) }.prefix(2))
        return (ks + sitios, presentes, desglose)
    }

    /// Builds the strongest 23-card deck from the player's collection, respecting the 4-copy cap and preferring fresh copies.
    public static func sugiere(de coleccion: [Ejemplar], colores filtro: Set<Mana> = [], _ cat: Catalogo, _ medidas: [String: Double]) -> [String] {
        // Group owned copies per draftable lemma, fresh before worn, capped at limiteCopias.
        var agrupadas: [String: [Bool]] = [:]
        for e in coleccion where cat.indice[e.lema].map({ Draft.sirve(cat[$0]) }) == true {
            agrupadas[e.lema, default: []].append(e.gastada)
        }
        var pool: [(lema: String, gastada: Bool)] = []
        for l in agrupadas.keys.sorted() {
            let orden = agrupadas[l]!.sorted { !$0 && $1 }
            for g in orden.prefix(Self.limiteCopias) { pool.append((l, g)) }
        }
        guard !pool.isEmpty else { return [] }
        let v = pool.map { (medidas[$0.lema] ?? 2) - ($0.gastada ? 2 : 0) }
        func arma(_ mask: UInt8) -> (nota: Double, idxs: [Int]) {
            let orden = pool.indices.filter { cat[cat.indice[pool[$0].lema]!].colores & ~mask == 0 }.sorted { v[$0] > v[$1] }
            let criaturas = orden.filter { cat[cat.indice[pool[$0].lema]!].tipo == .Criatura }
            var elegidas = Array(criaturas.prefix(14))
            elegidas += orden.filter { !elegidas.contains($0) }.prefix(Draft.palabras - elegidas.count)
            let nota = elegidas.map { v[$0] }.reduce(0, +) - 6 * Double(max(0, Draft.palabras - elegidas.count))
            return (nota, elegidas)
        }
        var masks: [UInt8] = []
        if filtro.count == 1, let unica = filtro.first {
            // Respect a single-color filter directly: stay mono-color (plus colorless) before spilling outside.
            masks.append(UInt8(1 << unica.rawValue))
        } else if filtro.count >= 2 {
            let cs = filtro.map(\.rawValue).sorted()
            for i in 0..<cs.count { for j in (i + 1)..<cs.count { masks.append(UInt8(1 << cs[i] | 1 << cs[j])) } }
        } else {
            for a in 0..<5 { for b in (a + 1)..<5 { masks.append(UInt8(1 << a | 1 << b)) } }
        }
        var mejor: (nota: Double, idxs: [Int]) = (-.infinity, [])
        for mask in masks {
            let cand = arma(mask)
            if cand.nota > mejor.nota { mejor = cand }
        }
        let faltan = max(0, Draft.palabras - mejor.idxs.count)
        let filtroMask: UInt8 = filtro.reduce(0) { $0 | UInt8(1 << $1.rawValue) }
        let resto = pool.indices.filter { !mejor.idxs.contains($0) }.sorted { a, b in
            if !filtro.isEmpty {
                let fa = cat[cat.indice[pool[a].lema]!].colores & ~filtroMask == 0
                let fb = cat[cat.indice[pool[b].lema]!].colores & ~filtroMask == 0
                if fa != fb { return fa }
            }
            return v[a] > v[b]
        }.prefix(faltan)
        return (mejor.idxs + resto).map { pool[$0].lema }
    }

    /// A natural Spanish name from a deck's present colors.
    public static func nombreSugerido(para cartas: [String], _ cat: Catalogo) -> String {
        guard !cartas.isEmpty else { return "Nuevo mazo" }
        let presentes = MazoGuardado(nombre: "", cartas: cartas).coloresActuales(cat)
        if presentes.isEmpty { return "Las cosas" }
        if presentes.count == 1 { return presentes[0].mundo.prefix(1).uppercased() + presentes[0].mundo.dropFirst() }
        let a = presentes[0].mundo.prefix(1).uppercased() + presentes[0].mundo.dropFirst()
        return "\(a) y \(presentes[1].mundo)"
    }
}

/// Everything the player has done, in Application Support: one JSON object per line in `formas.jsonl`, `partidas.jsonl` and `drafts.jsonl`,
/// the match under way in `partida.json`, the draft in `draft.json` and the cards he owns in `coleccion.json`. BARAJA_DIARIO names another folder.
public final class Diario: Sendable {
    public let carpeta: URL
    public init(_ carpeta: URL? = nil) {
        self.carpeta = carpeta ?? ProcessInfo.processInfo.environment["BARAJA_DIARIO"].map { URL(fileURLWithPath: $0) } ?? URL.applicationSupportDirectory.appendingPathComponent("Baraja")
        try? FileManager.default.createDirectory(at: self.carpeta, withIntermediateDirectories: true)
    }
    private static func codifica<T: Encodable>(_ x: T) -> Data { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return try! e.encode(x) }
    private static func lee<T: Decodable>(_ d: Data) -> T? { let e = JSONDecoder(); e.dateDecodingStrategy = .iso8601; return try? e.decode(T.self, from: d) }

    public func escribe<T: Encodable>(_ x: T, en archivo: String) {
        let u = carpeta.appendingPathComponent(archivo), d = Self.codifica(x) + Data("\n".utf8)
        if let h = try? FileHandle(forWritingTo: u) { h.seekToEndOfFile(); h.write(d); try? h.close() } else { try? d.write(to: u) }
    }
    private func lineas<T: Decodable>(_ archivo: String) -> [T] {
        ((try? Data(contentsOf: carpeta.appendingPathComponent(archivo))) ?? Data()).split(separator: 10).compactMap { Self.lee(Data($0)) }
    }
    public var respuestas: [Respuesta] { lineas("formas.jsonl") }
    public var partidas: [Resultado] { lineas("partidas.jsonl") }
    public var drafts: [Draft] { lineas("drafts.jsonl") }
    /// Clears word-memory history (`formas.jsonl`) while keeping matches, drafts and the card collection.
    public func reiniciaMemoria() { try? FileManager.default.removeItem(at: carpeta.appendingPathComponent("formas.jsonl")) }
    private func una<T: Decodable>(_ archivo: String) -> T? { (try? Data(contentsOf: carpeta.appendingPathComponent(archivo))).flatMap { Self.lee($0) } }
    private func pon<T: Encodable>(_ x: T?, _ archivo: String) {
        let u = carpeta.appendingPathComponent(archivo)
        if let x { try? Self.codifica(x).write(to: u, options: .atomic) } else { try? FileManager.default.removeItem(at: u) }
    }
    public var apunte: Apunte? { get { una("partida.json") } set { pon(newValue, "partida.json") } }
    /// The last draft, under way or finished, with the deck made from it.
    public var draft: Draft? { get { una("draft.json") } set { pon(newValue, "draft.json") } }
    /// Every card he owns.
    public var coleccion: [Ejemplar] { get { una("coleccion.json") ?? [] } set { pon(newValue, "coleccion.json") } }
    /// Constructed decks built from the player's collection.
    public var mazos: [MazoGuardado] { get { una("mazos.json") ?? [] } set { pon(newValue, "mazos.json") } }
}
