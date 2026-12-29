import Foundation

/// The computer player. It tries each sentence it could say on a copy of the match, scores what it would lead to,
/// and says the best one. It looks one turn ahead and never looks at your hand.
public struct Rival: Sendable {
    /// How much it sees. An easier rival overlooks cards in its hand, creatures that could attack and ways to block.
    public enum Nivel: Int, CaseIterable, Codable, Sendable {
        case fácil, normal, difícil
        var olvido: Double { [0.5, 0.25, 0][rawValue] }
        public var nombre: String { ["fácil", "normal", "difícil"][rawValue] }
    }
    public let nivel: Nivel
    public init(_ nivel: Nivel = .difícil) { self.nivel = nivel }

    /// Whether something slips its mind this turn. The same thing stays forgotten all turn long.
    private func olvida(_ p: Partida, _ que: Int) -> Bool {
        guard nivel != .difícil else { return false }
        var a = Azar(s: UInt64(truncatingIfNeeded: p.turno &* 7919 &+ que &* 104_729 &+ (p.jugadores[1].mazo.first ?? 0) &* 31))
        return Double.random(in: 0..<1, using: &a) < nivel.olvido
    }

    // MARK: what things are worth, in units of about one point of strength

    static func vida(_ v: Int) -> Double { v <= 0 ? -200 : 3.3 * Double(min(v, 60)).squareRoot() }

    func criatura(_ p: Partida, _ c: Cosa) -> Double {
        let f = p.cat[c.carta], (a, t, r) = p.cuerpo(c), P = Double(a), T = Double(t - 0)
        var v = P + 0.7 * T + 0.4 - (P == 0 ? 1 : 0)
        if r.contains(.vuela) { v += 0.55 * P + 0.3 }
        if r.contains(.escurre) { v += 0.6 * P }
        if r.contains(.miedo) { v += 0.4 * P }
        if r.contains(.primero) { v += 0.35 * P }
        if r.contains(.bebe) { v += 0.45 * P }
        if r.contains(.envenena) { v += 1.4 }
        if r.contains(.vigila) { v += 0.4 }
        if r.contains(.arrolla) { v += 0.15 * P }
        if r.contains(.alcanza) { v += 0.4 }
        for (k, e, _) in f.efectos {
            switch k {
            case .turno: v += e.haz == .trae ? 4 : e.haz == .crece ? 2.6 : 1.2
            case .otra, .vida: v += 0.8
            case .hiere: v += r.isDisjoint(with: [.vuela, .escurre, .miedo]) ? 0.8 : 2
            case .ataca: v += 1.2
            case .muere: v += 1.4
            case .mientras where e.a == "mias": v += 1.2
            default: break
            }
        }
        for (k, _) in c.encima where p.cat[k].efectos.contains(where: { $0.0 == .turno }) { v += 2 }
        if c.vidas > 1 { v += 0.45 * Double(c.vidas) }
        if c.dentro != nil { v += 1.5 }
        if c.noAtaca { v *= 0.2 }
        if c.sueño > 0 { v *= 0.7 }
        if f.da != nil { v += 1 }
        return v
    }
    func cosa(_ p: Partida, _ c: Cosa) -> Double {
        let f = p.cat[c.carta]
        if f.tipo == .Criatura { return criatura(p, c) }
        if f.da != nil { return p.jugadores[c.de].lugares.count < 6 ? 2.2 : 0.8 }
        if f.equipo { return c.lleva == nil ? 1.6 : 1.2 }
        for (k, e, _) in f.efectos {
            if k == .turno { return e.haz == .nace ? 3.6 : 4.4 }
            if k == .mientras { return 1 + 0.5 * Double(p.criaturas(c.de).count) }
        }
        return 1
    }
    func enMano(_ p: Partida, _ c: Int, _ n: Int) -> Double {
        let f = p.cat[c]
        if f.tipo == .Lugar { return n < 3 ? 1.7 : n < 6 ? 1 : 0.2 }
        return f.carta.lema == "lluvia" ? 1.2 : 1.6
    }

