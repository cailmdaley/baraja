import Foundation

struct Azar: RandomNumberGenerator, Sendable, Codable {
    var s: UInt64
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// What a sentence acts on.
public enum Objetivo: Hashable, Sendable, Codable { case nada, criatura(Int), jugador(Int), dicha(Int) }

/// A play: one sentence, made of cards from the hand and creatures on the table.
public struct Frase: Hashable, Sendable, Codable {
    /// Position in the hand of the card the sentence is built on.
    public var carta: Int
    /// The small word in it, if any: dos, siempre or si.
    public var gramatica: Gramatica = []
    /// Positions in the hand of adjectives said along with it: on the creature that is coming, or on the subject.
    public var adjetivos: [Int] = []
    public var sujetos: [Int] = []
    public var objeto: Objetivo = .nada
    /// For a question: the card asked for.
    public var pide: Int?
    public init(carta: Int) { self.carta = carta }
    var mano: [Int] { [carta] + adjetivos }
}

public enum Accion: Hashable, Sendable, Codable {
    case ir(Int)                                // go to a place: position in the hand
    case decir(Frase)
    case coger(objeto: Int, criatura: Int)      // a creature picks up an object from the table
    case atacar([Int])
    case bloquear([Bloqueo])
    case pasar
    case tinta                                  // a sentence said by heart earns a drop of ink, once a turn
    case respondePregunta(carta: Int?, criatura: Int?)
    case control(Int, Bool)                     // full control: stop at every priority window, including own plays
}
public struct Bloqueo: Hashable, Sendable, Codable {
    public var quien: Int, a: Int
    public init(quien: Int, a: Int) { self.quien = quien; self.a = a }
}

/// A sentence that has been said, with its cards out of the hand.
public struct Dicha: Hashable, Sendable {
    public var id = 0
    public var de: Int, carta: Int
    public var gramatica: Gramatica = []
    public var adjetivos: [Int] = [], sujetos: [Int] = [], objeto: Objetivo = .nada, pide: Int?
    /// Said in response to something already on the stack ("Pero antes…").
    public var enRespuesta = false
    /// A "si" trap that has sprung and now sits on the stack.
    public var trampa = false
    /// Card indices remembered when said, so fizzle notices can still name creatures that left the table.
    public var cartaObjeto: Int?, cartaSujeto: Int?
    public var dos: Bool { gramatica.contains(.dos) }
    public var siempre: Bool { gramatica.contains(.siempre) }
    public var si: Bool { gramatica.contains(.si) && !trampa }
    /// How many words you chose to put in it.
    public var palabras: Int { 1 + gramatica.rawValue.nonzeroBitCount + adjetivos.count }
}

/// Anything on the table but the places.
public struct Cosa: Identifiable, Sendable {
    public let id: Int
    public var carta: Int
    /// Who controls it, and whose card it is.
    public var de: Int, dueño: Int
    public var ficha: Bool
    public var girada = false, nueva = true, sueño = 0
    public var daño = 0, envenenada = false
    public var p = 0, t = 0, hoyP = 0, hoyT = 0
    public var rasgos: Rasgos = [], hoy: Rasgos = []
    public var colores: UInt8
    public var noAtaca = false, noBloquea = false, obligada = false
    /// Adjectives that are true of it until the turn ends.
    public var hoyEsta: [Int] = []
    public var calla = false, sinDaño = false, intocable = false, inmortal = false
    public var vidas = 1
    /// Cards on it: adjectives, ideas. Each goes to the graveyard of whoever said it.
    public var encima: [(carta: Int, de: Int)] = []
    /// For an object: the creature carrying it.
    public var lleva: Int?
    /// For the whale: what it has swallowed.
    public var dentro: (carta: Int, dueño: Int)?
}

public struct Lugar: Sendable { public var carta: Int; public var girado = false }

public struct Jugador: Sendable {
    public var vida = 20
    public var mazo: [Int], mano: [Int] = [], tumba: [Int] = []
    public var lugares: [Lugar] = []
    /// Ink: each drop pays for one mana of any color, once.
    public var tinta = 0
    public var haIdo = false
    /// Has earned this turn's drop of ink.
    public var haEscrito = false
    /// The small words this player can use.
    public var gramatica = Gramatica.todas
}

/// A match. It never asks anyone anything: `espera` says who must decide what, and `haz` takes the decision.
public struct Partida: Sendable {
    /// Where in the turn a priority window falls.
    public enum Paso: Hashable, Sendable {
        case principal          // main phase, while a sentence is on the stack
        case ataque             // after attackers are declared, before blocks
        case bloqueo            // after blockers are declared, before combat damage
        case final              // end of the active player's turn
    }
    public enum Espera: Hashable, Sendable {
        case principal          // say, go, attack, or pass to end the turn
        case prioridad(Paso)    // quick words on the stack or at a step stop, or pass
        case bloquear
        case pregunta(Dicha)    // a question on top of the stack is resolving: waiting for the answer
        case fin(ganador: Int?)
    }
    public let cat: Catalogo
    public internal(set) var jugadores: [Jugador]
    public internal(set) var mesa: [Cosa] = []
    /// Sentences said and not yet carried out: the last one happens first.
    public internal(set) var pila: [Dicha] = []
    /// Full control per player: stops at every priority window, including after one's own plays.
    public internal(set) var control = [false, false]
    public internal(set) var turno = 0, activo: Int, decide: Int
    public internal(set) var espera = Espera.principal
    public internal(set) var ataque: [Int] = [], bloqueos: [Bloqueo] = [], haAtacado = false
    /// Sentences with "si", waiting for their creature to attack, and sentences with "siempre".
    public internal(set) var trampas: [Dicha] = [], repetidas: [Dicha] = []
    /// During a siesta: whose it is. Nobody attacks until that player's next turn.
    public internal(set) var siesta: Int?
    public internal(set) var corona: Int?
    var azar: Azar
    private var siguiente = 1, siguienteDicha = 1, pasaron = 0
    private var pasoPregunta = Paso.principal
    /// What has happened, for whoever is telling the story.
    public internal(set) var sucesos: [Suceso] = []
    public var cuenta = false

