import Foundation

/// A draft: eight players, three rounds, packs of fourteen. Everyone takes a card and passes the rest.
/// The first seat is the player's; the others are played by a few lines of arithmetic.
/// Cards are named by their lemmas, so a draft can be saved and taken up again.
public struct Draft: Codable, Sendable {
    public static let sillas = 8, porSobre = 14, rondas = 3
    /// How many of each rarity a pack holds.
    static let reparto = [10, 3, 1]

    public struct Toma: Codable, Hashable, Sendable {
        public var lema: String, gastada: Bool
        /// What there was to choose from.
        public var habia: [String]
        public var ronda: Int, cuando: Date
        public var clave: String { gastada ? lema + "*" : lema }
    }
    public private(set) var ronda = 0
    public private(set) var tomas: [Toma] = []
    /// What the other seven have taken, in order.
    public private(set) var suyas: [[String]] = Array(repeating: [], count: sillas - 1)
    /// The words in play: those he had already met, and the new ones this draft has brought.
    public private(set) var vocabulario: Set<String> = []
    public private(set) var nuevas: Set<String> = []
    private var sobres: [[String]] = []
    private var azar: Azar
    /// Positions among `tomas` that go in the deck; empty until the draft is over.
    public var mazo: Set<Int> = []
    public let semilla: UInt64

    public init(_ cat: Catalogo, _ medidas: [String: Double], _ m: Memoria, semilla: UInt64 = .random(in: 1...(.max / 4)), ahora: Date = .now) {
        azar = Azar(s: semilla); self.semilla = semilla
        abre(cat, m, ahora)
    }

    public var sobre: [String] { sobres.first ?? [] }
    public var acabado: Bool { ronda == Self.rondas }
    /// Which card of this pack is being chosen, from 1.
    public var vez: Int { Self.porSobre - sobre.count + 1 }

    /// Words that can be drafted: all but places, small words and what other cards make.
    public static func sirve(_ f: Ficha) -> Bool { f.carta.ficha != true && f.carta.gastada != true && f.tipo != .Lugar && f.tipo != .Gramática }

    /// Four cards for Stage 1 recognition: target plus three distractors, preferring the same card type or word class.
    public static func opcionesReconoce(para c: Carta, _ cat: Catalogo, semilla: UInt64) -> [Carta] {
        var z = Azar(s: semilla)
        let todas = cat.fichas.filter(Self.sirve).map(\.carta).filter { $0.lema != c.lema }
        let mismoTipo = todas.filter { $0.tipo == c.tipo }.shuffled(using: &z)
        let mismaClase = todas.filter { $0.tipo != c.tipo && $0.clase == c.clase }.shuffled(using: &z)
        let resto = todas.filter { $0.tipo != c.tipo && $0.clase != c.clase }.shuffled(using: &z)
        return ([c] + Array((mismoTipo + mismaClase + resto).prefix(3))).shuffled(using: &z)
    }

    // MARK: packs