    /// How good the match looks for `j`.
    func valora(_ p: Partida, _ j: Int) -> Double {
        if case .fin(let g) = p.espera { return g == j ? 1000 : g == nil ? 0 : -1000 }
        var v = Self.vida(p.jugadores[j].vida) - Self.vida(p.jugadores[1 - j].vida)
        for c in p.mesa { let x = cosa(p, c); v += c.de == j ? x : -x }
        let n = p.jugadores[j].lugares.count
        for c in p.jugadores[j].mano { v += enMano(p, c, n) }
        v -= 1.5 * Double(p.jugadores[1 - j].mano.count)
        for k in 0...1 { let s = k == j ? 1.0 : -1; v += s * (1.25 * Double(min(p.jugadores[k].lugares.count, 7)) + 0.6 * Double(p.jugadores[k].tinta)) }
        for t in p.trampas { if case .criatura(let id) = t.objeto, let i = p.indice(id) { v += (t.de == j ? 1 : -1) * (0.7 * criatura(p, p.mesa[i]) + 0.8) } }
        for t in p.repetidas {
            var x = p.cat[t.carta].objetivo == .rival ? 5 : 3.5
            if case .criatura(let id) = t.objeto, let i = p.indice(id) { x = 0.5 * criatura(p, p.mesa[i]) + 0.5 }
            v += (t.de == j ? 1 : -1) * x
        }
        if let s = p.siesta { v += s == j ? 4 : -4 }
        if let c = p.corona { v += c == j ? 3.4 : -3.4 }
        return v
    }
    /// What the rival's next attack could cost, given who is left awake to block.
    func peligro(_ p: Partida, _ j: Int) -> Double {
        if p.siesta != nil { return 0 }
        var libres = p.criaturas(j).filter { !$0.girada && !$0.noBloquea }, golpe = 0
        for a in p.criaturas(1 - j).filter({ !$0.noAtaca && $0.sueño == 0 }).sorted(by: { p.cuerpo($0).p > p.cuerpo($1).p }) {
            if let k = libres.indices.filter({ p.puedeBloquear(libres[$0], a) }).max(by: { p.cuerpo(libres[$0]).t < p.cuerpo(libres[$1]).t }) { libres.remove(at: k) } else { golpe += p.cuerpo(a).p }
        }
        let v = p.jugadores[j].vida
        return golpe >= v ? 40 : 0.6 * (Self.vida(v) - Self.vida(v - golpe))
    }

    // MARK: what can be said