    public enum Suceso: Hashable, Sendable {
        case turno(Int), ir(Int, carta: Int), dice(Dicha, String), resuelve(Dicha), noPasa(Dicha, String), viene(Int), muere(carta: Int, de: Int), roba(Int, Int)
        case ataca([Int], String), bloquea([Bloqueo], String), daño(Objetivo, Int), vida(Int, Int), salta(Dicha, String), repite(Dicha, String), nota(String), fin(Int?)
    }
    mutating func anota(_ s: Suceso) { if cuenta { sucesos.append(s) } }

    public init(_ cat: Catalogo, _ mazos: [[Int]], empieza: Int = 0, semilla: UInt64, cuenta: Bool = false, vidas: [Int] = [20, 20]) {
        self.cat = cat; self.cuenta = cuenta; azar = Azar(s: semilla); activo = empieza; decide = empieza
        jugadores = zip(mazos, vidas).map { Jugador(vida: $1, mazo: $0) }
        for j in 0...1 {
            jugadores[j].mazo.shuffle(using: &azar)
            reparte(j)
            // One new hand if this one can't be played; the last card goes under the deck.
            if !(2...5).contains(jugadores[j].mano.filter { cat[$0].tipo == .Lugar }.count) {
                jugadores[j].mazo += jugadores[j].mano; jugadores[j].mano = []; jugadores[j].mazo.shuffle(using: &azar)
                reparte(j)
                let lug = jugadores[j].mano.indices.filter { cat[jugadores[j].mano[$0]].tipo == .Lugar }
                let sobra = lug.count > 3 ? lug[0] : jugadores[j].mano.indices.filter { !lug.contains($0) }.max { cat[jugadores[j].mano[$0]].coste.total < cat[jugadores[j].mano[$1]].coste.total } ?? 0
                jugadores[j].mazo.insert(jugadores[j].mano.remove(at: sobra), at: 0)
            }
        }
        empieza_(primero: true)
    }
    private mutating func reparte(_ j: Int) { jugadores[j].mano = Array(jugadores[j].mazo.suffix(7)); jugadores[j].mazo.removeLast(7) }

    // MARK: looking at the table

    public func indice(_ id: Int) -> Int? { mesa.firstIndex { $0.id == id } }
    /// Creatures that must attack this turn.
    public var obligadas: [Int] { mesa.filter { $0.obligada && puedeAtacar($0) }.map(\.id) }
    public func esCriatura(_ c: Cosa) -> Bool { cat[c.carta].tipo == .Criatura }
    public func criaturas(_ j: Int) -> [Cosa] { mesa.filter { $0.de == j && esCriatura($0) } }

    /// Strength, toughness and traits, with everything that changes them.
    public func cuerpo(_ c: Cosa) -> (p: Int, t: Int, r: Rasgos) {
        let f = cat[c.carta]
        var p = f.p + c.p + c.hoyP, t = f.t + c.t + c.hoyT, r = f.rasgos.union(c.rasgos).union(c.hoy)
        for o in mesa where cat[o.carta].estatica {
            for (k, e, ras) in cat[o.carta].efectos where k == .mientras {
                switch e.a {
                case "portador": guard o.lleva == c.id else { continue }
                case "mias": guard o.de == c.de, o.id != c.id else { continue }
                default:
                    guard o.id == c.id else { continue }
                    if let q = e.que, !mesa.contains(where: { $0.de == c.de && $0.id != c.id && (cat[$0.carta].carta.subtipo == q || cat[$0.carta].carta.lema == q) }) { continue }
                }
                p += e.p ?? 0; t += e.t ?? 0; r.formUnion(ras)
            }
        }
        return (max(0, p), t, r)
    }

    public func puedeAtacar(_ c: Cosa) -> Bool {
        guard c.de == activo, esCriatura(c), !c.girada, !c.noAtaca, siesta == nil, !haAtacado else { return false }
        let r = cuerpo(c).r
        return !r.contains(.quieto) && (!c.nueva || r.contains(.rapido))
    }
    public func puedeBloquear(_ b: Cosa, _ a: Cosa) -> Bool {
        guard b.de != a.de, esCriatura(b), !b.girada, !b.noBloquea, !b.calla else { return false }
        let ra = cuerpo(a).r
        if ra.contains(.escurre) { return false }
        if ra.contains(.vuela), cuerpo(b).r.isDisjoint(with: [.vuela, .alcanza]) { return false }
        if ra.contains(.miedo), b.colores & (1 << 2) == 0 { return false }
        return true
    }

    // MARK: mana

    /// Untapped sources by color; lane 5 counts those that give any color, ink included.
    func mana(_ j: Int) -> SIMD8<Int16> {
        var m = SIMD8<Int16>.zero
        for l in jugadores[j].lugares where !l.girado { m[cat[l.carta].da ?? 5] += 1 }
        for c in mesa where c.de == j && !c.girada { if let d = cat[c.carta].da, !(esCriatura(c) && c.nueva) { m[d] += 1 } }
        m[5] += Int16(jugadores[j].tinta)
        return m
    }
    /// The places that would be spent on a cost, by position; none if it can't be paid.
    public func pagarían(_ j: Int, _ c: Coste) -> Set<Int> {
        guard puedePagar(j, c) else { return [] }
        var q = self; q.paga(j, c)
        return Set(jugadores[j].lugares.indices.filter { !jugadores[j].lugares[$0].girado && q.jugadores[j].lugares[$0].girado })
    }
    static func llega(_ m: SIMD8<Int16>, _ c: Coste) -> Bool {
        guard m.wrappedSum() >= c.v.wrappedSum() else { return false }
        var falta: Int16 = 0
        for i in 0..<5 where c.v[i] > m[i] { falta += c.v[i] - m[i] }
        return falta <= m[5]
    }
    public func puedePagar(_ j: Int, _ c: Coste) -> Bool { Self.llega(mana(j), c) }

