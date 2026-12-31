import Foundation

/// The computer player. It tries each sentence it could say on a copy of the match, scores what it would lead to,
/// and says the best one. It looks one turn ahead and never looks at your hand.
public struct Rival: Sendable {
    /// How much it sees and how far it plans. Easier rivals overlook options; `maestro` searches whole turns,
    /// exact combat/ambush blocks, and the opponent's crackback without ever peeking at hidden cards.
    public enum Nivel: Int, CaseIterable, Codable, Sendable {
        case fácil, normal, difícil, maestro
        var olvido: Double { [0.5, 0.25, 0, 0][rawValue] }
        public var nombre: String { ["fácil", "normal", "difícil", "maestro"][rawValue] }
        public var en: String { ["easy", "fair", "hard", "master"][rawValue] }
    }
    public let nivel: Nivel
    public init(_ nivel: Nivel = .difícil) { self.nivel = nivel }

    /// Whether something slips its mind this turn. The same thing stays forgotten all turn long.
    private func olvida(_ p: Partida, _ que: Int) -> Bool {
        guard nivel.olvido > 0 else { return false }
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
        return f.tipo == .Objeto ? 0 : 1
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
            if f.tipo == .Lugar { continue }
            if rapidas && !f.rapida { continue }
            guard p.puedePagar(j, f.coste) else { continue }
            if f.hace(.contra) {
                // "No" answers any rival sentence on the stack (or any sentence in full control).
                for d in p.pila.reversed() where (todas && p.control[j]) || d.de != j {
                    var b = Frase(carta: i); b.objeto = .dicha(d.id); añade(b)
                }
                continue
            }
            if f.hace(.esquiva), p.criaturas(j).isEmpty { continue }
            // Nobody is asked what he has when he has nothing, where a card is in an empty deck, or who attacks when nobody can.
            if f.hace(.busca), f.tipo == .Pregunta, !p.jugadores[j].mazo.contains(where: { [.Lugar, .Criatura, .Objeto].contains(p.cat[$0].tipo) }) { continue }
            if f.hace(.tira), p.jugadores[1 - j].mano.isEmpty { continue }
            if f.tipo == .Pregunta, f.hace(.duerme), !p.criaturas(1 - j).contains(where: { !$0.noAtaca && p.cuerpo($0).p > 0 && !p.cuerpo($0).r.contains(.quieto) }) { continue }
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
                        if f.tipo == .Criatura {
                            for a in ser {
                                var x = b; x.adjetivos = [a]; añade(x)
                                if g.contains(.dos) { añade(con(x, .dos)) }
                                for a2 in ser where a2 > a && mano[a2] != mano[a] { x.adjetivos = [a, a2]; añade(x) }
                            }
                        }
                    }
                    continue
                }
                let elegibles = mias.filter { o != .criatura($0.id) }
                let candidatosSujeto: [Cosa]
                if f.hace(.presta) {
                    candidatosSujeto = Array(elegibles.prefix(6))
                } else if todas {
                    candidatosSujeto = elegibles
                } else {
                    var elegidos = Array(elegibles.prefix(2))
                    // Always consider deathtouch and lifelink creatures as bite/hit subjects even if smaller.
                    for extra in elegibles.dropFirst(2) {
                        let r = p.cuerpo(extra).r
                        if (r.contains(.envenena) || r.contains(.bebe)), !elegidos.contains(where: { $0.id == extra.id }) {
                            elegidos.append(extra)
                        }
                    }
                    candidatosSujeto = elegidos
                }
                for (n, s) in candidatosSujeto.enumerated() {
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
        if nivel == .maestro {
            switch p.espera {
            case .fin: return .pasar
            case .pregunta(let d): return eligePregunta(p, d)
            case .bloquear: return .bloquear(bloqueosMaestro(p))
            case .prioridad(let paso): return prioridadMaestro(p, j, en: paso)
            case .principal: return principalMaestro(p, j)
            }
        }
        switch p.espera {
        case .fin: return .pasar
        case .pregunta(let d): return eligePregunta(p, d)
        case .bloquear: return .bloquear(bloqueos(p).filter { !olvida(p, $0.quien) })
        case .prioridad(let paso): return prioridad(p, j, en: paso)
        case .principal: return principal(p, j)
        }
    }

    func eligePregunta(_ p: Partida, _ d: Dicha) -> Accion {
        let f = p.cat[d.carta]
        if f.hace(.busca) { return .respondePregunta(carta: d.pide ?? p.mejorNombre(d.de).map { p.jugadores[d.de].mazo[$0] }, criatura: nil) }
        if f.hace(.tira) { return .respondePregunta(carta: nil, criatura: nil) }
        let mejor = p.criaturas(1 - d.de).filter { !$0.noAtaca && p.cuerpo($0).p > 0 && !p.cuerpo($0).r.contains(.quieto) }.max { p.cuerpo($0).p + p.cuerpo($0).t < p.cuerpo($1).p + p.cuerpo($1).t }?.id
        return .respondePregunta(carta: nil, criatura: mejor)
    }

    /// Something quick that is only good in combat or in response, never on an empty main phase.
    private func esTruco(_ f: Ficha) -> Bool {
        f.rapida && (f.hace(.salva) || f.hace(.despierta) || f.efectos.contains { [.hoy, .protege, .esquiva, .presta].contains($0.1.haz) && ($0.1.t ?? 0) >= 0 })
    }
    /// Something quick best held for the rival's turn (flash creatures and instant draw).
    private func esperaRival(_ f: Ficha) -> Bool {
        f.rapida && (f.tipo == .Criatura || (f.tipo == .Verbo && f.hace(.roba) && f.objetivo == .nada))
    }
    /// A main-phase play that directly changes how this turn's attack will go.
    private func paraAtaque(_ f: Ficha, _ p: Partida, _ j: Int) -> Bool {
        if f.tipo == .Criatura {
            let daPrisa = p.mesa.contains { $0.de == j && p.cat[$0.carta].efectos.contains { $0.0 == .mientras && $0.1.a == "mias" && $0.2.contains(.rapido) } }
            return daPrisa || f.rasgos.contains(.rapido) || f.efectos.contains { $0.0 == .viene && [.calla, .mata, .hiere, .duerme, .rana, .traga].contains($0.1.haz) } || f.efectos.contains { $0.0 == .mientras && $0.1.a == "mias" }
        }
        if f.equipo || f.encima { return true }
        return f.efectos.contains { ($0.0 == .mientras && $0.1.a == "mias") || [.mata, .hiere, .golpea, .come, .vuelve, .todosVuelven, .duerme, .calla, .crece, .hoy, .nunca, .copia].contains($0.1.haz) }
    }

    private func principal(_ p: Partida, _ j: Int) -> Accion {
        let mano = p.jugadores[j].mano
        if !p.jugadores[j].haIdo, let i = mejorLugar(p, j) { return .ir(i) }
        let guardaContra = mano.first { p.cat[$0].hace(.contra) }.map { p.cat[$0].coste }
        let guardaRapida = mano.first { let f = p.cat[$0]; return f.rapida && !f.hace(.contra) && !esTruco(f) }.map { p.cat[$0].coste }
        let base = valora(p, j)
        // Before combat, check combat-relevant spells first, then attack with open mana (Main 2 plays the rest).
        let quiereAtacar = !p.haAtacado && p.criaturas(j).contains { p.puedeAtacar($0) && p.cuerpo($0).p > 0 }
        let candidatos = frases(p, j, rapidas: false)
        func escoge(_ soloCombate: Bool) -> (Frase, Double)? {
            var mejor: (Frase, Double)?
            for f in candidatos {
                let c = p.cat[mano[f.carta]]
                if olvida(p, -1 - mano[f.carta]) { continue }
                if c.rapida, !f.gramatica.contains(.si), esTruco(c) { continue }
                if esperaRival(c), f.adjetivos.isEmpty, f.gramatica.isEmpty { continue }
                if soloCombate, !paraAtaque(c, p, j), f.adjetivos.isEmpty { continue }
                let q = p.tras(f, j)
                var v = valora(q, j) - base + 0.12 * Double(p.coste(f, j).total)
                if let g = guardaContra, p.puedePagar(j, g), !q.puedePagar(j, g) { v -= 1.3 }
                else if let g = guardaRapida, p.puedePagar(j, g), !q.puedePagar(j, g) { v -= 0.7 }
                if v > (mejor?.1 ?? 0.1) { mejor = (f, v) }
            }
            return mejor
        }
        if quiereAtacar {
            if let m = escoge(true) { return .decir(m.0) }
            if p.puedePagar(j, Coste("1")), let o = p.mesa.first(where: { $0.de == j && p.cat[$0.carta].equipo && $0.lleva == nil }),
               let c = p.criaturas(j).max(by: { criatura(p, $0) < criatura(p, $1) }) { return .coger(objeto: o.id, criatura: c.id) }
            let a = ataque(p, j)
            if !a.isEmpty { return .atacar(a) }
        }
        if let m = escoge(false) { return .decir(m.0) }
        if p.puedePagar(j, Coste("1")), let o = p.mesa.first(where: { $0.de == j && p.cat[$0.carta].equipo && $0.lleva == nil }),
           let c = p.criaturas(j).max(by: { criatura(p, $0) < criatura(p, $1) }) { return .coger(objeto: o.id, criatura: c.id) }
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

    private func acabaAtaque(_ p: Partida, conTruco j: Int? = nil) -> Partida {
        var q = p.sinManos(1 - p.activo); q.cuenta = false; q.control = [false, false]
        var trucoUsado = false
        for _ in 0..<20 {
            switch q.espera {
            case .bloquear: q.haz(.bloquear(bloqueos(q)))
            case .pregunta(let d): q.haz(eligePregunta(q, d))
            case .prioridad(.bloqueo) where j != nil && q.decide == j && !trucoUsado && q.pila.isEmpty && !q.bloqueos.isEmpty:
                trucoUsado = true
                q.haz(trucoEnAtaque(q, j!))
            case .prioridad: q.haz(.pasar)
            default: return q
            }
        }
        return q
    }
    /// Fast check for a combat trick during attack lookahead: only considers buffs/protection/removal on creatures in this combat.
    private func trucoEnAtaque(_ p: Partida, _ j: Int) -> Accion {
        let base = resuelvePila(p, para: j)
        let enCombate = Set(p.ataque + p.bloqueos.map(\.quien))
        var mejor: (Frase, Double)?
        for f in frases(p, j, rapidas: true) {
            let c = p.cat[p.jugadores[j].mano[f.carta]]
            if c.tipo == .Criatura || c.hace(.contra) { continue }
            if case .criatura(let id) = f.objeto, !enCombate.contains(id) { continue }
            var q = p; q.cuenta = false
            q.haz(.decir(f))
            let delta = resuelvePila(q, para: j) - base
            if delta > 0.6, delta > (mejor?.1 ?? -.infinity) { mejor = (f, delta) }
        }
        return mejor.map { .decir($0.0) } ?? .pasar
    }
    func ataque(_ p: Partida, _ j: Int) -> [Int] {
        let pueden = p.criaturas(j).filter { p.puedeAtacar($0) && p.cuerpo($0).p > 0 && !(p.decide == j && olvida(p, $0.id)) }.sorted { p.cuerpo($0).p > p.cuerpo($1).p }
        guard !pueden.isEmpty else { return [] }
        let tieneTruco = p.jugadores[j].mano.contains { let f = p.cat[$0]; return f.rapida && f.tipo != .Criatura && !f.hace(.contra) && p.puedePagar(j, f.coste) }
        func prueba(_ ids: [Int]) -> Double {
            var q = p.sinManos(1 - j); q.cuenta = false; q.control = [false, false]
            // It knows a sentence is waiting and what the grammar gives away about it, but not whom it names.
            var miedo = 0.0
            for t in p.trampas where t.de != j {
                guard case .criatura(let id) = t.objeto, let i = p.indice(id) else { continue }
                let g = p.cat[p.mesa[i].carta].carta.genero, pueden = p.criaturas(j).filter { p.cat[$0.carta].carta.genero == g }
                for c in pueden where ids.contains(c.id) { miedo += 0.6 * criatura(p, c) / Double(pueden.count) }
            }
            q.trampas.removeAll { $0.de != j }
            q.haz(.atacar(ids))
            let r = acabaAtaque(q, conTruco: tieneTruco ? j : nil); return valora(r, j) - peligro(r, j) - miedo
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

    /// Resolves the stack (and any in-progress combat) assuming neither side plays anything else, without flipping the turn at `.final`.
    private func resuelvePila(_ q: Partida, para j: Int) -> Double {
        var x = q.sinManos(1 - j); x.cuenta = false; x.control = [false, false]
        for _ in 0..<30 {
            switch x.espera {
            case .fin, .principal: return valora(x, j)
            case .pregunta(let d): x.haz(eligePregunta(x, d))
            case .bloquear: x.haz(.bloquear(bloqueos(x)))
            case .prioridad(.final) where x.pila.isEmpty: return valora(x, j)
            case .prioridad: x.haz(.pasar)
            }
        }
        return valora(x, j)
    }

    private func prioridad(_ p: Partida, _ j: Int, en paso: Partida.Paso) -> Accion {
        if p.pila.isEmpty, paso == .final, j == p.activo { return .pasar }
        let base = resuelvePila(p, para: j), enFinalVacio = p.pila.isEmpty && paso == .final
        var mejor: (Frase, Double)?
        for f in frases(p, j, rapidas: true) {
            let c = p.cat[p.jugadores[j].mano[f.carta]]
            if olvida(p, -1 - p.jugadores[j].mano[f.carta]) { continue }
            if p.pila.isEmpty {
                if paso == .ataque && !c.utilEnAtaque { continue }
                if paso == .final && !c.utilAlFinal { continue }
            }
            // Instant draw waits for the rival's end step so mana stays open for answers.
            if c.tipo == .Verbo && c.hace(.roba) && c.objetivo == .nada && !enFinalVacio { continue }
            var q = p.sinManos(1 - j); q.cuenta = false; q.control = [false, false]
            q.haz(.decir(f))
            var delta = resuelvePila(q, para: j) - base
            // Flash creatures wait for the rival's end step unless playing them early actually changes combat or the stack.
            if c.tipo == .Criatura && !enFinalVacio {
                var solo = p; solo.cuenta = false
                let id = solo.entra(p.jugadores[j].mano[f.carta], de: j, dueño: j, ficha: false)
                let estatico = solo.indice(id).map { criatura(solo, solo.mesa[$0]) } ?? 0
                delta -= estatico - enMano(p, p.jugadores[j].mano[f.carta], p.jugadores[j].lugares.count)
            }
            let umbral: Double = c.hace(.contra) ? 1.2 : enFinalVacio ? 0.35 : 0.55
            if delta > umbral, delta > (mejor?.1 ?? -.infinity) { mejor = (f, delta) }
        }
        return mejor.map { .decir($0.0) } ?? .pasar
    }

    // MARK: maestro (deep full-turn search, exact combat/ambush blocking, 2-ply crackback)

    private func criaturaMaestro(_ p: Partida, _ c: Cosa, _ j: Int) -> Double {
        let f = p.cat[c.carta], (a, t, r) = p.cuerpo(c), P = Double(a), T = Double(t)
        let oppVida = p.jugadores[1 - c.de].vida
        let carrera = oppVida <= 8 ? 1.25 : 1.0
        var v = P + 0.72 * T + 0.4 - (P == 0 ? 1.0 : 0)
        if r.contains(.vuela) { v += (0.58 * P + 0.35) * carrera }
        if r.contains(.escurre) { v += 0.65 * P * carrera }
        if r.contains(.miedo) { v += 0.42 * P * carrera }
        if r.contains(.primero) { v += 0.38 * P }
        if r.contains(.bebe) { v += 0.5 * P * (p.jugadores[c.de].vida <= 10 ? 1.35 : 1.0) }
        if r.contains(.envenena) { v += 1.55 }
        if r.contains(.vigila) { v += 0.45 }
        if r.contains(.arrolla) { v += 0.2 * P * carrera }
        if r.contains(.alcanza) { v += 0.45 }
        let otrasMias = Double(max(0, p.criaturas(c.de).count - 1))
        for (k, e, _) in f.efectos {
            switch k {
            case .turno: v += e.haz == .trae ? 4.4 : e.haz == .crece ? 2.9 : 1.3
            case .otra, .vida: v += 0.9
            case .hiere:
                let ev = !r.isDisjoint(with: [.vuela, .escurre, .miedo])
                v += e.haz == .quita ? (ev ? 2.6 : 1.5) : (ev ? 2.3 : 1.1)
            case .ataca:
                if e.a == "atacantes" { v += 1.5 + 0.65 * otrasMias }
                else if e.haz == .duerme { v += 2.3 }
                else { v += 1.3 }
            case .muere: v += e.haz == .vuelve ? 1.7 : 1.4
            case .mientras where e.a == "mias": v += 1.0 + 0.65 * otrasMias
            default: break
            }
        }
        for (k, _) in c.encima where p.cat[k].efectos.contains(where: { $0.0 == .turno }) { v += 2.0 }
        if c.vidas > 1 { v += 0.52 * Double(c.vidas) }
        if c.dentro != nil { v += 1.8 }
        if c.noAtaca { v *= 0.22 }
        if c.sueño > 0 { v *= 0.68 }
        if f.da != nil { v += p.jugadores[c.de].lugares.count < 5 ? 1.6 : 0.4 }
        return v
    }

    private func cosaMaestro(_ p: Partida, _ c: Cosa, _ j: Int) -> Double {
        let f = p.cat[c.carta]
        if f.tipo == .Criatura { return criaturaMaestro(p, c, j) }
        if f.da != nil { return p.jugadores[c.de].lugares.count < 6 ? 2.2 : 0.7 }
        if f.equipo { return c.lleva == nil ? 1.1 : 1.45 }
        for (k, e, _) in f.efectos {
            if k == .turno { return e.haz == .nace ? 3.5 : 4.6 }
            if k == .mientras { return 1.0 + 0.55 * Double(p.criaturas(c.de).count) }
        }
        return f.tipo == .Objeto ? 0 : 1.0
    }

    private func enManoMaestro(_ p: Partida, _ c: Int, _ tierras: Int) -> Double {
        let f = p.cat[c]
        if f.tipo == .Lugar { return tierras < 3 ? 1.8 : tierras < 5 ? 1.1 : tierras < 7 ? 0.45 : 0.1 }
        var v = 1.55 + 0.06 * Double(min(6, f.coste.total))
        if f.hace(.contra) { v += 0.2 }
        if f.carta.lema == "lluvia" { v = tierras < 5 ? 1.6 : 0.8 }
        return v
    }

    func valoraMaestro(_ p: Partida, _ j: Int) -> Double {
        if case .fin(let g) = p.espera { return g == j ? 1000 : g == nil ? 0 : -1000 }
        let miV = p.jugadores[j].vida, suV = p.jugadores[1 - j].vida
        var v = 3.5 * Double(min(max(0, miV), 60)).squareRoot() - 3.5 * Double(min(max(0, suV), 60)).squareRoot()
        if suV <= 6 { v += Double(7 - max(0, suV)) * 0.65 }
        if miV <= 6 { v -= Double(7 - max(0, miV)) * 0.85 }
        for c in p.mesa { let x = cosaMaestro(p, c, j); v += c.de == j ? x : -x }
        let n = p.jugadores[j].lugares.count
        for c in p.jugadores[j].mano { v += enManoMaestro(p, c, n) }
        v -= 1.65 * Double(p.jugadores[1 - j].mano.count)
        for k in 0...1 {
            let s = k == j ? 1.0 : -1.0
            v += s * (1.25 * Double(min(p.jugadores[k].lugares.count, 7)) + 0.65 * Double(p.jugadores[k].tinta))
        }
        for t in p.trampas {
            if case .criatura(let id) = t.objeto, let i = p.indice(id) {
                v += (t.de == j ? 1 : -1) * (0.7 * criaturaMaestro(p, p.mesa[i], j) + 0.8)
            }
        }
        for t in p.repetidas {
            var x = p.cat[t.carta].objetivo == .rival ? 5.2 : 3.6
            if case .criatura(let id) = t.objeto, let i = p.indice(id) { x = 0.55 * criaturaMaestro(p, p.mesa[i], j) + 0.5 }
            v += (t.de == j ? 1 : -1) * x
        }
        if let s = p.siesta { v += s == j ? 4.2 : -4.2 }
        if let c = p.corona { v += c == j ? 3.8 : -3.8 }
        return v
    }

    /// Value of untapped mana held up at end of turn for real instant-speed plays in hand.
    private func potencialRapido(_ p: Partida, _ j: Int) -> Double {
        var bonus = 0.0
        var vistas = Set<Int>()
        let manoRival = p.jugadores[1 - j].mano.count
        for c in p.jugadores[j].mano where vistas.insert(c).inserted {
            let f = p.cat[c]
            guard f.rapida, p.puedePagar(j, f.coste) else { continue }
            if f.hace(.contra) {
                bonus = max(bonus, manoRival > 0 ? 1.35 : 0.35)
            } else if f.tipo == .Verbo && f.hace(.roba) && f.objetivo == .nada {
                bonus = max(bonus, 1.45)
            } else if f.tipo == .Criatura {
                bonus = max(bonus, 0.95)
            } else if f.hace(.mata) || f.hace(.vuelve) || f.hace(.hiere) || f.efectos.contains(where: { $0.1.haz == .hoy && ($0.1.t ?? 0) < 0 }) {
                bonus = max(bonus, 0.65)
            } else if esTruco(f) {
                bonus = max(bonus, 0.45)
            }
        }
        return bonus
    }

    private func mejorLugarMaestro(_ p: Partida, _ j: Int) -> Int? {
        let g = p.jugadores[j]
        let lugares = g.mano.indices.filter { p.cat[g.mano[$0]].tipo == .Lugar }
        guard lugares.count > 1 else { return lugares.first }
        var hay = [Int](repeating: 0, count: 6)
        for l in g.lugares { hay[p.cat[l.carta].da ?? 5] += 1 }
        var maxPide = [Int](repeating: 0, count: 5), sumPide = [Int](repeating: 0, count: 5)
        for c in g.mano where p.cat[c].tipo != .Lugar {
            for i in 0..<5 {
                let need = Int(p.cat[c].coste.v[i])
                maxPide[i] = max(maxPide[i], need)
                sumPide[i] += need
            }
        }
        let tierrasAhora = g.lugares.count + 1
        return lugares.max { a, b in
            func score(_ idx: Int) -> Double {
                let d = p.cat[g.mano[idx]].da ?? 5
                var q = p.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
                q.haz(.ir(idx))
                var desbloquea = 0.0
                for c in q.jugadores[j].mano where p.cat[c].tipo != .Lugar {
                    if !p.puedePagar(j, p.cat[c].coste) && q.puedePagar(j, p.cat[c].coste) {
                        desbloquea += p.cat[c].coste.total <= tierrasAhora ? 4.0 : 1.5
                    }
                }
                if d == 5 { return 12.0 + desbloquea }
                let deficit = max(0, maxPide[d] - hay[d])
                return Double(deficit) * 5.0 + Double(sumPide[d]) * 1.4 / Double(1 + hay[d]) + desbloquea
            }
            return score(a) < score(b)
        }
    }

    private func tieneTrucoEnBloqueo(_ p: Partida, _ j: Int) -> Bool {
        p.jugadores[j].mano.contains { c in
            let f = p.cat[c]
            return f.rapida && f.tipo != .Criatura && !f.hace(.contra) && p.puedePagar(j, f.coste)
        }
    }

    private func resuelveBloqueo(_ p: Partida, _ b: [Bloqueo], para d: Int, conTruco: Bool) -> Double {
        var q = p.sinInfo(1 - d); q.cuenta = false; q.control = [false, false]
        q.haz(.bloquear(b))
        var trucoUsado = false
        for _ in 0..<24 {
            switch q.espera {
            case .fin: return valoraMaestro(q, d)
            case .principal: return valoraMaestro(q, d)
            case .pregunta(let x): q.haz(eligePregunta(q, x))
            case .prioridad(.bloqueo) where conTruco && q.decide == d && !trucoUsado && q.pila.isEmpty:
                trucoUsado = true
                q.haz(trucoEnCombateMaestro(q, d))
            case .prioridad: q.haz(.pasar)
            case .bloquear: q.haz(.bloquear([]))
            }
        }
        return valoraMaestro(q, d)
    }

    /// Best instant combat trick or removal in `.bloqueo` priority, evaluated with `valoraMaestro`.
    private func trucoEnCombateMaestro(_ p: Partida, _ j: Int) -> Accion {
        let base = resuelvePilaMaestro(p, para: j)
        let enCombate = Set(p.ataque + p.bloqueos.map(\.quien))
        var mejor: (Frase, Double)?
        for f in frases(p, j, rapidas: true) {
            let c = p.cat[p.jugadores[j].mano[f.carta]]
            if c.tipo == .Criatura || c.hace(.contra) { continue }
            if c.tipo == .Verbo && c.hace(.roba) && c.objetivo == .nada { continue }
            if case .criatura(let id) = f.objeto, !enCombate.contains(id) { continue }
            var q = p.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
            q.haz(.decir(f))
            let delta = resuelvePilaMaestro(q, para: j) - base
            if delta > 0.45, delta > (mejor?.1 ?? -.infinity) { mejor = (f, delta) }
        }
        return mejor.map { .decir($0.0) } ?? .pasar
    }

    /// Exact-ish optimal blocking search, including ambush blocks when holding combat tricks.
    public func bloqueosMaestro(_ p: Partida) -> [Bloqueo] {
        let d = p.decide
        let atacan = p.ataque.compactMap(p.indice).map { p.mesa[$0] }.sorted { p.cuerpo($0).p > p.cuerpo($1).p }
        let libres = p.criaturas(d).filter { !$0.girada && !$0.noBloquea && !$0.calla }.sorted { criaturaMaestro(p, $0, d) < criaturaMaestro(p, $1, d) }
        guard !atacan.isEmpty, !libres.isEmpty else { return [] }

        let opciones: [[Int]] = libres.map { b in atacan.filter { p.puedeBloquear(b, $0) }.map(\.id) }
        let activos = libres.indices.filter { !opciones[$0].isEmpty }
        guard !activos.isEmpty else { return [] }

        // Gather candidate blocking assignments (exact bounded backtracking + greedy baseline + ambush blocks).
        var candidatos: [[Bloqueo]] = [[], bloqueos(p)]
        let tieneTruco = tieneTrucoEnBloqueo(p, d)
        if tieneTruco {
            for i in activos {
                for a in opciones[i] {
                    candidatos.append([Bloqueo(quien: libres[i].id, a: a)])
                }
            }
        }

        // Backtracking over up to 6 blockers (with symmetry breaking for identical blockers).
        let firma: [String] = libres.map { c in
            let cp = p.cuerpo(c)
            return "\(c.carta)|\(cp.p)|\(cp.t)|\(cp.r.rawValue)|\(c.daño)|\(c.vidas)"
        }
        var actual: [Bloqueo] = []
        var explorados = 0
        let limite = 120
        func busca(_ pos: Int, _ prevOpt: Int) {
            if explorados >= limite { return }
            if pos == activos.count {
                explorados += 1
                candidatos.append(actual)
                return
            }
            let bi = activos[pos]
            let igualQueAnterior = pos > 0 && firma[bi] == firma[activos[pos - 1]] && opciones[bi] == opciones[activos[pos - 1]]
            let minIdx = igualQueAnterior ? prevOpt : -1
            if minIdx <= -1 {
                busca(pos + 1, -1)
            }
            for (oi, aid) in opciones[bi].enumerated() where oi >= max(0, minIdx) {
                actual.append(Bloqueo(quien: libres[bi].id, a: aid))
                busca(pos + 1, oi)
                actual.removeLast()
                if explorados >= limite { return }
            }
        }
        if activos.count <= 6 && atacan.count <= 5 {
            busca(0, -1)
        } else {
            // Large board: add single-attacker chump/trade variations on top of greedy baseline.
            let base = bloqueos(p)
            for k in base.indices {
                var sinK = base; sinK.remove(at: k); candidatos.append(sinK)
            }
            for i in activos {
                for a in opciones[i] {
                    var x = base.filter { $0.quien != libres[i].id }
                    x.append(Bloqueo(quien: libres[i].id, a: a))
                    candidatos.append(x)
                }
            }
        }

        // Deduplicate candidates.
        var vistos = Set<[Bloqueo]>()
        let unicos = candidatos.filter { vistos.insert($0).inserted }

        // Pass 1: exact combat resolution without tricks.
        var puntuados = unicos.map { ($0, resuelveBloqueo(p, $0, para: d, conTruco: false)) }
        puntuados.sort { $0.1 > $1.1 }

        guard tieneTruco else { return puntuados.first?.0 ?? [] }

        // Pass 2: re-evaluate top blocking lines + ambush lines allowing a combat trick in `.bloqueo`.
        var revisar: [[Bloqueo]] = Array(puntuados.prefix(12).map(\.0))
        var enRev = Set(revisar)
        for i in activos {
            for a in opciones[i] {
                let ambush = [Bloqueo(quien: libres[i].id, a: a)]
                if enRev.insert(ambush).inserted { revisar.append(ambush) }
            }
        }
        var mejor = revisar[0], mejorNota = -Double.infinity
        for b in revisar {
            let nota = resuelveBloqueo(p, b, para: d, conTruco: true)
            if nota > mejorNota { mejorNota = nota; mejor = b }
        }
        return mejor
    }

    private func acabaAtaqueMaestro(_ p: Partida, _ ids: [Int], _ j: Int, bloqueoExacto: Bool) -> (estado: Partida, miedo: Double) {
        var q = p.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
        var miedo = 0.0
        for t in p.trampas where t.de != j {
            guard case .criatura(let id) = t.objeto, let i = p.indice(id) else { continue }
            let g = p.cat[p.mesa[i].carta].carta.genero
            let pueden = p.criaturas(j).filter { p.cat[$0.carta].carta.genero == g }
            for c in pueden where ids.contains(c.id) { miedo += 0.65 * criaturaMaestro(p, c, j) / Double(pueden.count) }
        }
        q.trampas.removeAll { $0.de != j }
        q.haz(.atacar(ids))
        let tieneTruco = tieneTrucoEnBloqueo(q, j)
        var trucoUsado = false
        for _ in 0..<24 {
            switch q.espera {
            case .bloquear:
                q.haz(.bloquear(bloqueoExacto ? bloqueosMaestro(q) : bloqueos(q)))
            case .pregunta(let d): q.haz(eligePregunta(q, d))
            case .prioridad(.bloqueo) where tieneTruco && q.decide == j && !trucoUsado && q.pila.isEmpty:
                trucoUsado = true
                q.haz(trucoEnCombateMaestro(q, j))
            case .prioridad: q.haz(.pasar)
            default: return (q, miedo)
            }
        }
        return (q, miedo)
    }

    private func candidatosAtaque(_ p: Partida, _ j: Int) -> [[Int]] {
        let obligadas = p.obligadas
        let pueden = p.criaturas(j).filter { p.puedeAtacar($0) && p.cuerpo($0).p > 0 }.sorted { p.cuerpo($0).p > p.cuerpo($1).p }
        let opcionales = pueden.filter { !obligadas.contains($0.id) }
        var conjuntos: [[Int]] = []
        if opcionales.count <= 6 {
            let total = 1 << opcionales.count
            conjuntos.reserveCapacity(total)
            for mask in 0..<total {
                var ids = obligadas
                for bit in 0..<opcionales.count where (mask & (1 << bit)) != 0 { ids.append(opcionales[bit].id) }
                conjuntos.append(ids)
            }
        } else {
            conjuntos.append(obligadas)
            let todos = obligadas + opcionales.map(\.id)
            conjuntos.append(todos)
            let evasivos = obligadas + opcionales.filter { !p.cuerpo($0).r.isDisjoint(with: [.vuela, .escurre, .miedo, .arrolla, .vigila]) }.map(\.id)
            conjuntos.append(evasivos)
            for c in opcionales { conjuntos.append(obligadas + [c.id]) }
            for k in 2...opcionales.count { conjuntos.append(obligadas + opcionales.prefix(k).map(\.id)) }
            for c in opcionales { conjuntos.append(todos.filter { $0 != c.id }) }
        }
        var vistos = Set<Set<Int>>()
        return conjuntos.filter { vistos.insert(Set($0)).inserted }
    }

    /// Top candidate attack subsets, ranked with exact opponent blocking and crackback awareness.
    private func mejoresAtaquesMaestro(_ p: Partida, _ j: Int, limite: Int) -> [([Int], Partida, Double)] {
        let conjuntos = candidatosAtaque(p, j)
        guard !conjuntos.isEmpty else { return [] }
        // Fast pre-score every subset.
        var prelim: [([Int], Double)] = []
        prelim.reserveCapacity(conjuntos.count)
        for ids in conjuntos {
            if ids.isEmpty {
                prelim.append(([], valoraMaestro(p, j) - peligro(p, j)))
            } else {
                let (r, miedo) = acabaAtaqueMaestro(p, ids, j, bloqueoExacto: false)
                prelim.append((ids, valoraMaestro(r, j) - peligro(r, j) - miedo))
            }
        }
        prelim.sort { $0.1 > $1.1 }

        // Exact re-evaluation on the top candidates.
        var resultados: [([Int], Partida, Double)] = []
        for (ids, _) in prelim.prefix(max(limite + 3, 6)) {
            if ids.isEmpty {
                resultados.append(([], p, valoraMaestro(p, j) - peligro(p, j)))
            } else {
                let (r, miedo) = acabaAtaqueMaestro(p, ids, j, bloqueoExacto: true)
                resultados.append((ids, r, valoraMaestro(r, j) - peligro(r, j) - miedo))
            }
        }
        resultados.sort { $0.2 > $1.2 }
        return Array(resultados.prefix(limite))
    }

    /// 2-ply lookahead: hands the turn to the opponent (without peeking at their hand or library)
    /// and simulates their start-of-turn triggers + best attack into our remaining blockers and held-up instants.
    private func evaluaConRespuestaRival(_ p: Partida, _ j: Int) -> Double {
        if case .fin(let g) = p.espera { return g == j ? 1000 : g == nil ? 0 : -1000 }
        let estatico = valoraMaestro(p, j)
        let rapido = potencialRapido(p, j)

        var q = p.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
        // Pass through the rest of j's turn so opponent untaps and gets their turn.
        var pasos = 0
        while q.activo == j && pasos < 16 {
            pasos += 1
            if case .fin(let g) = q.espera { return g == j ? 1000 : g == nil ? 0 : -1000 }
            switch q.espera {
            case .principal:
                if !q.haAtacado && !q.obligadas.isEmpty {
                    let (r, _) = acabaAtaqueMaestro(q, q.obligadas, j, bloqueoExacto: false)
                    q = r
                } else {
                    q.haz(.pasar)
                }
            case .prioridad: q.haz(.pasar)
            case .pregunta(let d): q.haz(eligePregunta(q, d))
            case .bloquear: q.haz(.bloquear([]))
            case .fin: break
            }
        }
        if case .fin(let g) = q.espera { return g == j ? 1000 : g == nil ? 0 : -1000 }
        guard q.activo == 1 - j else { return estatico + rapido }

        // Opponent attacks with their best visible board attack; j defends with flash/tricks/exact blocks.
        let opp = 1 - j
        let atacantesOpp = q.criaturas(opp).filter { q.puedeAtacar($0) && q.cuerpo($0).p > 0 }
        if !atacantesOpp.isEmpty {
            let oppAtaque = ataque(q, opp)
            if !oppAtaque.isEmpty {
                q.haz(.atacar(oppAtaque))
                var flashUsado = false, trucoUsado = false
                for _ in 0..<24 {
                    switch q.espera {
                    case .fin(let g):
                        return g == j ? 1000 : g == nil ? 0 : -950
                    case .principal: break
                    case .pregunta(let d): q.haz(eligePregunta(q, d))
                    case .prioridad(.ataque) where q.decide == j && !flashUsado && q.pila.isEmpty:
                        flashUsado = true
                        q.haz(prioridadMaestro(q, j, en: .ataque))
                    case .bloquear where q.decide == j:
                        q.haz(.bloquear(q.criaturas(j).count <= 4 ? bloqueosMaestro(q) : bloqueos(q)))
                    case .prioridad(.bloqueo) where q.decide == j && !trucoUsado && q.pila.isEmpty:
                        trucoUsado = true
                        q.haz(trucoEnCombateMaestro(q, j))
                    case .prioridad:
                        q.haz(.pasar)
                    case .bloquear:
                        q.haz(.bloquear([]))
                    }
                    if case .principal = q.espera { break }
                }
            }
        }
        if case .fin(let g) = q.espera { return g == j ? 1000 : g == nil ? 0 : -950 }
        if q.jugadores[j].vida <= 0 { return -950 }
        let trasRival = valoraMaestro(q, j)
        return 0.62 * trasRival + 0.38 * estatico + rapido
    }

    /// Legal main-phase actions for beam search (spells + equips), pruned to reasonable non-trick plays.
    private func accionesPrincipalesMaestro(_ p: Partida, _ j: Int, soloCombate: Bool) -> [Accion] {
        var r: [Accion] = []
        let mano = p.jugadores[j].mano
        for f in frases(p, j, rapidas: false) {
            let c = p.cat[mano[f.carta]]
            if c.rapida, !f.gramatica.contains(.si), esTruco(c) { continue }
            if esperaRival(c), f.adjetivos.isEmpty, f.gramatica.isEmpty { continue }
            if soloCombate, !paraAtaque(c, p, j), f.adjetivos.isEmpty { continue }
            r.append(.decir(f))
        }
        if p.puedePagar(j, Coste("1")) {
            let mias = p.criaturas(j).sorted { criaturaMaestro(p, $0, j) > criaturaMaestro(p, $1, j) }
            if !mias.isEmpty {
                var vistos = Set<Int>()
                for o in p.mesa where o.de == j && p.cat[o.carta].equipo && o.lleva == nil && vistos.insert(o.carta).inserted {
                    for target in mias.prefix(2) { r.append(.coger(objeto: o.id, criatura: target.id)) }
                }
            }
        }
        return r
    }

    private func aplicaPrincipal(_ p: Partida, _ a: Accion, _ j: Int) -> Partida {
        var q = p.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
        switch a {
        case .decir(let f): return p.tras(f, j)
        case .coger:
            q.haz(a); return q
        default:
            q.haz(a); return q
        }
    }

    /// Multi-spell Main 2 beam search: finds best combination of remaining spells/equips (or holding up mana).
    private func buscaMain2(_ p: Partida, _ j: Int, profundidad: Int = 3, ancho: Int = 6) -> (accion: Accion, nota: Double) {
        if case .fin(let g) = p.espera { return (.pasar, g == j ? 1000 : g == nil ? 0 : -1000) }
        var mejor: (Accion, Double) = (.pasar, evaluaConRespuestaRival(p, j))
        var frontera: [(estado: Partida, primera: Accion, est: Double)] = []

        let inicial = accionesPrincipalesMaestro(p, j, soloCombate: false)
        for a in inicial {
            let q = aplicaPrincipal(p, a, j)
            if case .fin(let g) = q.espera, g == j { return (a, 1000) }
            frontera.append((q, a, valoraMaestro(q, j)))
        }
        frontera.sort { $0.est > $1.est }
        frontera = Array(frontera.prefix(ancho))

        for nodo in frontera {
            let s = evaluaConRespuestaRival(nodo.estado, j)
            if s > mejor.1 { mejor = (nodo.primera, s) }
        }

        var capa = frontera
        for _ in 1..<profundidad where !capa.isEmpty {
            var siguiente: [(estado: Partida, primera: Accion, est: Double)] = []
            for nodo in capa {
                let sigs = accionesPrincipalesMaestro(nodo.estado, j, soloCombate: false)
                for a in sigs {
                    let q = aplicaPrincipal(nodo.estado, a, j)
                    if case .fin(let g) = q.espera, g == j { return (nodo.primera, 1000) }
                    siguiente.append((q, nodo.primera, valoraMaestro(q, j)))
                }
            }
            if siguiente.isEmpty { break }
            siguiente.sort { $0.est > $1.est }
            capa = Array(siguiente.prefix(ancho))
            for nodo in capa {
                let s = evaluaConRespuestaRival(nodo.estado, j)
                if s > mejor.1 { mejor = (nodo.primera, s) }
            }
        }
        return mejor
    }

    private func principalMaestro(_ p: Partida, _ j: Int) -> Accion {
        if !p.jugadores[j].haIdo, let i = mejorLugarMaestro(p, j) { return .ir(i) }

        if p.haAtacado {
            return buscaMain2(p, j, profundidad: 3, ancho: 7).accion
        }

        let puedeAtacarAlguno = p.criaturas(j).contains { p.puedeAtacar($0) && p.cuerpo($0).p > 0 }
        let obligadas = p.obligadas

        // If nobody can attack, skip straight to Main 2 multi-spell beam search (still check haste creatures in Main 1!).
        let tieneHasteEnMano = p.jugadores[j].mano.contains { c in
            let f = p.cat[c]
            return f.tipo == .Criatura && (f.rasgos.contains(.rapido) || f.efectos.contains { $0.0 == .mientras && $0.1.a == "mias" }) && p.puedePagar(j, f.coste)
        }
        if !puedeAtacarAlguno && !tieneHasteEnMano {
            return buscaMain2(p, j, profundidad: 3, ancho: 7).accion
        }

        var mejorAccion = Accion.pasar
        var mejorNota = -Double.infinity

        // Branch A: Go to combat first (or pass without attacking), then optimize Main 2.
        if puedeAtacarAlguno {
            let ataques = mejoresAtaquesMaestro(p, j, limite: 3)
            for (ids, trasCombate, _) in ataques {
                if ids.isEmpty {
                    let m2 = buscaMain2(p, j, profundidad: 3, ancho: 6)
                    if m2.nota + 0.05 > mejorNota {
                        mejorNota = m2.nota + 0.05
                        mejorAccion = m2.accion
                    }
                } else {
                    if case .fin(let g) = trasCombate.espera, g == j { return .atacar(ids) }
                    let m2 = buscaMain2(trasCombate, j, profundidad: 2, ancho: 5)
                    // Small tie-breaker for attacking before playing non-combat spells (keeps info & mana hidden).
                    let nota = m2.nota + 0.08
                    if nota > mejorNota {
                        mejorNota = nota
                        mejorAccion = .atacar(ids)
                    }
                }
            }
        } else {
            let m2 = buscaMain2(p, j, profundidad: 3, ancho: 6)
            mejorNota = m2.nota
            mejorAccion = m2.accion
        }

        // Branch B: Play a combat-relevant Main 1 spell/equip first, then attack, then Main 2.
        let main1Combate = accionesPrincipalesMaestro(p, j, soloCombate: true)
        var main1Eval: [(Accion, Partida, Double)] = []
        for a in main1Combate {
            let q = aplicaPrincipal(p, a, j)
            if case .fin(let g) = q.espera, g == j { return a }
            main1Eval.append((a, q, valoraMaestro(q, j)))
        }
        main1Eval.sort { $0.2 > $1.2 }

        for (a, q, _) in main1Eval.prefix(7) {
            let hayAtaque = q.criaturas(j).contains { q.puedeAtacar($0) && q.cuerpo($0).p > 0 }
            if hayAtaque {
                let ataques = mejoresAtaquesMaestro(q, j, limite: 2)
                for (ids, trasCombate, _) in ataques {
                    if ids.isEmpty {
                        let m2 = buscaMain2(q, j, profundidad: 2, ancho: 4)
                        if m2.nota > mejorNota { mejorNota = m2.nota; mejorAccion = a }
                    } else {
                        if case .fin(let g) = trasCombate.espera, g == j { return a }
                        let m2 = buscaMain2(trasCombate, j, profundidad: 2, ancho: 4)
                        if m2.nota > mejorNota { mejorNota = m2.nota; mejorAccion = a }
                    }
                }
            } else {
                let m2 = buscaMain2(q, j, profundidad: 2, ancho: 4)
                if m2.nota > mejorNota { mejorNota = m2.nota; mejorAccion = a }
            }
        }

        if mejorAccion == .pasar, !obligadas.isEmpty { return .atacar(obligadas) }
        return mejorAccion
    }

    private func resuelvePilaMaestro(_ q: Partida, para j: Int) -> Double {
        var x = q.sinInfo(1 - j); x.cuenta = false; x.control = [false, false]
        for _ in 0..<30 {
            switch x.espera {
            case .fin, .principal: return valoraMaestro(x, j)
            case .pregunta(let d): x.haz(eligePregunta(x, d))
            case .bloquear: x.haz(.bloquear(x.decide == j ? bloqueosMaestro(x) : bloqueos(x)))
            case .prioridad(.final) where x.pila.isEmpty: return valoraMaestro(x, j)
            case .prioridad: x.haz(.pasar)
            }
        }
        return valoraMaestro(x, j)
    }

    private func prioridadMaestro(_ p: Partida, _ j: Int, en paso: Partida.Paso) -> Accion {
        if p.pila.isEmpty, paso == .final, j == p.activo { return .pasar }
        let base = resuelvePilaMaestro(p, para: j), enFinalVacio = p.pila.isEmpty && paso == .final
        var mejor: (Frase, Double)?
        for f in frases(p, j, rapidas: true) {
            let c = p.cat[p.jugadores[j].mano[f.carta]]
            if p.pila.isEmpty {
                if paso == .ataque && !c.utilEnAtaque { continue }
                if paso == .final && !c.utilAlFinal { continue }
            }
            if c.tipo == .Verbo && c.hace(.roba) && c.objetivo == .nada && !enFinalVacio { continue }
            var q = p.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
            q.haz(.decir(f))
            var delta = resuelvePilaMaestro(q, para: j) - base
            // Flash creatures wait for opponent's end step unless playing them now improves combat or the stack.
            if c.tipo == .Criatura && !enFinalVacio {
                var solo = p; solo.cuenta = false
                let id = solo.entra(p.jugadores[j].mano[f.carta], de: j, dueño: j, ficha: false)
                let estatico = solo.indice(id).map { criaturaMaestro(solo, solo.mesa[$0], j) } ?? 0
                delta -= (estatico - enManoMaestro(p, p.jugadores[j].mano[f.carta], p.jugadores[j].lugares.count)) * 0.85
            }
            let umbral: Double
            if c.hace(.contra) {
                // Save counterspells for meaningful threats or answers, unless lethal is at stake.
                let amenaza = base < -15 || delta > 15
                umbral = amenaza ? 0.5 : (p.turno <= 6 ? 2.4 : 1.7)
            } else if enFinalVacio {
                umbral = 0.25
            } else {
                umbral = 0.45
            }
            if delta > umbral, delta > (mejor?.1 ?? -.infinity) { mejor = (f, delta) }
        }
        return mejor.map { .decir($0.0) } ?? .pasar
    }
}

extension Partida {
    /// The match after a sentence that nobody answers.
    func tras(_ f: Frase, _ j: Int) -> Partida {
        var q = self.sinInfo(1 - j); q.cuenta = false; q.control = [false, false]
        let otra = jugadores[1 - j].mano, otroMazo = jugadores[1 - j].mazo, miMazo = jugadores[j].mazo
        // Hide our own library topdecks on draw spells (keep library intact only for tutors like `dónde`/`lluvia`).
        let busca = cat[jugadores[j].mano[f.carta]].hace(.busca)
        if !busca, !q.jugadores[j].mazo.isEmpty {
            let perro = cat.indice["perro"]!
            let k = min(4, q.jugadores[j].mazo.count)
            for idx in (q.jugadores[j].mazo.count - k)..<q.jugadores[j].mazo.count { q.jugadores[j].mazo[idx] = perro }
        }
        let antes = q.espera, quien = q.decide
        q.haz(.decir(f))
        if case .pregunta(let d) = q.espera { q.haz(Rival().eligePregunta(q, d)) }
        if case .fin = q.espera { return q }
        q.jugadores[1 - j].mano = Array(otra.prefix(q.jugadores[1 - j].mano.count))
        q.jugadores[1 - j].mazo = Array(otroMazo.prefix(q.jugadores[1 - j].mazo.count))
        if !busca { q.jugadores[j].mazo = Array(miMazo.prefix(q.jugadores[j].mazo.count)) }
        q.espera = antes; q.decide = quien
        return q
    }
    /// The same match with a hand that can't act, so that the computer player doesn't plan around cards it can't see.
    func sinManos(_ j: Int) -> Partida { var q = self; q.jugadores[j].mano = q.jugadores[j].mano.map { _ in cat.indice["perro"]! }; return q }
    /// The same match with both hand and library hidden, so deep lookahead never peeks at unseen cards.
    func sinInfo(_ j: Int) -> Partida {
        var q = self
        let perro = cat.indice["perro"]!
        q.jugadores[j].mano = q.jugadores[j].mano.map { _ in perro }
        q.jugadores[j].mazo = q.jugadores[j].mazo.map { _ in perro }
        return q
    }
}
