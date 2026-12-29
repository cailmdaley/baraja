import Foundation

/// What a card does, in a small vocabulary the engine can carry out. Every word family is a
/// pattern of these, so a new word needs new code only when it does something no word did before.
public struct Efecto: Codable, Hashable, Sendable {
    public enum Cuando: String, Codable, Sendable {
        case decir      // when the sentence is said
        case viene      // when it comes to the table
        case otra       // when another creature of yours comes
        case ataca, hiere, muere
        case turno      // at the start of each of your turns
        case vida       // when you gain life
        case mientras   // as long as it is on the table
    }
    public enum Haz: String, Codable, Sendable {
        case vida, pierde, quema            // you gain n; you lose n; the rival loses n
        case hiere                          // n damage to the object
        case golpea                         // each subject deals its strength to the object
        case come                           // the subject eats a weaker creature and grows
        case mata, vuelve, todosVuelven
        case duerme, calla                  // asleep through its next turn; can't block this turn
        case crece, hoy                     // +p/+t and traits: for good, or until the turn ends
        case nunca                          // never attacks or blocks
        case obliga                         // attacks every turn
        case presta                         // the subject lends its strength to the object
        case roba, tira, quita              // draw n; the rival discards n; take a card from the rival's hand
        case trae                           // n creatures `que` come
        case revive, busca, copia, nace     // from the graveyard; a place from the deck; a copy; a random creature
        case rana, traga                    // turns into a frog; is swallowed until this leaves
        case paz, corona, tesoro, contra
        case protege, esquiva               // deals no damage this turn; what would hurt it hurts its attacker's side
        case salva, despierta               // can't die this turn; untaps and wakes up
    }
    public var cuando: Cuando?
    public var haz: Haz
    /// Who it falls on when that isn't the object: esta, mias, suyas.
    public var a: String?
    public var n: Int?
    public var p: Int?
    public var t: Int?
    public var r: [String]?
    /// A token, a subtype, a word, or where a place goes, depending on `haz`.
    public var que: String?
}

/// What a creature can do. On the card each one is a verb in the present tense.
public struct Rasgos: OptionSet, Sendable, Hashable {
    public let rawValue: UInt16
    public init(rawValue: UInt16) { self.rawValue = rawValue }
    public static let nombres = ["vuela", "primero", "rapido", "vigila", "alcanza", "arrolla", "bebe", "envenena", "escurre", "miedo", "dormido", "quieto"]
    public static let vuela = Rasgos(rawValue: 1), primero = Rasgos(rawValue: 2), rapido = Rasgos(rawValue: 4), vigila = Rasgos(rawValue: 8)
    public static let alcanza = Rasgos(rawValue: 16), arrolla = Rasgos(rawValue: 32), bebe = Rasgos(rawValue: 64), envenena = Rasgos(rawValue: 128)
    public static let escurre = Rasgos(rawValue: 256), miedo = Rasgos(rawValue: 512), dormido = Rasgos(rawValue: 1024), quieto = Rasgos(rawValue: 2048)
    init(_ s: [String]?) throws {
        self = []
        for x in s ?? [] {
            guard let i = Self.nombres.firstIndex(of: x) else { throw Fallo("unknown trait \"\(x)\"") }
            insert(Rasgos(rawValue: 1 << UInt16(i)))
        }
    }
}

/// The small words. They are never drawn: each player has them beside the deck, and any sentence can use them for mana.
public struct Gramatica: OptionSet, Sendable, Hashable, Codable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static let dos = Gramatica(rawValue: 1), siempre = Gramatica(rawValue: 2), si = Gramatica(rawValue: 4)
    public static let todas: Gramatica = [.dos, .siempre, .si]
    public var palabra: String { self == .dos ? "dos" : self == .siempre ? "siempre" : "si" }
}

/// A card compiled for play.
public struct Ficha: Sendable {
    public enum Tipo: String, Sendable { case Criatura, Lugar, Objeto, Idea, Verbo, Adjetivo, Adverbio, Pregunta, Interjección, Gramática }
    public enum Objetivo: String, Sendable { case nada, rival, mia, criatura, cualquiera }
    public let carta: Carta
    public let tipo: Tipo, coste: Coste, p: Int, t: Int, rasgos: Rasgos, colores: UInt8
    public let objetivo: Objetivo
    /// A verb whose subject is a creature, not the player.
    public let conSujeto: Bool
    public let rapida: Bool, plural: Int?
    /// Which color of mana it gives: 0…4, 5 for any, nil for none.
    public let da: Int?
    let efectos: [(Efecto.Cuando, Efecto, Rasgos)]
    /// Goes on a creature and stays there.
    public let encima: Bool
    /// An object a creature carries; it stays when the creature dies.
    public let equipo: Bool
    /// Stays on the table by itself.
    public let queda: Bool
    let estatica: Bool