    private mutating func gira(_ j: Int, _ d: Int) -> Bool {
        if let i = jugadores[j].lugares.firstIndex(where: { !$0.girado && cat[$0.carta].da == d }) { jugadores[j].lugares[i].girado = true; return true }
        if let i = mesa.firstIndex(where: { $0.de == j && !$0.girada && cat[$0.carta].da == d && !(cat[$0.carta].tipo == .Criatura && $0.nueva) }) { mesa[i].girada = true; return true }
        if d == 5, jugadores[j].tinta > 0 { jugadores[j].tinta -= 1; return true }
        return false
    }
    private mutating func paga(_ j: Int, _ c: Coste) {
        for i in 0..<5 { for _ in 0..<Int(c.v[i]) where !gira(j, i) { _ = gira(j, 5) } }
        // The rest comes from the color there is most of, to keep the others open.
        for _ in 0..<c.generico {
            var m = mana(j); m[5] = -1
            let d = (0..<5).max { m[$0] < m[$1] }!
            if m[d] <= 0 || !gira(j, d) { _ = gira(j, 5) }
        }
    }

    public func coste(_ f: Frase, _ j: Int) -> Coste {
        let mano = jugadores[j].mano, base = cat[mano[f.carta]]
        var c = base.coste
        if f.gramatica.contains(.dos) { c = c + base.coste + cat.coste(.dos) }
        if f.gramatica.contains(.siempre) { c = c + cat.coste(.siempre) }
        for i in f.adjetivos { c = c + cat[mano[i]].coste }
        if f.sujetos.count > 1, let p = base.plural { c.v[5] += Int16(p * (f.sujetos.count - 1)) }
        return c
    }

    // MARK: decisions

    public mutating func haz(_ a: Accion) {
        switch (espera, a) {
        case (_, .tinta): if !jugadores[decide].haEscrito { jugadores[decide].tinta += 1; jugadores[decide].haEscrito = true }
        case (_, .control(let j, let on)):
            control[j] = on
            if !on, case .prioridad = espera { avanzaPrioridad() }
        case (.principal, .ir(let i)):
            guard !jugadores[activo].haIdo, i < jugadores[activo].mano.count else { return }
            let c = jugadores[activo].mano.remove(at: i)
            jugadores[activo].haIdo = true
            jugadores[activo].lugares.append(Lugar(carta: c)); anota(.ir(activo, carta: c))
            for (k, e, r) in cat[c].efectos where k == .viene { efecto(e, r, de: activo, fuente: nil, Dicha(de: activo, carta: c)) }
        case (.principal, .decir(let f)): di(f, decide, en: .principal)
        case (.prioridad(let paso), .decir(let f)): di(f, decide, en: paso)
        case (.principal, .coger(let o, let c)):
            guard let i = indice(o) else { return }
            paga(activo, Coste("1")); mesa[i].lleva = c; limpia()
        case (.principal, .atacar(let ids)): empiezaAtaque(ids)
        case (.principal, .pasar):
            if !haAtacado, mesa.contains(where: { $0.obligada && puedeAtacar($0) }) { empiezaAtaque([]); return }
            entraPrioridad(.final, decide: activo, pasaron: 0, autoSaltaPropio: true)
        case (.bloquear, .bloquear(let b)):
            bloqueos = b
            if cuenta, !b.isEmpty { anota(.bloquea(b, Lengua.bloqueo(b, self))) }
            entraPrioridad(.bloqueo, decide: activo, pasaron: 0)
        case (.bloquear, _): haz(.bloquear([]))
        case (.prioridad(let paso), .pasar):
            pasaPrioridad(paso)
            avanzaPrioridad()
        case (.pregunta(var d), .respondePregunta(let c, let id)):
            let f = cat[d.carta]
            if f.hace(.busca) || f.hace(.tira) { d.pide = c }
            if f.hace(.duerme) { d.objeto = id.map { .criatura($0) } ?? .nada }
            anota(.resuelve(d))
            ejecuta(d); tira(d)
            if d.palabras >= 3 { roba(d.de, 1) }
            limpia()
            trasResolver(en: pasoPregunta)
            avanzaPrioridad()
        default: break
        }
    }

    /// Whether player `j` has any quick card they can legally play right now, at this step.
    public func puedeResponder(_ j: Int, en paso: Paso) -> Bool {
        let enPila = !pila.isEmpty
        for c in jugadores[j].mano {
            let f = cat[c]
            guard f.rapida, puedePagar(j, f.coste) else { continue }
            if f.hace(.contra) {
                if pila.contains(where: { control[j] || $0.de != j }) { return true }
                continue
            }
            if !enPila {
                if paso == .ataque && !f.utilEnAtaque { continue }
                if paso == .final && !f.utilAlFinal { continue }
            }
            if tieneObjetivoLegal(f, j) { return true }
        }
        return false
    }
    private func tieneObjetivoLegal(_ f: Ficha, _ j: Int) -> Bool {
        if f.hace(.esquiva) { return !criaturas(j).isEmpty }
        if f.hace(.hoy) && f.carta.persona == "criatura" && f.objetivo == .nada {
            return criaturas(j).filter { $0.sueño == 0 }.count >= 2
        }
        if f.hace(.presta) {
            let mias = criaturas(j)
            return mias.count >= 2 && mias.contains { $0.sueño == 0 && !$0.girada && !ataque.contains($0.id) }
        }
        if f.conSujeto {
            let activas = criaturas(j).filter { $0.sueño == 0 }
            guard !activas.isEmpty else { return false }
            switch f.objetivo {
            case .nada: return true
            case .rival: return !criaturas(1 - j).isEmpty
            case .mia: return criaturas(j).count >= 2
            case .criatura: return mesa.filter(esCriatura).count >= 2
            case .cualquiera: return true
            }
        }
        switch f.objetivo {
        case .nada, .cualquiera: return true
        case .rival: return f.tipo == .Criatura || !criaturas(1 - j).isEmpty
        case .mia: return !criaturas(j).isEmpty
        case .criatura: return mesa.contains(where: esCriatura)
        }
    }

