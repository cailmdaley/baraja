import Foundation

/// Text on a card, with what a click on it reveals.
public struct Texto: Codable, Hashable, Sendable {
    public var es: String
    public var en: String
    /// Where a flavor text comes from.
    public var fuente: String?
    /// The story behind it, in English.
    public var contexto: String?
}

public enum Rareza: String, CaseIterable, Sendable {
    case comun = "común", infrecuente, rara, mitica = "mítica"

    /// Rarity follows how often the word is said.
    public init(rango: Int) {
        switch rango {
        case ..<1000: self = .comun
        case ..<3000: self = .infrecuente
        case ..<8000: self = .rara
        default: self = .mitica
        }
    }
}

/// One word, and the card it becomes.
public struct Carta: Codable, Identifiable, Hashable, Sendable {
    public var id: String { lema }
    public var lema: String
    /// The name as printed on the card.
    public var titulo: String
    public var numero: Int
    /// Word class: nombre, verbo, adjetivo, adverbio, pregunta, conector.
    public var clase: String
    /// Card type: Criatura, Lugar, Objeto, Idea, Verbo, …
    public var tipo: String
    public var subtipo: String?
    public var formas: [String]
    public var en: String
    public var coste: Int
    public var fuerza: Int?
    public var resistencia: Int?
    public var regla: Texto
    public var sabor: Texto
    /// Frequency rank, all forms of the word counted together (1 is the most common word).
    public var rango: Int

    public var rareza: Rareza { Rareza(rango: rango) }
}

/// A folder of cards: `<lema>.json` for the word, `<lema>.svg` for its picture.
public struct Coleccion: Sendable {
    public let carpeta: URL
    public let cartas: [Carta]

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
    }

    public func arte(_ carta: Carta) throws -> Arte {
        try Arte(Data(contentsOf: carpeta.appendingPathComponent("\(carta.lema).svg")))
    }
}

public struct Fallo: Error, CustomStringConvertible {
    public let description: String
    public init(_ d: String) { description = d }
}