    /// Eight words of each color and three things to begin with. Once 30+ words have been played in matches,
    /// each new draft drips in only a small share of unseen cards (~6) so review queues aren't diluted.
    private mutating func aprende(_ cat: Catalogo, _ m: Memoria) {
        guard ronda == 0 else { return }
        let todas = cat.fichas.filter(Self.sirve).sorted { ($0.carta.rango, $0.carta.lema) < ($1.carta.rango, $1.carta.lema) }
        vocabulario.formUnion(todas.map(\.carta.lema).filter(m.jugadas.contains))
        let maduro = m.jugadas.count >= 30
        var cupoExtra = maduro ? 6 : Int.max
        for color in Mana.allCases.map({ Optional($0) }) + [nil] {
            var quedan = todas.filter { $0.carta.colores.first == color && !vocabulario.contains($0.carta.lema) }
            var hay = todas.filter { $0.carta.colores.first == color }.count - quedan.count
            let piso = color == nil ? 3 : 8
            let faltan = max(0, piso - hay)
            let extra = faltan == 0 && cupoExtra > 0 ? 1 : 0
            let cuantas = faltan + extra
            for _ in 0..<cuantas where !quedan.isEmpty {
                // Common words first; three creatures of every five; the fourth a little rarer, the fifth rarer still.
                let criatura = ![1, 3].contains(hay % 5), r = [0, 0, 0, 1, 2][hay % 5]
                func lejos(_ f: Ficha) -> Int { abs(min(2, f.carta.rareza.rawValue) - r) * 2 + (color != nil && (f.tipo == .Criatura) != criatura ? 1 : 0) }
                let mejor = quedan.map(lejos).min()!
                let k = quedan.indices.filter { lejos(quedan[$0]) == mejor }.prefix(6).randomElement(using: &azar)!
                let l = quedan.remove(at: k).carta.lema
                vocabulario.insert(l); nuevas.insert(l); hay += 1
            }
            if extra > 0 && cupoExtra < Int.max { cupoExtra -= 1 }
        }
    }
    private mutating func abre(_ cat: Catalogo, _ m: Memoria, _ t: Date) {
        aprende(cat, m)
        let hay = vocabulario.sorted().compactMap { l in cat.indice[l].map { cat[$0].carta } }
        // Due played words come up three times as often; fresh unseen words don't crowd them out.
        func peso(_ c: Carta) -> Double { m.toca(c.lema, t) ? 3 : nuevas.contains(c.lema) ? 1.5 : 1 + 2 * (1 - (m.recuerda(c.lema, t) ?? 0)) }
        func saca(_ n: Int, _ de: [Carta]) -> [Carta] {
            // Each card draws a number the smaller the heavier it is; the first n are in.
            let orden = de.map { (-log(Double.random(in: 1e-9..<1, using: &azar)) / peso($0), $0) }.sorted { $0.0 < $1.0 }
            return orden.prefix(n).map(\.1)
        }
        sobres = (0..<Self.sillas).map { _ in
            var s: [Carta] = []
            for (r, n) in Self.reparto.enumerated() { s += saca(n, hay.filter { min(2, $0.rareza.rawValue) == r }) }
            if s.count < Self.porSobre { let ya = Set(s.map(\.lema)); s += saca(Self.porSobre - s.count, hay.filter { !ya.contains($0.lema) }) }
            return s.shuffled(using: &azar).sorted { $0.rareza.rawValue > $1.rareza.rawValue }.map(\.lema)
        }
    }

    // MARK: choosing

    /// The player takes a card, the others take theirs, and the packs go round: to the left, then right, then left.
    public mutating func toma(_ lema: String, gastada: Bool, _ cat: Catalogo, _ medidas: [String: Double], _ m: Memoria, ahora: Date = .now) {
        guard !acabado, let k = sobres[0].firstIndex(of: lema) else { return }
        tomas.append(Toma(lema: lema, gastada: gastada, habia: sobres[0], ronda: ronda, cuando: ahora))
        sobres[0].remove(at: k)
        for j in 1..<Self.sillas {
            let i = Self.prefiere(sobres[j], suyas[j - 1], cat, medidas, &azar)
            suyas[j - 1].append(sobres[j].remove(at: i))
        }
        if ronda % 2 == 0 { sobres.insert(sobres.removeLast(), at: 0) } else { sobres.append(sobres.removeFirst()) }
        guard sobres[0].isEmpty else { return }
        ronda += 1
        if acabado { sobres = []; mazo = Self.elige(tomas.map(\.lema), cat, medidas, tomas.map(\.gastada)) } else { abre(cat, m, ahora) }
    }
    /// What one of the others would take in the player's place.
    public func sugiere(_ cat: Catalogo, _ medidas: [String: Double]) -> String {
        var z = Azar(s: semilla &+ UInt64(1000 + tomas.count)); return sobre[Self.prefiere(sobre, tomas.map(\.lema), cat, medidas, &z)]
    }
    private static func valor(_ l: String, _ medidas: [String: Double]) -> Double { medidas[l] ?? 2 }
    /// What a card is worth, and more and more, whether it is of the colors already taken.
    static func prefiere(_ s: [String], _ mias: [String], _ cat: Catalogo, _ medidas: [String: Double], _ azar: inout Azar) -> Int {
        var w = [Double](repeating: 0, count: 5)
        for l in mias { guard let idx = cat.indice[l] else { continue }; for c in cat[idx].carta.colores { w[c.rawValue] += max(0.5, valor(l, medidas)) } }
        let segunda = w.sorted(by: >)[1], fe = min(1, Double(mias.count) / 12)
        let notas = s.map { l -> Double in
            guard let idx = cat.indice[l] else { return -99 }
            let cs = cat[idx].carta.colores
            let casa = cs.isEmpty ? 0.8 : cs.map { w[$0.rawValue] >= segunda && w[$0.rawValue] > 0 ? 1 : 0 }.min()!
            return valor(l, medidas) + 12 * fe * casa + Double.random(in: 0..<2.5, using: &azar)
        }
        return notas.indices.max { notas[$0] < notas[$1] }!
    }