    private mutating func entraPrioridad(_ paso: Paso, decide j: Int, pasaron k: Int = 0, autoSaltaPropio: Bool = false) {
        if case .fin = espera { return }
        espera = .prioridad(paso); decide = j; pasaron = k
        avanzaPrioridad(autoSaltaPropio: autoSaltaPropio)
    }

    /// Auto-passes priority like Magic Arena whenever a player has no legal quick play (unless full control is on).
    private mutating func avanzaPrioridad(autoSaltaPropio: Bool = false) {
        var saltarPropio = autoSaltaPropio
        while case .prioridad(let paso) = espera {
            let j = decide
            let debeSaltar = !control[j] && (saltarPropio || !puedeResponder(j, en: paso))
            saltarPropio = false
            guard debeSaltar else { return }
            pasaPrioridad(paso)
        }
    }

    private mutating func pasaPrioridad(_ paso: Paso) {
        pasaron += 1
        if pasaron < 2 { decide = 1 - decide; return }
        if let top = pila.popLast() { resuelveDesdePila(top, en: paso); return }
        switch paso {
        case .principal: espera = .principal; decide = activo
        case .ataque:
            ataque = ataque.filter { indice($0) != nil }
            if ataque.isEmpty { acabaAtaque(); return }
            let def = 1 - activo
            if mesa.contains(where: { b in b.de == def && ataque.contains { a in puedeBloquear(b, mesa[indice(a)!]) } }) {
                espera = .bloquear; decide = def
            } else {
                bloqueos = []
                espera = .prioridad(.bloqueo); decide = activo; pasaron = 0
            }
        case .bloqueo: golpes(); acabaAtaque()
        case .final: acabaTurno()
        }
    }

    private mutating func trasResolver(en paso: Paso) {
        if case .fin = espera { return }
        if pila.isEmpty && (paso == .ataque || paso == .bloqueo) {
            ataque = ataque.filter { indice($0) != nil }
            if ataque.isEmpty { acabaAtaque(); return }
        }
        if !pila.isEmpty {
            espera = .prioridad(paso); decide = activo; pasaron = 0
        } else if paso == .principal {
            espera = .principal; decide = activo
        } else {
            espera = .prioridad(paso); decide = activo; pasaron = 0
        }
    }

    /// A play as the sentence it would be, before it is said: what `Lengua` turns into words.
    public func dicha(_ f: Frase, _ j: Int) -> Dicha {
        let mano = jugadores[j].mano
        var d = Dicha(de: j, carta: mano[f.carta])
        d.gramatica = f.gramatica; d.adjetivos = f.adjetivos.map { mano[$0] }
        d.sujetos = f.sujetos; d.objeto = f.objeto; d.pide = f.pide
        if case .criatura(let id) = f.objeto, let i = indice(id) { d.cartaObjeto = mesa[i].carta }
        if let s = f.sujetos.first, let i = indice(s) { d.cartaSujeto = mesa[i].carta }
        return d
    }

    private mutating func di(_ f: Frase, _ j: Int, en paso: Paso) {
        var d = dicha(f, j)
        d.id = siguienteDicha; siguienteDicha += 1
        d.enRespuesta = !pila.isEmpty
        if cat[d.carta].hace(.contra), d.objeto == .nada, let top = pila.last { d.objeto = .dicha(top.id) }
        paga(j, coste(f, j))
        for i in f.mano.sorted(by: >) { jugadores[j].mano.remove(at: i) }
        pila.append(d)
        if cuenta { anota(.dice(d, Lengua.frase(d, self, enRespuesta: d.enRespuesta))) }
        entraPrioridad(paso, decide: j, pasaron: 0, autoSaltaPropio: true)
    }

    /// Whether a sentence on top of the stack has lost all legal targets and does nothing. Returns the Spanish explanation.
    func sePierde(_ d: Dicha) -> String? {
        let f = cat[d.carta]
        if f.hace(.contra) {
            guard case .dicha(let tid) = d.objeto, pila.contains(where: { $0.id == tid }) else { return "No pasa nada." }
            return nil
        }
        // Creatures and artifacts still enter even if their ETB target disappeared.
        if f.tipo == .Criatura || f.tipo == .Objeto { return nil }
        if f.conSujeto {
            let vivos = d.sujetos.compactMap(indice)
            if vivos.isEmpty { return Lengua.falla(d.cartaSujeto.map { cat[$0].carta }) }
            if case .criatura(let id) = d.objeto {
                guard let oi = indice(id) else { return Lengua.falla(d.cartaObjeto.map { cat[$0].carta }) }
                if f.hace(.come), cuerpo(mesa[oi]).p >= cuerpo(mesa[vivos[0]]).p {
                    return "No pasa nada: ahora es demasiado fuerte."
                }
            }
            return nil
        }
        if case .criatura(let id) = d.objeto, indice(id) == nil {
            return Lengua.falla(d.cartaObjeto.map { cat[$0].carta })
        }
        return nil
    }

    private mutating func resuelveDesdePila(_ d: Dicha, en paso: Paso) {
        if let motivo = sePierde(d) {
            anota(.noPasa(d, motivo))
            tira(d)
            trasResolver(en: paso)
            return
        }
        let f = cat[d.carta]
        if f.hace(.contra) {
            if case .dicha(let tid) = d.objeto, let k = pila.firstIndex(where: { $0.id == tid }) {
                let negada = pila.remove(at: k)
                anota(.resuelve(d))
                anota(.noPasa(negada, "No pasa nada."))
                tira(negada)
            }
            tira(d)
            if d.palabras >= 3 { roba(d.de, 1) }
            limpia()
            trasResolver(en: paso)
            return
        }
        if f.tipo == .Pregunta {
            let hayAcertijo: Bool =
                f.hace(.busca) ? jugadores[d.de].mazo.contains { [.Lugar, .Criatura, .Objeto].contains(cat[$0].tipo) }
                : f.hace(.tira) ? !jugadores[1 - d.de].mano.isEmpty
                : criaturas(1 - d.de).contains { !$0.noAtaca && cuerpo($0).p > 0 && !cuerpo($0).r.contains(.quieto) }
            if hayAcertijo {
                pasoPregunta = paso; espera = .pregunta(d); decide = d.de
                return
            }
            // Nothing left to ask about: resolve any unconditional part (such as drawing a card).
            anota(.resuelve(d))
            for (k, e, r) in f.efectos where k == .decir && e.haz == .roba { efecto(e, r, de: d.de, fuente: nil, d) }
            tira(d)
            if d.palabras >= 3 { roba(d.de, 1) }
            limpia()
            trasResolver(en: paso)
            return
        }
        anota(.resuelve(d))
        resuelve(d)
        trasResolver(en: paso)
    }