    func blancos(_ f: Ficha, _ p: Partida, _ j: Int) -> [Objetivo] {
        switch f.objetivo {
        case .nada: return [.nada]
        case .rival: return p.criaturas(1 - j).map { .criatura($0.id) }
        case .mia: return p.criaturas(j).map { .criatura($0.id) }
        case .criatura: return p.mesa.filter(p.esCriatura).map { .criatura($0.id) }
        case .cualquiera: return p.mesa.filter(p.esCriatura).map { .criatura($0.id) } + [.jugador(1 - j)]
        }
    }
    /// Every sentence `j` can say now, leaving out ones that differ only in which copy of a card they use.
    /// The computer only weighs its two strongest creatures as subjects; with `todas`, any creature can be one.
    public func frases(_ p: Partida, _ j: Int, rapidas: Bool, todas: Bool = false) -> [Frase] {
        let mano = p.jugadores[j].mano
        var vistas = Set<Int>(), r: [Frase] = []
        let g = p.jugadores[j].gramatica, ser = mano.indices.filter { p.cat[mano[$0]].tipo == .Adjetivo && p.cat[mano[$0]].carta.subtipo == "ser" }
        func con(_ f: Frase, _ k: Gramatica) -> Frase { var x = f; x.gramatica = k; return x }
        func añade(_ f: Frase) { if p.puedePagar(j, p.coste(f, j)) { r.append(f) } }
        for (i, c) in mano.enumerated() where vistas.insert(c).inserted {
            let f = p.cat[c]
            if f.tipo == .Lugar || f.hace(.contra) { continue }
            if rapidas && !f.rapida { continue }
            guard p.puedePagar(j, f.coste) else { continue }
            // Nobody is asked what he has when he has nothing, or who attacks when nobody can.
            if f.hace(.tira), p.jugadores[1 - j].mano.isEmpty { continue }
            if f.tipo == .Pregunta, f.hace(.duerme), Acertijo.quién(p, a: 1 - j, nivel: 1, semilla: 1) == nil { continue }
            var objetos = blancos(f, p, j)
            if objetos.isEmpty { if f.tipo == .Criatura { objetos = [.nada] } else { continue } }
            let mias = p.criaturas(j).filter { $0.sueño == 0 }.sorted { p.cuerpo($0).p > p.cuerpo($1).p }
            for o in objetos {
                var b = Frase(carta: i); b.objeto = o
                if f.hace(.hoy) && f.carta.persona == "criatura" && f.objetivo == .nada {      // two dance
                    for x in mias.indices { for y in mias.indices where y > x { b.sujetos = [mias[x].id, mias[y].id]; añade(b) } }
                    continue
                }
                guard f.conSujeto else {
                    añade(b)
                    if !rapidas {
                        if g.contains(.dos), f.tipo == .Criatura || f.habitual { añade(con(b, .dos)) }
                        if g.contains(.siempre), f.habitual { añade(con(b, .siempre)) }
                        if g.contains(.si), f.condicional, case .criatura(let id) = o, p.mesa[p.indice(id)!].de != j { añade(con(b, .si)) }
                    }
                    if f.tipo == .Criatura {
                        for a in ser {
                            var x = b; x.adjetivos = [a]; añade(x)
                            if g.contains(.dos) { añade(con(x, .dos)) }
                            for a2 in ser where a2 > a && mano[a2] != mano[a] { x.adjetivos = [a, a2]; añade(x) }
                        }
                    }
                    continue
                }
                for (n, s) in mias.filter({ o != .criatura($0.id) }).prefix(f.hace(.presta) ? 6 : todas ? 99 : 2).enumerated() {
                    if f.hace(.presta), s.girada || p.ataque.contains(s.id) { continue }
                    // Only a weaker creature can be eaten.
                    if f.hace(.come), case .criatura(let id) = o, p.cuerpo(p.mesa[p.indice(id)!]).p >= p.cuerpo(s).p { continue }
                    b.sujetos = [s.id]; añade(b)
                    if n > 0, !todas { continue }
                    if !rapidas, f.habitual {
                        if g.contains(.dos) { añade(con(b, .dos)) }
                        if g.contains(.siempre) { añade(con(b, .siempre)) }
                        if g.contains(.si), f.objetivo == .rival { añade(con(b, .si)) }
                        for a in ser { var x = b; x.adjetivos = [a]; añade(x); if g.contains(.siempre) { añade(con(x, .siempre)) } }
                    }
                    if f.plural != nil {
                        for s2 in mias.filter({ $0.id != s.id && o != .criatura($0.id) }).prefix(todas ? 99 : 1) {
                            b.sujetos = [s.id, s2.id]; añade(b)
                            if todas, s2.carta != s.carta { for a in ser { var x = b; x.adjetivos = [a]; añade(x) } }
                        }
                        b.sujetos = [s.id]
                    }
                }
            }
        }
        return r
    }

    // MARK: deciding

    public func decide(_ p: Partida) -> Accion {
        let j = p.decide
        switch p.espera {
        case .fin: return .pasar
        case .responder(let d):
            var con = p, sin = p; con.cuenta = false; sin.cuenta = false
            con.espera = .principal; con.resuelve(d)
            guard let i = p.jugadores[j].mano.firstIndex(where: { p.cat[$0].hace(.contra) }) else { return .pasar }
            return valora(sin, j) - valora(con, j) > 2.6 ? .decir(Frase(carta: i)) : .pasar
        case .bloquear: return .bloquear(bloqueos(p).filter { !olvida(p, $0.quien) })
        case .truco: return truco(p, j)
        case .principal: return principal(p, j)
        }
    }

    /// Something quick that is only good in the middle of an attack.
    private func esTruco(_ f: Ficha) -> Bool {
        f.rapida && f.efectos.contains { [.hoy, .protege, .esquiva, .presta].contains($0.1.haz) && ($0.1.t ?? 0) >= 0 }
    }