    init(_ c: Carta) throws {
        carta = c
        guard let k = Tipo(rawValue: c.tipo) else { throw Fallo("\(c.lema): unknown type \(c.tipo)") }
        tipo = k; coste = c.coste; p = c.fuerza ?? 0; t = c.resistencia ?? 0; rasgos = try Rasgos(c.rasgos)
        colores = c.coste.colores.reduce(0) { $0 | 1 << UInt8($1.rawValue) }
        guard let o = Objetivo(rawValue: c.objetivo ?? "nada") else { throw Fallo("\(c.lema): unknown target \(c.objetivo!)") }
        objetivo = o; conSujeto = c.persona == "criatura"; rapida = c.rapida ?? false; plural = c.plural
        da = c.da.map { $0 == "*" ? 5 : Mana($0.first!)!.rawValue }
        efectos = try (c.efectos ?? []).map { ($0.cuando ?? .decir, $0, try Rasgos($0.r)) }
        let dice = efectos.contains { $0.0 == .decir }, luego = efectos.contains { $0.0 != .decir }
        equipo = k == .Objeto && efectos.contains { $0.0 == .mientras && $0.1.a == "portador" }
        encima = (k == .Adjetivo && c.subtipo == "ser") || (k == .Idea && o != .nada) || (k == .Adverbio && o != .nada)
        queda = k == .Criatura || (k == .Objeto && (luego || da != nil)) || (k == .Idea && o == .nada && !dice)
        estatica = efectos.contains { $0.0 == .mientras }
    }
    /// Can take "siempre", and can be promised with "si".
    public var habitual: Bool { tipo == .Verbo && !rapida || carta.habito == true }
    public var condicional: Bool { [.rival, .criatura, .cualquiera].contains(objetivo) && [.Verbo, .Adjetivo, .Interjección].contains(tipo) && !encima && !hace(.protege) && !efectos.contains { $0.1.haz == .hoy && ($0.1.p ?? 0) > 0 } }
    public func hace(_ h: Efecto.Haz) -> Bool { efectos.contains { $0.1.haz == h } }
    /// Useful to cast at instant speed on an empty stack before blockers are declared (flash blockers, removal, bounce, untap, pure draw).
    public var utilEnAtaque: Bool {
        rapida && (tipo == .Criatura || hace(.vuelve) || hace(.mata) || hace(.hiere) || hace(.duerme) || hace(.despierta)
            || (hace(.roba) && !hace(.presta) && !hace(.protege))
            || efectos.contains { $0.1.haz == .hoy && ($0.1.t ?? 0) < 0 })
    }
    /// Useful to cast at instant speed on an empty stack at the end of the rival's turn (flash, draw, removal, bounce, burn).
    public var utilAlFinal: Bool {
        rapida && (tipo == .Criatura || hace(.vuelve) || hace(.mata) || hace(.hiere) || hace(.duerme) || hace(.roba)
            || efectos.contains { $0.1.haz == .hoy && ($0.1.t ?? 0) < 0 })
    }
}

/// Every card the engine knows, by index.
public final class Catalogo: Sendable {
    public let fichas: [Ficha]
    public let indice: [String: Int]
    /// Creatures that can hatch from an egg.
    let criaturas: [Int]
    /// `mazos` are the decks that will be played, by key; the worn copies in them become cards of their own.
    public init(_ sanas: [Carta], mazos: [[String]] = []) throws {
        let rotas = Set(mazos.joined().filter { $0.hasSuffix("*") }).sorted()
        let cartas = sanas + rotas.compactMap { k in sanas.first { $0.lema + "*" == k }?.desgastada }
        fichas = try cartas.map(Ficha.init)
        indice = Dictionary(uniqueKeysWithValues: cartas.enumerated().map { ($1.clave, $0) })
        criaturas = fichas.indices.filter { [f = fichas] in f[$0].tipo == .Criatura && f[$0].carta.ficha != true && f[$0].carta.gastada != true }
        for f in fichas { for (_, e, _) in f.efectos where e.haz == .trae || e.haz == .rana {
            guard indice[e.que ?? "rana"] != nil else { throw Fallo("\(f.carta.lema): no card for \(e.que ?? "rana")") }
        } }
    }
    @inline(__always) public subscript(_ i: Int) -> Ficha { fichas[i] }
    public func coste(_ g: Gramatica) -> Coste { fichas[indice[g.palabra]!].coste }
}