    /// Puts the cards of a sentence in the graveyard.
    private mutating func tira(_ d: Dicha) {
        jugadores[d.de].tumba.append(d.carta); jugadores[d.de].tumba += d.adjetivos
    }

    // MARK: carrying out a sentence

    mutating func resuelve(_ d: Dicha) {
        let f = cat[d.carta]
        // A sentence with three words of yours in it is eloquent: it draws a card (not twice when a "si" trap springs).
        let palabras = d.palabras
        defer { if !d.trampa && palabras >= 3 { roba(d.de, 1) }; limpia() }
        var d = d
        if f.tipo == .Verbo, !d.adjetivos.isEmpty {
            if let s = d.sujetos.first(where: { indice($0) != nil }) { for a in d.adjetivos { pon(a, en: s, de: d.de) } }
            else { jugadores[d.de].tumba += d.adjetivos }
            d.adjetivos = []
        }
        if d.si { trampas.append(d); return }
        if d.siempre { repetidas.append(d) }
        if f.queda && !f.encima {
            let id = entra(d.carta, de: d.de, dueño: d.de, ficha: false, d)
            if f.equipo, case .criatura(let c) = d.objeto, indice(c) != nil, let i = indice(id) { mesa[i].lleva = c }
            for a in d.adjetivos { pon(a, en: id, de: d.de) }
            if f.tipo == .Objeto && !f.equipo { ejecuta(d) }
            if d.dos {
                _ = entra(d.carta, de: d.de, dueño: d.de, ficha: true, d)
                if f.tipo == .Objeto && !f.equipo { ejecuta(d) }
            }
            return
        }
        if f.encima {
            guard case .criatura(let c) = d.objeto, indice(c) != nil else { tira(d); return }
            pon(d.carta, en: c, de: d.de); return
        }
        for _ in 0..<(d.dos ? 2 : 1) { ejecuta(d) }
        tira(d)
        if d.trampa { roba(d.de, 1) }
    }

    private mutating func ejecuta(_ d: Dicha) {
        for (k, e, r) in cat[d.carta].efectos where k == .decir { efecto(e, r, de: d.de, fuente: nil, d) }
        limpia()
    }

    /// Puts an adjective, an idea or "nunca" on a creature.
    private mutating func pon(_ c: Int, en id: Int, de j: Int) {
        guard let i = indice(id) else { jugadores[j].tumba.append(c); return }
        mesa[i].encima.append((c, j)); mesa[i].colores |= cat[c].carta.subtipo == "ser" ? cat[c].colores : 0
        var d = Dicha(de: j, carta: c); d.objeto = .criatura(id)
        for (k, e, r) in cat[c].efectos where k == .decir { efecto(e, r, de: j, fuente: nil, d) }
    }

    @discardableResult
    mutating func entra(_ carta: Int, de j: Int, dueño: Int, ficha: Bool, _ d: Dicha? = nil) -> Int {
        let f = cat[carta], id = siguiente; siguiente += 1
        var c = Cosa(id: id, carta: carta, de: j, dueño: dueño, ficha: ficha, colores: f.colores)
        c.girada = f.rasgos.contains(.dormido)
        if f.carta.lema == "gato" { c.vidas = 7 }
        mesa.append(c); anota(.viene(id))
        for (k, e, r) in f.efectos where k == .viene { efecto(e, r, de: j, fuente: id, d ?? Dicha(de: j, carta: carta)) }
        if f.tipo == .Criatura {
            for o in mesa where o.de == j && o.id != id { for (k, e, r) in cat[o.carta].efectos where k == .otra { efecto(e, r, de: j, fuente: o.id, Dicha(de: j, carta: o.carta)) } }
        }
        return id
    }

    mutating func roba(_ j: Int, _ n: Int) {
        for _ in 0..<n {
            guard let c = jugadores[j].mazo.popLast() else { acaba(1 - j); return }
            jugadores[j].mano.append(c)
        }
        anota(.roba(j, n))
    }
    mutating func gana(_ j: Int, _ n: Int) {
        guard n > 0 else { return }
        jugadores[j].vida += n; anota(.vida(j, n))
        for o in mesa where o.de == j { for (k, e, r) in cat[o.carta].efectos where k == .vida { efecto(e, r, de: j, fuente: o.id, Dicha(de: j, carta: o.carta)) } }
    }
    mutating func pierde(_ j: Int, _ n: Int) {
        guard n > 0 else { return }
        jugadores[j].vida -= n; anota(.vida(j, -n))
        if jugadores[j].vida <= 0 { acaba(1 - j) }
    }
    private mutating func acaba(_ g: Int?) { if case .fin = espera { return }; espera = .fin(ganador: g); anota(.fin(g)) }