    /// One of his worn copies of this card is whole again.
    public mutating func restaura(_ lema: String) { if let k = tomas.firstIndex(where: { $0.lema == lema && $0.gastada }) { tomas[k].gastada = false } }

    // MARK: decks

    public static let palabras = 23, lugares = 17
    /// The best two colors and twenty-three cards of them, fourteen or more of them creatures if there are,
    /// with a gentle mana-curve adjustment so early drops aren't crowded out by heavy spells.
    static func elige(_ l: [String], _ cat: Catalogo, _ medidas: [String: Double], _ gastadas: [Bool]? = nil) -> Set<Int> {
        let v = l.indices.map { valor(l[$0], medidas) - (gastadas?[$0] == true ? 2 : 0) }
        let costes = l.indices.map { cat[cat.indice[l[$0]]!].coste.total + (gastadas?[$0] == true ? 1 : 0) }
        // Target curve across 23 spells: ~3 one-drops, ~6 two-drops, ~6 three-drops, ~4 four-drops, ~4 five+.
        let metaCurva = [0, 3, 6, 6, 4, 4]
        var mejor: (nota: Double, cartas: [Int]) = (-.infinity, [])
        for a in 0..<5 { for b in a + 1..<5 {
            let m = UInt8(1 << a | 1 << b), orden = l.indices.filter { cat[cat.indice[l[$0]]!].colores & ~m == 0 }.sorted { v[$0] > v[$1] }
            let c = orden.filter { cat[cat.indice[l[$0]]!].tipo == .Criatura }
            var r = Array(c.prefix(14))
            var queda = orden.filter { !r.contains($0) }
            // Fill remaining slots balancing card strength with curve gaps.
            while r.count < palabras, !queda.isEmpty {
                var cubos = [Int](repeating: 0, count: 6)
                for i in r { cubos[min(5, max(1, costes[i]))] += 1 }
                let mejorK = queda.indices.max { x, y in
                    func punt(_ idx: Int) -> Double {
                        let mv = min(5, max(1, costes[idx]))
                        let falta = cubos[mv] < metaCurva[mv] ? (mv <= 2 ? 1.1 : 0.5) : (mv >= 5 ? -1.0 : -0.3)
                        return v[idx] + falta
                    }
                    return punt(queda[x]) < punt(queda[y])
                }!
                r.append(queda.remove(at: mejorK))
            }
            var cubos = [Int](repeating: 0, count: 6)
            for i in r { cubos[min(5, max(1, costes[i]))] += 1 }
            let curvaPen = Double(max(0, 6 - (cubos[1] + cubos[2]))) * 0.9 + Double(max(0, cubos[5] - 5)) * 1.1
            let nota = r.map { v[$0] }.reduce(0, +) - 6 * Double(palabras - r.count) - curvaPen
            if nota > mejor.nota { mejor = (nota, r) }
        } }
        // Too few of any two colors: the best of the rest make up the number.
        let faltan = palabras - mejor.cartas.count
        return Set(mejor.cartas + l.indices.filter { !mejor.cartas.contains($0) }.sorted { v[$0] > v[$1] }.prefix(faltan))
    }
    /// Places for a deck: as many of each color as its costs ask for, and never fewer than three.
    static func lugares(para cartas: [String], _ n: Int, _ cat: Catalogo, _ azar: inout Azar) -> [String] {
        var pide = [Double](repeating: 0, count: 5)
        for l in cartas { guard let idx = cat.indice[l] else { continue }; for c in Mana.allCases { pide[c.rawValue] += Double(cat[idx].coste[c]) } }
        let cs = pide.indices.filter { pide[$0] > 0 }, total = pide.reduce(0, +)
        guard !cs.isEmpty else { return [] }
        let minimo = min(3, n / cs.count)
        var q = Dictionary(uniqueKeysWithValues: cs.map { ($0, max(minimo, Int((Double(n) * pide[$0] / total).rounded()))) })
        while case let s = q.values.reduce(0, +), s != n { let k = s > n ? cs.max { q[$0]! < q[$1]! }! : cs.max { pide[$0] / Double(q[$0]!) < pide[$1] / Double(q[$1]!) }!; q[k]! += s > n ? -1 : 1 }
        return cs.flatMap { c in let sitios = cat.fichas.filter { $0.tipo == .Lugar && $0.da == c }.map(\.carta.lema); return (0..<q[c]!).map { _ in sitios.randomElement(using: &azar)! } }
    }
    public static func colores(_ l: [String], _ cat: Catalogo) -> [Mana] {
        var w = [Int](repeating: 0, count: 5)
        for x in l { guard let idx = cat.indice[x] else { continue }; for c in cat[idx].carta.colores { w[c.rawValue] += 1 } }
        return Array(Mana.allCases.sorted { (-w[$0.rawValue], $0.rawValue) < (-w[$1.rawValue], $1.rawValue) }.prefix(2))
    }
    /// The player's forty cards, by key, and their two main colors. Fewer than twenty-three words leave room for more places.
    public func mio(_ cat: Catalogo) -> (cartas: [String], colores: [Mana]) {
        let e = mazo.sorted().map { tomas[$0] }, l = e.map(\.lema)
        var z = Azar(s: semilla &+ 5)
        return (e.map(\.clave) + Self.lugares(para: l, 40 - l.count, cat, &z), Self.colores(l, cat))
    }
    /// The deck one of the other seven has made, from 0 to 6.
    public func suyo(_ j: Int, _ cat: Catalogo, _ medidas: [String: Double]) -> (cartas: [String], colores: [Mana]) {
        let l = Self.elige(suyas[j], cat, medidas).sorted().map { suyas[j][$0] }
        var z = Azar(s: semilla &+ 50 &+ UInt64(j))
        return (l + Self.lugares(para: l, 40 - l.count, cat, &z), Self.colores(l, cat))
    }
    /// One of the strongest drafted decks at the table (top 3 seats by simulated card strength), for `maestro` matches.
    public func suyoFuerte(_ semillaElegir: UInt64, _ cat: Catalogo, _ medidas: [String: Double]) -> (cartas: [String], colores: [Mana]) {
        let clasificados = (0..<Self.sillas - 1).map { j -> (Int, Double) in
            let elegidas = Self.elige(suyas[j], cat, medidas)
            let nota = elegidas.reduce(0.0) { $0 + Self.valor(suyas[j][$1], medidas) }
            return (j, nota)
        }.sorted { $0.1 > $1.1 }
        let top = Array(clasificados.prefix(3))
        let seat = top[Int(semillaElegir % UInt64(top.count))].0
        return suyo(seat, cat, medidas)
    }
}
