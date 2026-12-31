import Foundation

/// Plays many matches between two computer players with random two-color decks, and counts.
public struct Simulacion: Sendable {
    public struct Cuenta: Sendable {
        /// Games in which the card was drawn, and won; games in which it stayed in the deck, and won.
        public var robada = 0, robadaGana = 0, quieta = 0, quietaGana = 0
        public var mano: Double { robada == 0 ? .nan : Double(robadaGana) / Double(robada) }
        public var mazo: Double { quieta == 0 ? .nan : Double(quietaGana) / Double(quieta) }
        /// How much drawing it adds to the chance of winning.
        public var mejora: Double { mano - mazo }
        public var error: Double { (mano * (1 - mano) / Double(max(1, robada)) + mazo * (1 - mazo) / Double(max(1, quieta))).squareRoot() }
        static func + (a: Cuenta, b: Cuenta) -> Cuenta { Cuenta(robada: a.robada + b.robada, robadaGana: a.robadaGana + b.robadaGana, quieta: a.quieta + b.quieta, quietaGana: a.quietaGana + b.quietaGana) }
    }
    public var cartas: [Cuenta], pareja: [Int: (n: Int, gana: Int)] = [:]
    public var partidas = 0, turnos = 0, primero = 0

    let cat: Catalogo
    /// The small words the second deck has; the first always has them all.
    var gramatica = Gramatica.todas
    /// Sentences said, by the small word in them, and how many had three words or more.
    public var frases = 0, conDos = 0, conSiempre = 0, conSi = 0, largas = 0, ganaA = 0
    public init(_ cat: Catalogo) { self.cat = cat; cartas = Array(repeating: Cuenta(), count: cat.fichas.count) }

    /// A forty-card deck as a draft might leave it: two colors, seventeen places, fifteen creatures or so,
    /// and each card as likely as its rarity makes it in a pack.
    func mazo(_ azar: inout Azar) -> (cartas: [Int], colores: Int) {
        let a = Int.random(in: 0..<5, using: &azar), b = (a + Int.random(in: 1..<5, using: &azar)) % 5
        return mazo(a, b, &azar)
    }
    /// A deck of two colors, for a match someone is going to play.
    public func mazo(_ a: Mana, _ b: Mana, semilla: UInt64) -> [Int] { var azar = Azar(s: semilla); return mazo(a.rawValue, b.rawValue, &azar).cartas }
    /// A tuned, curve-balanced 40-card deck (respecting the 4-copy limit) for `maestro` rivals in constructed/quick play.
    public func mazoFuerte(_ a: Mana, _ b: Mana, medidas: [String: Double], semilla: UInt64) -> [Int] {
        var azar = Azar(s: semilla)
        let m = UInt8(1 << a.rawValue | 1 << b.rawValue)
        let pool = cat.fichas.indices.filter {
            let f = cat[$0]
            return f.carta.ficha != true && f.carta.gastada != true && f.tipo != .Lugar && f.tipo != .Gramática && f.colores & ~m == 0
        }
        guard !pool.isEmpty else { return mazo(a, b, semilla: semilla) }
        var copias: [Int: Int] = [:]
        var r: [Int] = []
        // Target 15 creatures + 8 spells with a crisp 1..5+ mana curve.
        let plan: [(criatura: Bool, mvMin: Int, mvMax: Int, n: Int)] = [
            (true, 1, 1, 3), (true, 2, 2, 5), (true, 3, 3, 4), (true, 4, 4, 2), (true, 5, 9, 1),
            (false, 1, 2, 4), (false, 3, 9, 4)
        ]
        func elige(_ lista: [Int]) -> Int? {
            let legales = lista.filter { (copias[$0] ?? 0) < 4 }
            guard !legales.isEmpty else { return nil }
            let orden = legales.sorted { (medidas[cat[$0].carta.lema] ?? 0) > (medidas[cat[$1].carta.lema] ?? 0) }
            let top = Array(orden.prefix(max(3, min(7, orden.count))))
            let weights = top.map { idx -> Double in
                let iwd = max(-1.0, medidas[cat[idx].carta.lema] ?? 0)
                return exp((iwd + 2.0) * 0.25)
            }
            let sum = weights.reduce(0, +)
            var x = Double.random(in: 0..<sum, using: &azar)
            for (k, w) in weights.enumerated() { x -= w; if x <= 0 { return top[k] } }
            return top.first
        }
        for paso in plan {
            let exacto = pool.filter { (cat[$0].tipo == .Criatura) == paso.criatura && (paso.mvMin...paso.mvMax).contains(cat[$0].coste.total) }
            let respaldo = pool.filter { (cat[$0].tipo == .Criatura) == paso.criatura }
            for _ in 0..<paso.n {
                if let c = elige(exacto) ?? elige(respaldo) ?? elige(pool) {
                    copias[c, default: 0] += 1; r.append(c)
                }
            }
        }
        while r.count < 23, let c = elige(pool) { copias[c, default: 0] += 1; r.append(c) }
        var pide = [Int](repeating: 0, count: 5)
        for i in r { for k in 0..<5 { pide[k] += Int(cat[i].coste.v[k]) } }
        let deA = min(10, max(7, Int((17 * Double(pide[a.rawValue]) / Double(max(1, pide[a.rawValue] + pide[b.rawValue]))).rounded())))
        func lugares(_ d: Int) -> [Int] { cat.fichas.indices.filter { cat[$0].tipo == .Lugar && cat[$0].da == d } }
        for k in 0..<17 { r.append(lugares(k < deA ? a.rawValue : b.rawValue).randomElement(using: &azar)!) }
        return r
    }
    private func mazo(_ a: Int, _ b: Int, _ azar: inout Azar) -> (cartas: [Int], colores: Int) {
        let m = UInt8(1 << a | 1 << b)
        let peso = [10.0, 3, 1, 0.3]
        func baraja(_ criatura: Bool, _ n: Int) -> [Int] {
            let sirven = cat.fichas.indices.filter { let f = cat[$0]; return f.carta.ficha != true && f.tipo != .Lugar && f.tipo != .Gramática && (f.tipo == .Criatura) == criatura && f.colores & ~m == 0 }
            var porRareza = [Int](repeating: 0, count: 4); for i in cat.fichas.indices where cat[i].carta.ficha != true && cat[i].tipo != .Lugar && cat[i].tipo != .Gramática { porRareza[cat[i].carta.rareza.rawValue] += 1 }
            let w = sirven.map { peso[cat[$0].carta.rareza.rawValue] / Double(porRareza[cat[$0].carta.rareza.rawValue]) }, total = w.reduce(0, +)
            return (0..<n).map { _ in
                var x = Double.random(in: 0..<total, using: &azar)
                for (k, v) in w.enumerated() { x -= v; if x <= 0 { return sirven[k] } }
                return sirven.last!
            }
        }
        let c = Int.random(in: 14...16, using: &azar)
        var r = baraja(true, c) + baraja(false, 23 - c)
        var pide = [Int](repeating: 0, count: 5); for i in r { for k in 0..<5 { pide[k] += Int(cat[i].coste.v[k]) } }
        let deA = min(10, max(7, Int((17 * Double(pide[a]) / Double(max(1, pide[a] + pide[b]))).rounded())))
        func lugares(_ d: Int) -> [Int] { cat.fichas.indices.filter { cat[$0].tipo == .Lugar && cat[$0].da == d } }
        for k in 0..<17 { r.append(lugares(k < deA ? a : b).randomElement(using: &azar)!) }
        return (r, min(a, b) * 5 + max(a, b))
    }