    /// Damage from a creature (or from a spell cast by `origen`) to a creature or a player.
    mutating func hiere(_ o: Objetivo, _ n: Int, por: Int?, de origen: Int? = nil) {
        guard n > 0 else { return }
        let fi = por.flatMap(indice)
        if let fi, mesa[fi].sinDaño { return }
        let r = fi.map { cuerpo(mesa[$0]).r } ?? []
        switch o {
        case .criatura(let id):
            guard let i = indice(id) else { return }
            if mesa[i].intocable { if let q = fi.map({ mesa[$0].de }) ?? origen { pierde(q, n) }; return }
            mesa[i].daño += n; if r.contains(.envenena) { mesa[i].envenenada = true }
            anota(.daño(o, n))
        case .jugador(let j):
            pierde(j, n); anota(.daño(o, n))
            if let fi, let por {
                if corona == j {
                    let nuevo = mesa[fi].de
                    corona = nuevo
                    for k in mesa.indices where cat[mesa[k].carta].hace(.corona) { mesa[k].de = nuevo }
                }
                for (k, e, ra) in cat[mesa[fi].carta].efectos where k == .hiere { efecto(e, ra, de: mesa[fi].de, fuente: por, Dicha(de: mesa[fi].de, carta: mesa[fi].carta)) }
            }
        case .nada, .dicha: return
        }
        if let fi, r.contains(.bebe) { gana(mesa[fi].de, n) }
    }

    private mutating func efecto(_ e: Efecto, _ r: Rasgos, de j: Int, fuente: Int?, _ d: Dicha) {
        if case .fin = espera { return }
        let rival = 1 - j, n = e.n ?? 1
        var blanco: Int? { if case .criatura(let id) = d.objeto { return indice(id) }; return nil }
        /// The creatures an effect falls on.
        var quienes: [Int] {
            switch e.a {
            case "esta": return fuente.flatMap(indice).map { [$0] } ?? []
            case "mias": return mesa.indices.filter { mesa[$0].de == j && esCriatura(mesa[$0]) && (mesa[$0].id != fuente) }
            case "atacantes": return mesa.indices.filter { ataque.contains(mesa[$0].id) }
            case "suyas": return mesa.indices.filter { mesa[$0].de == rival && esCriatura(mesa[$0]) }
            case "sujetos": return d.sujetos.compactMap(indice)
            default: return blanco.map { [$0] } ?? []
            }
        }
        switch e.haz {
        case .vida: gana(j, n)
        case .pierde: pierde(j, n)
        case .quema: pierde(rival, n)
        case .hiere: hiere(d.objeto, n, por: nil, de: j)
        case .golpea: for s in d.sujetos { if let i = indice(s), mesa[i].sueño == 0 { hiere(d.objeto, cuerpo(mesa[i]).p, por: s) } }
        case .come:
            guard let s = d.sujetos.first.flatMap(indice), let o = blanco, cuerpo(mesa[o]).p < cuerpo(mesa[s]).p else { return }
            mesa[s].p += 1; mesa[s].t += 1; muere(o)
        case .mata: if let o = blanco { muere(o) }
        case .vuelve: if let o = blanco { aCasa(o) }
        case .todosVuelven: for i in mesa.indices.filter({ esCriatura(mesa[$0]) }).reversed() { aCasa(i) }
        case .duerme: for i in quienes { mesa[i].girada = true; mesa[i].sueño = 1 }
        case .calla: for i in quienes { mesa[i].calla = true }
        case .crece: for i in quienes { mesa[i].p += e.p ?? 0; mesa[i].t += e.t ?? 0; mesa[i].rasgos.formUnion(r) }
        case .hoy: for i in quienes { mesa[i].hoyP += e.p ?? 0; mesa[i].hoyT += e.t ?? 0; mesa[i].hoy.formUnion(r); if cat[d.carta].tipo == .Adjetivo { mesa[i].hoyEsta.append(d.carta) } }
        case .nunca: if let o = blanco { mesa[o].noAtaca = true; mesa[o].noBloquea = true }
        case .obliga: if let o = blanco { mesa[o].obligada = true }
        case .presta:
            guard let s = d.sujetos.first.flatMap(indice), let o = blanco else { return }
            mesa[o].hoyP += cuerpo(mesa[s]).p; mesa[s].girada = true
        case .roba: roba(j, n)
        // The card that was named, if it is there: a wrong guess costs the rival nothing.
        case .tira where d.pide != nil: if let k = jugadores[rival].mano.firstIndex(of: d.pide!) { jugadores[rival].tumba.append(jugadores[rival].mano.remove(at: k)) }
        case .tira: for _ in 0..<n where !jugadores[rival].mano.isEmpty { jugadores[rival].tumba.append(jugadores[rival].mano.remove(at: Int.random(in: 0..<jugadores[rival].mano.count, using: &azar))) }
        case .quita: if !jugadores[rival].mano.isEmpty { jugadores[j].mano.append(jugadores[rival].mano.remove(at: Int.random(in: 0..<jugadores[rival].mano.count, using: &azar))) }
        case .trae: for _ in 0..<n { entra(cat.indice[e.que!]!, de: j, dueño: j, ficha: true) }
        case .revive:
            for _ in 0..<n {
                guard let k = jugadores[j].tumba.indices.filter({ cat[jugadores[j].tumba[$0]].tipo == .Criatura }).max(by: { cat[jugadores[j].tumba[$0]].coste.total < cat[jugadores[j].tumba[$1]].coste.total }) else { return }
                entra(jugadores[j].tumba.remove(at: k), de: j, dueño: j, ficha: false)
            }
        case .busca:
            for _ in 0..<n {
                guard let k = d.pide.flatMap({ q in jugadores[j].mazo.firstIndex(of: q) }) ?? (e.que == "nombre" ? mejorNombre(j) : mejorLugar(j)) else { break }
                let c = jugadores[j].mazo.remove(at: k)
                if e.que == "mesa" { jugadores[j].lugares.append(Lugar(carta: c, girado: true)) } else { jugadores[j].mano.append(c) }
            }
            jugadores[j].mazo.shuffle(using: &azar)
        case .copia: if let o = blanco { entra(mesa[o].carta, de: j, dueño: j, ficha: true) }
        case .nace:
            guard let f = fuente.flatMap(indice) else { return }
            let viejo = mesa.remove(at: f)
            if !viejo.ficha { jugadores[viejo.dueño].tumba.append(viejo.carta) }
            entra(cat.criaturas.randomElement(using: &azar)!, de: j, dueño: j, ficha: true)
        case .rana:
            guard let o = blanco else { return }
            suelta(o); let v = mesa[o]
            var c = Cosa(id: v.id, carta: cat.indice["rana"]!, de: v.de, dueño: v.dueño, ficha: v.ficha, colores: 1 << 4)
            c.girada = v.girada; c.nueva = v.nueva; mesa[o] = c
            if !v.ficha { mesa[o].dentro = nil }
        case .traga:
            guard let o = blanco, let f = fuente else { return }
            suelta(o); let c = mesa[o]; mesa.remove(at: o)
            if !c.ficha, let i = indice(f) { mesa[i].dentro = (c.carta, c.dueño) }
        case .paz: siesta = j
        case .corona: corona = j
        case .tesoro: jugadores[j].tinta += n
        case .contra: break
        case .protege: if let o = blanco { mesa[o].sinDaño = true }
        case .esquiva: for i in quienes { mesa[i].intocable = true }
        case .salva: for i in quienes { mesa[i].inmortal = true }
        case .despierta: for i in quienes { mesa[i].girada = false; mesa[i].sueño = 0 }
        }
    }

