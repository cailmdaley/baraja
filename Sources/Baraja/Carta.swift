import Foundation

/// Text on a card, with what a click on it reveals.
public struct Texto: Codable, Hashable, Sendable {
    public var es: String
    public var en: String
    /// Where a flavor text comes from, as printed.
    public var fuente: String?
    /// The story behind it, in English.
    public var contexto: String?
    /// The work in `Datos/biblioteca.json` whose text holds it word for word.
    public var obra: String?
}

public enum Rareza: Int, CaseIterable, Sendable, Codable {
    case comun, infrecuente, rara, mitica

    /// Rarity follows how often the word is said.
    public init(rango: Int) {
        switch rango {
        case ..<1000: self = .comun
        case ..<3000: self = .infrecuente
        case ..<9000: self = .rara
        default: self = .mitica
        }
    }
    public var nombre: String { ["común", "infrecuente", "rara", "mítica"][rawValue] }
}

/// The five colors. Each is a part of the world, and a word belongs to the part it comes from.
public enum Mana: Int, CaseIterable, Sendable, Codable {
    case blanco, azul, negro, rojo, verde
    public static let letras = Array("BANRV")
    public init?(_ c: Character) { guard let i = Self.letras.firstIndex(of: c) else { return nil }; self.init(rawValue: i) }
    public var letra: Character { Self.letras[rawValue] }
    public var nombre: String { ["blanco", "azul", "negro", "rojo", "verde"][rawValue] }
    /// The part of the world it stands for.
    public var mundo: String { ["el pueblo", "el mar", "la noche", "el fuego", "el campo"][rawValue] }
}

/// A cost such as "2VV": two of any color and two green. "" is free.
public struct Coste: Codable, Hashable, Sendable, CustomStringConvertible {
    /// Lanes 0…4 hold the colors, lane 5 what any color can pay.
    var v = SIMD8<Int16>.zero
    public init() {}
    public init(_ s: String) {
        v[5] = Int16(s.prefix { $0.isNumber }) ?? 0
        for c in s { if let k = Mana(c) { v[k.rawValue] += 1 } }
    }
    public init(from d: Decoder) throws { self.init(try d.singleValueContainer().decode(String.self)) }
    public func encode(to e: Encoder) throws { var c = e.singleValueContainer(); try c.encode(description) }
    public var total: Int { Int(v.wrappedSum()) }
    public var generico: Int { Int(v[5]) }
    public subscript(_ c: Mana) -> Int { Int(v[c.rawValue]) }
    public var colores: [Mana] { Mana.allCases.filter { self[$0] > 0 } }
    public var description: String { (generico > 0 ? "\(generico)" : "") + Mana.allCases.map { String(repeating: String($0.letra), count: self[$0]) }.joined() }
    static func + (a: Coste, b: Coste) -> Coste { var c = a; c.v &+= b.v; return c }
}

/// One word, and the card it becomes.
public struct Carta: Codable, Identifiable, Hashable, Sendable {
    public var id: String { lema }
    /// What it does, without what is written on it.
    public var sinTextos: Carta { var c = self; c.en = ""; c.regla = Texto(es: "", en: ""); c.sabor = c.regla; return c }
    public var lema: String
    /// The name as printed on the card.
    public var titulo: String
    public var numero: Int
    /// Word class: nombre, verbo, adjetivo, adverbio, pregunta, conector, número, interjección.
    public var clase: String
    /// Card type: Criatura, Lugar, Objeto, Idea, Verbo, …
    public var tipo: String
    public var subtipo: String?
    public var genero: String?
    public var formas: [String]
    public var en: String
    public var coste: Coste
    public var fuerza: Int?
    public var resistencia: Int?
    public var regla: Texto
    public var sabor: Texto
    /// Frequency rank, all forms of the word counted together (1 is the most common word).
    public var rango: Int
    /// Made by other cards, never in a deck.
    public var ficha: Bool?

    // What the rules engine reads.
    public var rasgos: [String]?
    public var objetivo: String?
    public var persona: String?
    public var rapida: Bool?
    public var plural: Int?
    public var da: String?
    public var efectos: [Efecto]?
    /// The sentence that plays it, when the usual pattern doesn't fit. {s} is the subject, {o} the object with its "a", {n} the bare name.
    public var dice: String?
    /// Can be done always, like a verb: "siempre llueve".
    public var habito: Bool?

    /// This copy came to its owner worn: it costs one more until he has restored it.
    public var gastada: Bool?
    /// Tells a worn copy from a sound one: "loba*" and "loba".
    public var clave: String { gastada == true ? lema + "*" : lema }
    /// The same card, worn.
    public var desgastada: Carta { var c = self; c.gastada = true; c.coste = c.coste + Coste("1"); return c }

    public var rareza: Rareza { Rareza(rango: rango) }
    public var colores: [Mana] { da.flatMap { $0.first }.flatMap { Mana($0) }.map { [$0] } ?? coste.colores }
    public var esLugar: Bool { tipo == "Lugar" }
    /// Printed type line: Magic-style em-dash with subtypes, aura/instant tags, and token prefix.
    public var lineaTipo: String {
        let cabeza = ficha == true ? "Ficha de \(tipo.lowercased())" : tipo
        var extras: [String] = []
        if let s = subtipo {
            if tipo == "Adjetivo" {
                extras.append(s == "ser" ? "aura" : "instantáneo")
                extras.append(s)
            } else {
                extras.append(s)
            }
        } else if rapida == true && tipo != "Criatura" {
            extras.append(["Interjección", "Idea", "Pregunta"].contains(tipo) ? "instantánea" : "instantáneo")
        }
        return extras.isEmpty ? cabeza : "\(cabeza) — \(extras.joined(separator: " · "))"
    }
}

/// A folder of cards: `<lema>.json` for the word, `<lema>.svg` for its picture.
public struct Coleccion: Sendable {
    public let carpeta: URL
    public let cartas: [Carta]
    /// Points each card adds to the chance of winning when it is drawn, measured by `baraja-cli simula`.
    public let medidas: [String: Double]

    public static var incluida: URL {
        if let dir = ProcessInfo.processInfo.environment["BARAJA_CARTAS"] { return URL(fileURLWithPath: dir) }
        return Bundle.module.url(forResource: "Cartas", withExtension: nil)!
    }

    public init(_ carpeta: URL = Coleccion.incluida) throws {
        self.carpeta = carpeta
        let archivos = try FileManager.default.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: nil)
        cartas = try archivos.filter { $0.pathExtension == "json" }.map {
            do { return try JSONDecoder().decode(Carta.self, from: Data(contentsOf: $0)) }
            catch { throw Fallo("\($0.lastPathComponent): \(error)") }
        }.sorted { $0.numero < $1.numero }
        let t = (try? String(contentsOf: carpeta.appendingPathComponent("medidas.tsv"), encoding: .utf8)) ?? ""
        medidas = Dictionary(uniqueKeysWithValues: t.split(separator: "\n").compactMap { l in let c = l.split(separator: "\t"); return Double(c[1]).map { (String(c[0]), $0) } })
    }

    public func arte(_ carta: Carta) throws -> Arte {
        try Arte(Data(contentsOf: carpeta.appendingPathComponent("\(carta.lema).svg")))
    }
}

public struct Fallo: Error, CustomStringConvertible {
    public let description: String
    public init(_ d: String) { description = d }
}