    private func principal(_ p: Partida, _ j: Int) -> Accion {
        let mano = p.jugadores[j].mano
        if !p.jugadores[j].haIdo, let i = mejorLugar(p, j) { return .ir(i) }
        // With a trick in hand and mana for it, attack before spending the mana on anything else.
        if !p.haAtacado, mano.contains(where: { esTruco(p.cat[$0]) && p.puedePagar(j, p.cat[$0].coste) }), case let a = ataque(p, j), !a.isEmpty { return .atacar(a) }
        let base = valora(p, j), guarda = mano.first { p.cat[$0].hace(.contra) }.map { p.cat[$0].coste }
        var mejor: (Frase, Double)?
        for f in frases(p, j, rapidas: false) {
            let c = p.cat[mano[f.carta]]
            if olvida(p, -1 - mano[f.carta]) { continue }
            // Tricks wait for the attack.
            if c.rapida, !f.gramatica.contains(.si), esTruco(c) { continue }
            let q = p.tras(f, j)
            var v = valora(q, j) - base + 0.12 * Double(p.coste(f, j).total)
            if let g = guarda, p.puedePagar(j, g), !q.puedePagar(j, g) { v -= 1.1 }
            if v > (mejor?.1 ?? 0.1) { mejor = (f, v) }
        }
        if let m = mejor { return .decir(m.0) }
        if p.puedePagar(j, Coste("1")), let o = p.mesa.first(where: { $0.de == j && p.cat[$0.carta].equipo && $0.lleva == nil }),
           let c = p.criaturas(j).max(by: { criatura(p, $0) < criatura(p, $1) }) { return .coger(objeto: o.id, criatura: c.id) }
        if !p.haAtacado, case let a = ataque(p, j), !a.isEmpty { return .atacar(a) }
        return .pasar
    }
    private func mejorLugar(_ p: Partida, _ j: Int) -> Int? {
        let g = p.jugadores[j]
        var hay = [Int](repeating: 0, count: 6), pide = [Int](repeating: 0, count: 5)
        for l in g.lugares { hay[p.cat[l.carta].da ?? 5] += 1 }
        for c in g.mano { for i in 0..<5 { pide[i] += Int(p.cat[c].coste.v[i]) } }
        return g.mano.indices.filter { p.cat[g.mano[$0]].tipo == .Lugar }.max { a, b in
            func v(_ i: Int) -> Int { let d = p.cat[g.mano[i]].da ?? 5; return d == 5 ? 6 : pide[d] * 4 / (1 + hay[d] * 2) }
            return v(a) < v(b)
        }
    }

    private func acabaAtaque(_ p: Partida) -> Partida {
        var q = p; q.cuenta = false
        while true {
            switch q.espera {
            case .bloquear: q.haz(.bloquear(bloqueos(q)))
            case .truco: q.haz(.pasar)
            default: return q
            }
        }
    }
    func ataque(_ p: Partida, _ j: Int) -> [Int] {
        let pueden = p.criaturas(j).filter { p.puedeAtacar($0) && p.cuerpo($0).p > 0 && !(p.decide == j && olvida(p, $0.id)) }.sorted { p.cuerpo($0).p > p.cuerpo($1).p }
        guard !pueden.isEmpty else { return [] }
        func prueba(_ ids: [Int]) -> Double {
            var q = p; q.cuenta = false
            // It knows a sentence is waiting and what the grammar gives away about it, but not whom it names.
            var miedo = 0.0
            for t in p.trampas where t.de != j {
                guard case .criatura(let id) = t.objeto, let i = p.indice(id) else { continue }
                let g = p.cat[p.mesa[i].carta].carta.genero, pueden = p.criaturas(j).filter { p.cat[$0.carta].carta.genero == g }
                for c in pueden where ids.contains(c.id) { miedo += 0.6 * criatura(p, c) / Double(pueden.count) }
            }
            q.trampas.removeAll { $0.de != j }
            q.haz(.atacar(ids))
            let r = acabaAtaque(q); return valora(r, j) - peligro(r, j) - miedo
        }
        var van: [Int] = [], mejor = valora(p, j) - peligro(p, j) + 0.05
        for c in pueden where p.cuerpo(c).p > 0 { let v = prueba(van + [c.id]); if v > mejor { mejor = v; van.append(c.id) } }
        // A crowd can get through where no one of them could: try the strongest two, three, … together, then leave out whoever isn't helping.
        for k in stride(from: 2, through: pueden.count, by: 1) { let g = pueden.prefix(k).map(\.id); if g.count > van.count || Set(g) != Set(van), case let v = prueba(g), v > mejor { mejor = v; van = g } }
        for id in van where van.count > 1 { let g = van.filter { $0 != id }, v = prueba(g); if v > mejor { mejor = v; van = g } }
        return van
    }