    /// The noun in the deck most worth asking for: a place when places are short, or the best thing there is mana for.
    public func mejorNombre(_ j: Int) -> Int? {
        let g = jugadores[j], n = g.lugares.count
        if n + g.mano.filter({ cat[$0].tipo == .Lugar }).count < 4 { return mejorLugar(j) }
        return g.mazo.indices.filter { [.Criatura, .Objeto].contains(cat[g.mazo[$0]].tipo) && cat[g.mazo[$0]].coste.total <= n + 1 }.max {
            let a = cat[g.mazo[$0]], b = cat[g.mazo[$1]]; return (a.coste.total, a.carta.rareza.rawValue) < (b.coste.total, b.carta.rareza.rawValue)
        } ?? mejorLugar(j)
    }
    /// The place in the deck that helps most: a color the hand needs and the table lacks.
    func mejorLugar(_ j: Int) -> Int? {
        let g = jugadores[j]
        var hay = [Int](repeating: 0, count: 6), pide = [Int](repeating: 0, count: 5)
        for l in g.lugares { hay[cat[l.carta].da ?? 5] += 1 }
        for c in g.mano { for i in 0..<5 { pide[i] = max(pide[i], Int(cat[c].coste.v[i])) } }
        return g.mazo.indices.filter { cat[g.mazo[$0]].tipo == .Lugar }.max { a, b in
            func v(_ k: Int) -> Int { let d = cat[g.mazo[k]].da ?? 5; return d == 5 ? 50 : (pide[d] - hay[d] - hay[5]) * 10 - hay[d] }
            return v(a) < v(b)
        }
    }

    /// Whom a repeated verb goes for next: the strongest it can finish off, or else the strongest.
    func presa(_ d: Dicha) -> Int? {
        let fuerza = d.sujetos.compactMap(indice).map { cuerpo(mesa[$0]).p }.max() ?? 4, come = cat[d.carta].hace(.come)
        return criaturas(1 - d.de).map { ($0.id, cuerpo($0)) }.filter { !come || $0.1.p < fuerza }.max { a, b in
            func v(_ x: (p: Int, t: Int, r: Rasgos)) -> Int { x.p + x.t + (x.t <= fuerza ? 100 : 0) }
            return v(a.1) < v(b.1)
        }?.0
    }

    // MARK: leaving the table

    /// What was on a creature or in its hands falls off.
    private mutating func suelta(_ i: Int) {
        let id = mesa[i].id
        for (c, de) in mesa[i].encima { jugadores[de].tumba.append(c) }
        mesa[i].encima = []
        for k in mesa.indices where mesa[k].lleva == id { mesa[k].lleva = nil }
        trampas.removeAll { t in if case .criatura(id) = t.objeto { return true }; return t.sujetos == [id] }
        repetidas.removeAll { t in t.sujetos == [id] || (t.objeto == .criatura(id) && cat[t.carta].carta.persona == "paciente") }
        // A habit outlives its victim.
        for k in repetidas.indices where repetidas[k].objeto == .criatura(id) { repetidas[k].objeto = .nada }
    }
    private mutating func aCasa(_ i: Int) {
        suelta(i); let c = mesa.remove(at: i)
        if !c.ficha { jugadores[c.dueño].mano.append(c.carta) }
        sale(c)
    }
    private mutating func sale(_ c: Cosa) { if let (k, d) = c.dentro { entra(k, de: d, dueño: d, ficha: false) } }

    private mutating func muere(_ i: Int) {
        if mesa[i].inmortal && cuerpo(mesa[i]).t > 0 { return }
        if mesa[i].vidas > 1 {
            mesa[i].vidas -= 1; mesa[i].daño = 0; mesa[i].envenenada = false; mesa[i].girada = true; mesa[i].hoyT = max(0, mesa[i].hoyT)
            let id = mesa[i].id; ataque.removeAll { $0 == id }
            return
        }
        suelta(i); let c = mesa.remove(at: i), f = cat[c.carta]
        anota(.muere(carta: c.carta, de: c.de))
        let aMano = f.efectos.contains { $0.0 == .muere && $0.1.haz == .vuelve }
        if !c.ficha { if aMano { jugadores[c.dueño].mano.append(c.carta) } else { jugadores[c.dueño].tumba.append(c.carta) } }
        for (k, e, r) in f.efectos where k == .muere && e.haz != .vuelve { efecto(e, r, de: c.de, fuente: nil, Dicha(de: c.de, carta: c.carta)) }
        sale(c)
    }
    /// Creatures with no toughness left die.
    mutating func limpia() {
        while let i = mesa.firstIndex(where: { esCriatura($0) && (cuerpo($0).t <= 0 || (!$0.inmortal && ($0.envenenada || cuerpo($0).t <= $0.daño))) }) {
            if mesa[i].vidas > 1, cuerpo(mesa[i]).t <= 0 { mesa[i].vidas = 1 }
            muere(i)
        }
    }

    // MARK: attack