    /// A match between two random decks, ready to be told.
    public func partida(_ semilla: UInt64) -> Partida {
        var azar = Azar(s: semilla)
        let m = [mazo(&azar), mazo(&azar)]
        return Partida(cat, m.map(\.cartas), empieza: 0, semilla: azar.next(), cuenta: true)
    }

    mutating func juega(_ semilla: UInt64) {
        var azar = Azar(s: semilla)
        let m = [mazo(&azar), mazo(&azar)], rival = Rival()
        var p = Partida(cat, m.map(\.cartas), empieza: Int.random(in: 0...1, using: &azar), semilla: azar.next())
        let empieza = p.activo
        p.jugadores[1].gramatica = gramatica
        var pasos = 0
        while pasos < 2000, p.turno < 80 { if case .fin = p.espera { break }; 
            let a = rival.decide(p)
            if case .decir(let f) = a { frases += 1; conDos += f.gramatica.contains(.dos) ? 1 : 0; conSiempre += f.gramatica.contains(.siempre) ? 1 : 0; conSi += f.gramatica.contains(.si) ? 1 : 0; largas += 1 + f.gramatica.rawValue.nonzeroBitCount + f.adjetivos.count >= 3 ? 1 : 0 }
            p.haz(a); pasos += 1
        }
        guard case .fin(let g?) = p.espera else { return }
        partidas += 1; turnos += p.turno; if g == 0 { ganaA += 1 }; if g == empieza { primero += 1 }
        for j in 0...1 {
            var queda = [Int: Int](); for c in p.jugadores[j].mazo { queda[c, default: 0] += 1 }
            for c in Set(m[j].cartas) where cat[c].tipo != .Lugar {
                let total = m[j].cartas.filter { $0 == c }.count, n = queda[c] ?? 0
                cartas[c].robada += total - n; cartas[c].quieta += n
                if g == j { cartas[c].robadaGana += total - n; cartas[c].quietaGana += n }
            }
            let q = pareja[m[j].colores] ?? (0, 0); pareja[m[j].colores] = (q.n + 1, q.gana + (g == j ? 1 : 0))
        }
    }

    public static func corre(_ cat: Catalogo, _ n: Int, semilla: UInt64 = 1, hilos: Int = 4, gramatica: Gramatica = .todas) -> Simulacion {
        let partes = UnsafeMutableBufferPointer<Simulacion>.allocate(capacity: hilos)
        partes.initialize(repeating: Simulacion(cat))
        nonisolated(unsafe) let q = partes
        DispatchQueue.concurrentPerform(iterations: hilos) { h in
            var s = Simulacion(cat); s.gramatica = gramatica
            for i in stride(from: h, to: n, by: hilos) { s.juega(semilla &* 1_000_003 &+ UInt64(i)) }
            q[h] = s
        }
        var r = Simulacion(cat)
        for s in partes {
            for i in r.cartas.indices { r.cartas[i] = r.cartas[i] + s.cartas[i] }
            for (k, v) in s.pareja { let o = r.pareja[k] ?? (0, 0); r.pareja[k] = (o.n + v.n, o.gana + v.gana) }
            r.partidas += s.partidas; r.turnos += s.turnos; r.primero += s.primero
            r.frases += s.frases; r.conDos += s.conDos; r.conSiempre += s.conSiempre; r.conSi += s.conSi; r.largas += s.largas; r.ganaA += s.ganaA
        }
        partes.deinitialize(); partes.deallocate()
        return r
    }
}