    public func bloqueos(_ p: Partida) -> [Bloqueo] {
        let d = p.decide, vida = p.jugadores[d].vida
        let atacan = p.ataque.compactMap(p.indice).map { p.mesa[$0] }.map { ($0, p.cuerpo($0), criatura(p, $0)) }.sorted { $0.1.p > $1.1.p }
        var libres = p.criaturas(d).filter { !$0.girada }.map { ($0, p.cuerpo($0), criatura(p, $0)) }
        var r: [Bloqueo] = [], pasa = atacan.reduce(0) { $0 + $1.1.p }
        typealias X = (Cosa, (p: Int, t: Int, r: Rasgos), Double)
        func mata(_ x: X, _ y: X) -> Bool {
            guard x.1.p > 0, x.1.p >= y.1.t - y.0.daño || x.1.r.contains(.envenena) else { return false }
            return !(y.1.r.contains(.primero) && !x.1.r.contains(.primero) && (y.1.p >= x.1.t - x.0.daño || y.1.r.contains(.envenena)))
        }
        for a in atacan {
            let ahorra = Self.vida(max(1, vida)) - Self.vida(max(1, vida) - min(a.1.p, max(1, vida) - 1))
            var mejor: ([Int], Double) = ([], 0.15)
            for (i, b) in libres.enumerated() where p.puedeBloquear(b.0, a.0) {
                let v = (mata(b, a) ? a.2 / (a.0.vidas > 1 ? 6 : 1) : 0) - (mata(a, b) ? b.2 / (b.0.vidas > 1 ? 6 : 1) : 0) + ahorra
                if v > mejor.1 { mejor = ([i], v) }
                guard !mata(b, a) else { continue }
                for k in libres.indices where k > i && p.puedeBloquear(libres[k].0, a.0) && b.1.p + libres[k].1.p >= a.1.t - a.0.daño {
                    let c = libres[k], pierdo = max(a.1.p >= b.1.t ? b.2 : 0, a.1.p >= c.1.t ? c.2 : 0)
                    let v = a.2 - pierdo - 0.4 + ahorra
                    if v > mejor.1 { mejor = ([i, k], v) }
                }
            }
            if !mejor.0.isEmpty { r += mejor.0.map { Bloqueo(quien: libres[$0].0.id, a: a.0.id) }; for i in mejor.0.sorted(by: >) { libres.remove(at: i) }; pasa -= a.1.p }
        }
        // Someone has to stand in the way.
        for a in atacan where pasa >= vida && !r.contains(where: { $0.a == a.0.id }) {
            if let i = libres.indices.filter({ p.puedeBloquear(libres[$0].0, a.0) }).min(by: { libres[$0].2 < libres[$1].2 }) { r.append(Bloqueo(quien: libres.remove(at: i).0.id, a: a.0.id)); pasa -= a.1.p }
        }
        return r
    }

    private func truco(_ p: Partida, _ j: Int) -> Accion {
        func final(_ q: Partida) -> Double { var x = q; x.cuenta = false; while case .truco = x.espera { x.haz(.pasar) }; return valora(x, j) }
        let base = final(p.sinManos(1 - j)); var mejor: (Frase, Double)?
        for f in frases(p, j, rapidas: true) {
            let v = final(p.tras(f, j).sinManos(1 - j)) - base
            if v > (mejor?.1 ?? 0.7) { mejor = (f, v) }
        }
        return mejor.map { .decir($0.0) } ?? .pasar
    }
}

extension Partida {
    /// The match after a sentence that nobody answers.
    func tras(_ f: Frase, _ j: Int) -> Partida {
        var q = self; q.cuenta = false
        let otra = q.jugadores[1 - j].mano; q.jugadores[1 - j].mano = otra.map { _ in cat.indice["perro"]! }
        let antes = q.espera, quien = q.decide
        q.haz(.decir(f))
        if case .fin = q.espera { return q }
        q.jugadores[1 - j].mano = Array(otra.prefix(q.jugadores[1 - j].mano.count))
        q.espera = antes; q.decide = quien
        return q
    }
    /// The same match with a hand that can't act, so that the computer player doesn't plan around cards it can't see.
    func sinManos(_ j: Int) -> Partida { var q = self; q.jugadores[j].mano = q.jugadores[j].mano.map { _ in cat.indice["perro"]! }; return q }
}