    private mutating func empiezaAtaque(_ ids: [Int]) {
        let forzadas = mesa.filter { $0.obligada && puedeAtacar($0) }.map(\.id)
        ataque = ids + forzadas.filter { !ids.contains($0) }
        haAtacado = true
        guard !ataque.isEmpty else { return }
        for id in ataque { if let i = indice(id), !cuerpo(mesa[i]).r.contains(.vigila) { mesa[i].girada = true } }
        if cuenta { anota(.ataca(ataque, Lengua.ataque(ataque, self))) }
        for id in ataque { if let i = indice(id) { let c = mesa[i]; for (k, e, r) in cat[c.carta].efectos where k == .ataca {
            var d = Dicha(de: c.de, carta: c.carta)
            if let o = blancoDeAtaque(e, c.de) { d.objeto = .criatura(o) }
            efecto(e, r, de: c.de, fuente: id, d)
        } } }
        // "Si el caballero ataca…": the rival's waiting sentences spring onto the stack, where they can be answered.
        var saltaron = false
        for var t in trampas where t.de != activo {
            guard case .criatura(let id) = t.objeto, ataque.contains(id), let k = trampas.firstIndex(of: t) else { continue }
            trampas.remove(at: k)
            t.trampa = true; t.id = siguienteDicha; siguienteDicha += 1; t.enRespuesta = false
            pila.append(t); saltaron = true
            if cuenta { anota(.salta(t, Lengua.frase(t, self))) }
        }
        limpia()
        let quedan = ataque.filter { indice($0) != nil }; ataque = quedan
        if case .fin = espera { return }
        if ataque.isEmpty && pila.isEmpty { acabaAtaque(); return }
        entraPrioridad(.ataque, decide: activo, pasaron: 0, autoSaltaPropio: !saltaron)
    }
    /// A creature that does something to a rival creature when it attacks picks the strongest one awake.
    private func blancoDeAtaque(_ e: Efecto, _ j: Int) -> Int? {
        guard e.a == nil else { return nil }
        return mesa.filter { $0.de != j && esCriatura($0) && $0.sueño == 0 }.max { cuerpo($0).p + cuerpo($0).t < cuerpo($1).p + cuerpo($1).t }?.id
    }

    mutating func golpes() {
        func primero(_ id: Int) -> Bool { indice(id).map { cuerpo(mesa[$0]).r.contains(.primero) } ?? false }
        let rapidos = Set((ataque + bloqueos.map(\.quien)).filter(primero))
        for paso in rapidos.isEmpty ? [false] : [true, false] {
            var golpes: [(Objetivo, Int, Int)] = []
            for a in ataque {
                guard let i = indice(a) else { continue }
                let (p, _, r) = cuerpo(mesa[i]), defensores = bloqueos.filter { $0.a == a }.map(\.quien)
                if rapidos.contains(a) == paso {
                    if defensores.isEmpty { golpes.append((.jugador(1 - activo), p, a)) } else {
                        var queda = p
                        let vivos = defensores.compactMap(indice)
                        for (k, b) in vivos.enumerated() {
                            let c = cuerpo(mesa[b]), hace = r.contains(.envenena) ? 1 : max(0, c.t - mesa[b].daño)
                            let da = k == vivos.count - 1 && !r.contains(.arrolla) ? queda : min(queda, hace)
                            golpes.append((.criatura(mesa[b].id), da, a)); queda -= da
                        }
                        if r.contains(.arrolla), queda > 0 { golpes.append((.jugador(1 - activo), queda, a)) }
                    }
                }
                for b in defensores where rapidos.contains(b) == paso { if let k = indice(b) { golpes.append((.criatura(a), cuerpo(mesa[k]).p, b)) } }
            }
            for (o, n, por) in golpes { hiere(o, n, por: por); if case .fin = espera { return } }
            limpia()
        }
    }
    private mutating func acabaAtaque() {
        ataque = []; bloqueos = []
        if case .fin = espera { return }
        espera = .principal; decide = activo
    }

    // MARK: turns

    private mutating func acabaTurno() {
        for i in mesa.indices {
            mesa[i].hoyP = 0; mesa[i].hoyT = 0; mesa[i].hoy = []; mesa[i].hoyEsta = []; mesa[i].daño = 0
            mesa[i].calla = false; mesa[i].sinDaño = false; mesa[i].intocable = false; mesa[i].inmortal = false
        }
        limpia()
        if case .fin = espera { return }
        activo = 1 - activo; decide = activo
        empieza_(primero: false)
    }
    private mutating func empieza_(primero: Bool) {
        turno += 1; haAtacado = false; espera = .principal; anota(.turno(activo))
        jugadores[activo].haIdo = false; jugadores[activo].haEscrito = false
        for i in jugadores[activo].lugares.indices { jugadores[activo].lugares[i].girado = false }
        for i in mesa.indices where mesa[i].de == activo {
            mesa[i].nueva = false
            if mesa[i].sueño > 0 { mesa[i].sueño -= 1 } else { mesa[i].girada = false }
        }
        if !primero { roba(activo, 1) }
        if siesta == activo { siesta = nil; roba(activo, 3) }
        if corona == activo { roba(activo, 1) }
        for o in mesa where o.de == activo { for (k, e, r) in cat[o.carta].efectos where k == .turno { efecto(e, r, de: activo, fuente: o.id, Dicha(de: activo, carta: o.carta)) } }
        for k in repetidas.indices where k < repetidas.count && repetidas[k].de == activo {
            if repetidas[k].objeto == .nada, cat[repetidas[k].carta].objetivo == .rival {
                guard let v = presa(repetidas[k]) else { continue }
                repetidas[k].objeto = .criatura(v)
            }
            if cuenta { let d = repetidas[k]; anota(.repite(d, Lengua.frase(d, self))) }
            ejecuta(repetidas[k])
        }
        for c in mesa where c.de == activo { for (k, de) in c.encima { for (q, e, r) in cat[k].efectos where q == .turno { efecto(e, r, de: de, fuente: c.id, Dicha(de: de, carta: k)) } } }
        limpia()
    }
}
