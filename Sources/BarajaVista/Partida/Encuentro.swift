import Baraja
import SwiftUI

/// A sentence on the wall: what someone has just said.
struct Habla: Identifiable {
    enum Tono { case dice, salta, repite }
    let id: Int, de: Int, piezas: [Pieza], es: String, en: String
    var tono = Tono.dice, tapada = false
    /// Card index to offer as a tappable chip beside the sentence (e.g. rival spells like Lluvia).
    var carta: Int? = nil
    /// The creatures it is about, which light up, and those of them that act, which move.
    var señala: Set<Int> = [], actúan: Set<Int> = []
    /// Waits for a tap before anything happens.
    var espera = false
}

/// A sentence whose forms are being chosen, and what happens when it is right.
struct Ejercicio {
    var piezas: [Pieza], accion: Accion, en: String
    /// What it is done to, in English, for the comments on a wrong form.
    var objeto: String?
    /// Pieces whose form the player chooses, in order.
    var huecos: [Int]
    var hechos: Set<Int> = [], fallos: [Int: [String]] = [:]
    /// Given after two misses.
    var regalados: Set<Int> = []
    /// Typed whole.
    var escrito = false, intentos = 0, dictado: Dictado?
    var actual: Int? { huecos.first { !hechos.contains($0) } }
}

/// A sentence being put together out of cards and creatures.
struct Borrador {
    let carta: Int
    /// Every legal sentence with this card.
    let todas: [Frase]
    var gramatica: Gramatica = [], adjetivos: [Int] = [], sujetos: [Int] = [], objeto = Objetivo.nada, pide: Int?
}

/// The question game: where the card asked for is, and what was tapped.
struct Pregunta {
    enum Que { case dónde, qué, quién }
    let que: Que, acertijo: Acertijo, frase: String; var elegida: Int?
    var bien: Bool { elegida == acertijo.buena }
}

struct Linea: Identifiable { let id: Int, de: Int, es: String, en: String }
struct Dificil: Identifiable { let id: Int, frase: String, en: String, dijo: [String] }

/// One match as the player sees it: it owns the `Partida`, lets the rival act, and says what can be done now.
/// Views show it and call it; they decide nothing.
@MainActor @Observable public final class Encuentro {
    let taller: Taller, cat: Catalogo, rival: Rival
    public internal(set) var p: Partida
    private(set) var apunte: Apunte
    /// Seconds are multiplied by this; 0 runs without waiting.
    let ritmo: Double

    var habla: Habla?
    var borrador: Borrador?
    var ejercicio: Ejercicio?
    var atacan: [Int] = []
    var bloqueos: [Bloqueo] = []
    /// A blocker that still has to be told whom to stop.
    var bloqueador: Int?
    /// An object on the table that someone is about to pick up.
    var recoge: Int?
    var pregunta: Pregunta?
    /// Frozen presentation of every sentence currently on the stack, captured when it was said.
    var enPila: [Int: Habla] = [:]
    /// Auto-pass all priority windows for the rest of this turn (Arena's Pass Turn). Clears on the next turn.
    var dejaPasar = false
    /// A comment, in English with Spanish between asterisks.
    var aviso: String?
    /// While a sentence is being carried out nothing can be chosen.
    var ocupado = true
    var resultado: Resultado?
    var cronica: [Linea] = []
    var dificiles: [Dificil] = []
    let efectos = Efectos()

    /// Everything of the player's is shown in English too.
    var glosa: Bool { didSet { UserDefaults.standard.set(glosa, forKey: "glosa") } }
    /// The forms are hidden and he types the sentence.
    var deMemoria: Bool { didSet { UserDefaults.standard.set(deMemoria, forKey: "deMemoria"); prepara() } }

    @ObservationIgnored private var toque: CheckedContinuation<Void, Never>?
    @ObservationIgnored private var cuenta = 0
    @ObservationIgnored private var ultimoTurno = 0
    /// The way each player last went to a place, and the way he is about to.
    @ObservationIgnored private var ultimoViaje: [Lengua.Paso?] = [nil, nil]
    @ObservationIgnored private var porViajar: [Lengua.Paso?] = [nil, nil]
    /// The way each player last brought a creature onto the table, and the way he is about to.
    @ObservationIgnored private var ultimaLlegada: [Lengua.Entrada?] = [nil, nil]
    @ObservationIgnored private var porLlegar: [Lengua.Entrada?] = [nil, nil]
    @ObservationIgnored private(set) var dejada = false
    @ObservationIgnored private var dichas: [String] = []
    /// Called for something that should never happen, in matches played by the computer.
    @ObservationIgnored var queja: (String) -> Void = { print("QUEJA: \($0)") }

    // MARK: starting

    /// Changes when the rules or what a card does change, and a half-played match can't be replayed. Its words can change freely.
    static func version(_ col: Coleccion) -> String {
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        var h: UInt64 = 0xcbf29ce484222325
        for c in col.cartas { for b in (try? e.encode(c.sinTextos)) ?? Data() { h = (h ^ UInt64(b)) &* 0x100000001b3 } }
        return "2-" + String(h, radix: 16)
    }

    /// `mazos` replaces the decks with others, to see particular cards at work.
    public convenience init(_ taller: Taller, mios: [Mana], nivel: Rival.Nivel, semilla: UInt64 = .random(in: 1...(.max / 4)), ritmo: Double = 1, mazos fijos: [[String]?] = [nil, nil]) {
        let cat = try! Catalogo(taller.coleccion!.cartas), s = Simulacion(cat)
        let otros = Mana.allCases.filter { !mios.contains($0) }, fuera = Int(semilla % 3), suyos = otros.indices.filter { $0 != fuera }.map { otros[$0] }
        let rivalMazo = nivel == .maestro ? s.mazoFuerte(suyos[0], suyos[1], medidas: taller.medidas, semilla: semilla &+ 77) : s.mazo(suyos[0], suyos[1], semilla: semilla &+ 77)
        let mazos = [s.mazo(mios[0], mios[1], semilla: semilla), rivalMazo]
        let a = Apunte(mios: mios, suyos: suyos, nivel: nivel, mazos: zip(fijos, mazos).map { $0 ?? $1.map { cat[$0].carta.lema } }, empieza: Int(semilla / 3 % 2), semilla: semilla, version: Self.version(taller.coleccion!))
        self.init(taller, cat, a, ritmo: ritmo)
    }
    /// A match with the deck drafted, against one of the other seven at the table.
    public convenience init(_ taller: Taller, draft d: Draft, nivel: Rival.Nivel, semilla: UInt64 = .random(in: 1...(.max / 4)), ritmo: Double = 1) {
        let col = taller.coleccion!, sanas = try! Catalogo(col.cartas), mio = d.mio(sanas)
        let suyo = nivel == .maestro ? d.suyoFuerte(semilla, sanas, col.medidas) : d.suyo(Int(semilla % 7), sanas, col.medidas)
        let mazos = [mio.cartas, suyo.cartas]
        let a = Apunte(mios: mio.colores, suyos: suyo.colores, nivel: nivel, mazos: mazos, empieza: Int(semilla / 7 % 2), semilla: semilla, version: Self.version(col), draftSemilla: d.semilla)
        self.init(taller, try! Catalogo(col.cartas, mazos: mazos), a, ritmo: ritmo)
    }
    /// A match with one of the player's constructed decks built from their collection.
    public convenience init(_ taller: Taller, mazo: MazoGuardado, nivel: Rival.Nivel, semilla: UInt64 = .random(in: 1...(.max / 4)), ritmo: Double = 1) {
        let col = taller.coleccion!, sanas = try! Catalogo(col.cartas), mio = mazo.construido(sanas, coleccion: taller.diario.coleccion, semilla: semilla)
        let otros = Mana.allCases.filter { !mio.colores.contains($0) }, fuera = Int(semilla % UInt64(max(1, otros.count)))
        let suyos = otros.count >= 2 ? Array(otros.indices.filter { $0 != fuera }.prefix(2).map { otros[$0] }) : Array(Mana.allCases.prefix(2))
        let sim = Simulacion(sanas)
        let suyoIds = nivel == .maestro ? sim.mazoFuerte(suyos[0], suyos[1], medidas: col.medidas, semilla: semilla &+ 77) : sim.mazo(suyos[0], suyos[1], semilla: semilla &+ 77)
        let suyo = suyoIds.map { sanas[$0].carta.lema }
        let mazos = [mio.cartas, suyo]
        let a = Apunte(mios: mio.colores, suyos: suyos, nivel: nivel, mazos: mazos, empieza: Int(semilla / 3 % 2), semilla: semilla, version: Self.version(col), mazoId: mazo.id)
        self.init(taller, try! Catalogo(col.cartas, mazos: mazos), a, ritmo: ritmo)
    }
    /// The first match: few cards, simple ones, a rival with ten lives, and a good hand to begin with.
    public convenience init(guiado taller: Taller, semilla: UInt64 = Encuentro.semillaGuiada, ritmo: Double = 1) {
        func mazo(_ s: String) -> [String] { s.split(separator: " ").flatMap { let x = $0.split(separator: ":"); return Array(repeating: String(x[0]), count: Int(x[1])!) } }
        let mazos = [mazo("perro:4 loba:4 oso:3 hombre:3 caballo:3 morder:3 golpear:2 fuerte:2 campo:9 cocina:7"), mazo("soldado:4 ladrón:4 diablo:2 toro:2 abuela:3 hambre:1 cueva:8 volcán:8 pueblo:8")]
        let col = taller.coleccion!
        var a = Apunte(mios: [.verde, .rojo], suyos: [.negro, .rojo], nivel: .fácil, mazos: mazos.map { $0.map { $0.precomposedStringWithCanonicalMapping } }, empieza: 0, semilla: semilla, version: Self.version(col))
        a.vidas = [20, 10]
        self.init(taller, try! Catalogo(col.cartas), a, ritmo: ritmo)
    }
    public nonisolated static let semillaGuiada: UInt64 = 22
    /// The match that was left half played, if there is one and the cards haven't changed since.
    public convenience init?(retoma taller: Taller) {
        guard var a = taller.diario.apunte, let col = taller.coleccion, a.version == Self.version(col) else { return nil }
        taller.diario.apunte = nil
        self.init(taller, try! Catalogo(col.cartas, mazos: a.mazos), a, ritmo: 1)
        a.dejada = false; taller.diario.apunte = a
    }
    private init(_ taller: Taller, _ cat: Catalogo, _ a: Apunte, ritmo: Double) {
        self.taller = taller; self.cat = cat; apunte = a; self.ritmo = ritmo; rival = Rival(a.nivel)
        glosa = UserDefaults.standard.object(forKey: "glosa") as? Bool ?? true; deMemoria = UserDefaults.standard.bool(forKey: "deMemoria")
        p = Partida(cat, a.mazos.map { $0.map { cat.indice[$0]! } }, empieza: a.empieza, semilla: a.semilla, cuenta: true, vidas: a.vidas ?? [20, 20])
        for x in a.acciones { p.haz(x) }
        ultimoTurno = p.turno
        for d in p.pila { enPila[d.id] = construyeHabla(d, en: p) }
        for c in taller.coleccion!.cartas where c.ficha == true { _ = taller.pintura(c) }
    }
    public func empieza() { Task { await corre() } }
    /// Leaves the match where it is; it can be taken up again.
    func deja() { dejada = true; if resultado == nil, ritmo > 0 { apunte.dejada = true; taller.diario.apunte = apunte }; sigue() }

    // MARK: what is going on

    enum Modo: Equatable { case nada, escucha, principal, prioridad, bloquear, pregunta, fin }
    var modo: Modo {
        if resultado != nil { return .fin }
        if pregunta != nil { return .pregunta }
        if let h = habla, h.espera { return .escucha }
        guard !ocupado, p.decide == 0 else { return .nada }
        switch p.espera {
        case .principal: return .principal
        case .prioridad: return .prioridad
        case .bloquear: return .bloquear
        case .pregunta: return .pregunta
        case .fin: return .fin
        }
    }
    var pasoPrioridad: Partida.Paso? { if case .prioridad(let paso) = p.espera { return paso }; return nil }
    var enRespuesta: Bool { !p.pila.isEmpty }
    var controlTotal: Bool { p.control[0] }
    func hablaEnPila(_ d: Dicha) -> Habla { enPila[d.id] ?? construyeHabla(d, en: p) }
    private func construyeHabla(_ d: Dicha, en q: Partida) -> Habla {
        let esNo = cat[d.carta].hace(.contra)
        let llegada = llegadaDe(d, en: q)
        let base = llegada?.piezas ?? Lengua.piezas(d, q), ps = d.enRespuesta ? Lengua.respuesta(base, esNo: esNo) : base
        let enBase = llegada?.en ?? Lengua.english(d, q, tapada: d.si && d.de == 1)
        let en = d.enRespuesta ? Lengua.englishRespuesta(enBase, esNo: esNo) : enBase
        let tapada = d.si && d.de == 1
        return Habla(id: d.id, de: d.de, piezas: ps, es: Lengua.une(ps), en: en, tono: d.trampa ? .salta : .dice, tapada: tapada,
                     carta: !tapada && d.de == 1 ? d.carta : nil,
                     señala: tapada ? [] : Set(d.sujetos + (d.objeto.criatura.map { [$0] } ?? [])), actúan: tapada ? [] : actúan(d))
    }
    /// Programmatic varied arrival sentence for plain creature casts (no `dos`, extra adjectives, or custom `dice`).
    private func llegadaDe(_ d: Dicha, en q: Partida) -> Lengua.Llegada? {
        let f = cat[d.carta]
        guard f.tipo == .Criatura, !d.dos, d.adjetivos.isEmpty, f.carta.dice == nil else { return nil }
        let v = Lengua.llegada(f.carta, q, d.de, menos: ultimaLlegada[d.de], semilla: apunte.semilla &+ UInt64(q.turno * 1000 &+ d.carta * 31 &+ q.mesa.count * 7))
        porLlegar[d.de] = v.entrada
        return v
    }
    func carta(_ i: Int) -> Carta { cat[i].carta }
    /// What is true of a creature only for now, in words.
    func porHoy(_ c: Cosa) -> [String] {
        c.hoyEsta.map { Lengua.dicho(carta($0), de: carta(c.carta)) } + (c.calla ? ["no bloquea"] : []) + (c.sinDaño ? ["no hace daño"] : []) + (c.intocable ? ["esquiva"] : [])
    }
    var mano: [Int] { p.jugadores[0].mano }
    var frases: [Frase] { Rival().frases(p, 0, rapidas: modo == .prioridad, todas: true) }
    /// What a question asks.
    private func qué(_ c: Int) -> Pregunta.Que? { let f = cat[c]; return f.tipo != .Pregunta ? nil : f.hace(.busca) ? .dónde : f.hace(.tira) ? .qué : .quién }
    /// Creatures the player could send to attack.
    var puedenAtacar: [Int] { modo == .principal ? p.criaturas(0).filter { p.puedeAtacar($0) && p.cuerpo($0).p > 0 }.map(\.id) : [] }

    /// Cards in the hand that can be used now.
    var jugables: Set<Int> {
        switch modo {
        case .principal: return Set(frases.map { mano[$0.carta] } + (p.jugadores[0].haIdo ? [] : mano.filter { cat[$0].tipo == .Lugar }))
        case .prioridad: return Set(frases.map { mano[$0.carta] })
        default: return []
        }
    }
    /// Why a card can't be used.
    func porQueNo(_ c: Int) -> (es: String, en: String) {
        let f = cat[c]
        if modo == .prioridad && !f.rapida { return ("Ahora, solo algo rápido.", "Right now, only an instant or flash card.") }
        if f.tipo == .Lugar { return ("Ya has ido a un lugar este turno.", "You have already gone to a place this turn.") }
        if f.hace(.contra) { return ("Espera a que haya una frase en la pila.", "Wait for a sentence on the stack.") }
        if !p.puedePagar(0, f.coste) { return ("Te falta maná.", "You don’t have the mana for it.") }
        return ("No hay a quién.", "There is no creature it could act on.")
    }

    // MARK: putting a sentence together

    private func casan(_ b: Borrador) -> [Frase] {
        b.todas.filter { f in
            f.gramatica == b.gramatica && Set(b.sujetos).isSubset(of: f.sujetos) && (b.objeto == .nada || f.objeto == b.objeto)
                && Set(b.adjetivos).isSubset(of: f.adjetivos.map { mano[$0] })
        }
    }
    private func entera(_ b: Borrador) -> Frase? {
        guard var f = casan(b).first(where: { $0.sujetos.count == b.sujetos.count && $0.objeto == b.objeto && $0.adjetivos.count == b.adjetivos.count }) else { return nil }
        f.sujetos = b.sujetos; f.pide = b.pide
        return f
    }
    /// The draft if `x` were tapped now; nil if that leads nowhere.
    private func con(_ x: Objetivo, _ b: Borrador) -> Borrador? {
        var b = b
        if case .criatura(let id) = x, let k = b.sujetos.firstIndex(of: id) { b.sujetos.remove(at: k); return b }
        if b.objeto == x { b.objeto = .nada; return b }
        if case .criatura(let id) = x { var c = b; c.sujetos.append(id); if !casan(c).isEmpty { return c } }
        var c = b; c.objeto = x; if !casan(c).isEmpty { return c }
        // Changing one's mind: another target, or another subject in place of the only one.
        guard case .criatura(let id) = x, b.sujetos.count == 1 else { return nil }
        c = b; c.sujetos = [id]; return casan(c).isEmpty ? nil : c
    }
    /// What can be tapped now, and does something.
    var vivas: Set<Objetivo> {
        if let b = borrador, cat[b.carta].tipo == .Pregunta { return [] }
        if let b = borrador { return Set((p.mesa.map { Objetivo.criatura($0.id) } + [.jugador(1)]).filter { con($0, b) != nil }) }
        if recoge != nil { return Set(p.criaturas(0).map { .criatura($0.id) }) }
        switch modo {
        case .principal: return Set((puedenAtacar + recogibles).map { .criatura($0) })
        case .bloquear:
            if let q = bloqueador { return Set(p.ataque.filter { bloquea(q, $0) }.map { .criatura($0) } + [.criatura(q)]) }
            return Set(p.criaturas(0).filter { b in p.ataque.contains { bloquea(b.id, $0) } }.map { .criatura($0.id) })
        default: return []
        }
    }
    private func bloquea(_ b: Int, _ a: Int) -> Bool { p.puedeBloquear(p.mesa[p.indice(b)!], p.mesa[p.indice(a)!]) }
    private var recogibles: [Int] {
        guard p.puedePagar(0, Coste("1")), !p.criaturas(0).isEmpty else { return [] }
        return p.mesa.filter { $0.de == 0 && cat[$0.carta].equipo && $0.lleva == nil }.map(\.id)
    }

    enum Ficha: Hashable { case gramatica(Gramatica), adjetivo(Int) }
    /// The small words and adjectives that could go into the sentence, and whether each is in it.
    var fichas: [(ficha: Ficha, palabra: String, dentro: Bool, coste: Coste)] {
        guard let b = borrador, modo == .principal || modo == .prioridad else { return [] }
        var r: [(ficha: Ficha, palabra: String, dentro: Bool, coste: Coste)] = []
        for g in [Gramatica.dos, .siempre, .si] {
            var c = b; c.gramatica = g
            if b.gramatica == g || !casan(c).isEmpty { r.append((.gramatica(g), g.palabra, b.gramatica == g, cat.coste(g))) }
        }
        for a in Set(mano).sorted() where cat[a].tipo == .Adjetivo && a != b.carta {
            var c = b; c.adjetivos.append(a)
            if b.adjetivos.contains(a) || !casan(c).isEmpty { r.append((.adjetivo(a), carta(a).lema, b.adjetivos.contains(a), cat[a].coste)) }
        }
        return r
    }
    func toca(_ f: Ficha) {
        guard var b = borrador else { return }
        switch f {
        case .gramatica(let g): b.gramatica = b.gramatica == g ? [] : g
        case .adjetivo(let a): if let k = b.adjetivos.firstIndex(of: a) { b.adjetivos.remove(at: k) } else { b.adjetivos.append(a) }
        }
        aviso = nil; borrador = b; prepara()
    }
    /// What the sentence costs as it stands.
    var coste: Coste? {
        guard let b = borrador, let i = mano.firstIndex(of: b.carta) else { return nil }
        if let f = entera(b) { return p.coste(f, 0) }
        var f = Frase(carta: i); f.gramatica = b.gramatica; f.sujetos = b.sujetos
        f.adjetivos = b.adjetivos.compactMap { mano.firstIndex(of: $0) }
        return p.coste(f, 0)
    }
    /// The sentence so far, with questions where a creature is missing.
    var enBorrador: [Pieza]? {
        guard let b = borrador else { return nil }
        let ps = Lengua.borrador(dicha(b), p)
        return enRespuesta ? Lengua.respuesta(ps, esNo: cat[b.carta].hace(.contra)) : ps
    }
    private func dicha(_ b: Borrador) -> Dicha {
        var f = Frase(carta: mano.firstIndex(of: b.carta)!); f.gramatica = b.gramatica; f.sujetos = b.sujetos; f.objeto = b.objeto; f.pide = b.pide
        f.adjetivos = b.adjetivos.compactMap { mano.firstIndex(of: $0) }
        return p.dicha(f, 0)
    }
    enum Falta { case quien, aQuien, que, queDicha }
    /// What the player has to choose next, if anything.
    var falta: Falta? {
        guard let b = borrador, ejercicio == nil else { return nil }
        if cat[b.carta].hace(.contra) { return .queDicha }
        if cat[b.carta].tipo == .Pregunta { return .que }
        if cat[b.carta].conSujeto, b.sujetos.isEmpty || cat[b.carta].objetivo == .nada { return .quien }
        return .aQuien
    }
    /// Stack sentences that can be targeted by the "no" being cast.
    var dichasVivas: Set<Int> {
        guard let b = borrador, cat[b.carta].hace(.contra) else { return [] }
        return Set(b.todas.compactMap { if case .dicha(let id) = $0.objeto { return id }; return nil })
    }
    func tocaDicha(_ id: Int) {
        guard var b = borrador, dichasVivas.contains(id) else { return }
        b.objeto = .dicha(id); borrador = b; prepara()
        if let e = ejercicio, !e.escrito, e.huecos.isEmpty { dilo() }
    }
    /// The nouns left in the deck, to ask for.
    var buscables: [Int] {
        Array(Set(p.jugadores[0].mazo)).filter { [.Lugar, .Criatura, .Objeto].contains(cat[$0].tipo) }.sorted { (cat[$0].tipo == .Lugar ? 1 : 0, carta($0).numero) < (cat[$1].tipo == .Lugar ? 1 : 0, carta($1).numero) }
    }
    func busca(_ c: Int) { borrador?.pide = c; prepara() }

    /// Turns a finished choice into a sentence with gaps.
    private func prepara() {
        ejercicio = nil
        if let b = borrador {
            // A question needs no creature: the answer names it.
            var preguntada: Frase? { guard let q = qué(b.carta), q != .dónde || b.pide != nil else { return nil }; var f = b.todas[0]; f.objeto = .nada; f.pide = b.pide; return f }
            guard let f = cat[b.carta].tipo == .Pregunta ? preguntada : entera(b) else { return }
            let d = p.dicha(f, 0), esNo = cat[d.carta].hace(.contra)
            let llegada = llegadaDe(d, en: p)
            let base = llegada?.piezas ?? Lengua.piezas(d, p)
            let ps = enRespuesta ? Lengua.respuesta(base, esNo: esNo) : base
            let enBase = llegada?.en ?? Lengua.english(d, p)
            let en = enRespuesta ? Lengua.englishRespuesta(enBase, esNo: esNo) : enBase
            ejercicio = haz(ps, .decir(f), en, Lengua.inglesObjeto(d, p))
            // Varied creature arrivals always ask at least the least-sure form, just like journeys.
            if llegada != nil, ejercicio!.huecos.isEmpty, let k = ps.indices.filter({ ps[$0].prueba != nil }).min(by: { firmeza(ps[$0]) < firmeza(ps[$1]) }) { ejercicio!.huecos = [k] }
            ejercicio!.escrito = deMemoria && !esNo
        } else if !atacan.isEmpty {
            let q = Lengua.ataca(atacan, p)
            ejercicio = haz(q, .atacar(atacan), Lengua.attacks(atacan, p), solo: q.count - 1)
        } else if modo == .bloquear, !bloqueos.isEmpty {
            let g = Lengua.bloquea(bloqueos, p)
            // Several sentences are joined; only the first asks for its verb.
            let q = g.enumerated().flatMap { k, s in s.enumerated().map { i, x in var y = x; if i == 0, k > 0 { y.texto = x.texto.prefix(1).uppercased() + x.texto.dropFirst() }; if i == s.count - 1, k < g.count - 1 { y.texto += "." }; return y } }
            ejercicio = haz(q, .bloquear(bloqueos), Lengua.blocks(bloqueos, p), solo: g[0].firstIndex { $0.prueba?.carta == "bloquear" })
        }
    }
    private func haz(_ piezas: [Pieza], _ a: Accion, _ en: String, _ objeto: String? = nil, solo: Int? = nil) -> Ejercicio {
        let h = solo.map { [$0] } ?? piezas.indices.filter { i in piezas[i].prueba.map { !taller.memoria.segura($0) } ?? false }
        return Ejercicio(piezas: piezas, accion: a, en: en, objeto: objeto, huecos: h)
    }

    // MARK: what the player does

    /// A card of the hand, by its place in it. Returns false if it can't be used now.
    @discardableResult func elige(_ i: Int) -> Bool {
        let c = mano[i]
        // Said along with the sentence being made, when it can be.
        if let b = borrador, fichas.contains(where: { $0.ficha == .adjetivo(c) }), b.carta != c { toca(.adjetivo(c)); return true }
        guard jugables.contains(c) else { let q = porQueNo(c); aviso = "*\(q.es)* \(q.en)"; return false }
        suelta()
        if cat[c].tipo == .Lugar {
            let v = viaje(c, 0)
            ejercicio = haz(v.piezas, .ir(i), v.en)
            // There is always something to fill in: when every form is sure, the least sure of them.
            if ejercicio!.huecos.isEmpty, let k = v.piezas.indices.filter({ v.piezas[$0].prueba != nil }).min(by: { firmeza(v.piezas[$0]) < firmeza(v.piezas[$1]) }) { ejercicio!.huecos = [k] }
            return true
        }
        var b = Borrador(carta: c, todas: frases.filter { mano[$0.carta] == c })
        if cat[c].hace(.contra) {
            let objetivos = Set(b.todas.map(\.objeto))
            if objetivos.count == 1 { b.objeto = objetivos.first!; borrador = b; prepara(); dilo(); return true }
            borrador = b; prepara(); return true
        }
        // When there is only one enemy to act on, or one creature to do it, it goes in by itself, once the player has learned to choose.
        if !taller.guia.pendiente(Guia.aQuien(cat[c]).id), cat[c].tipo != .Pregunta, [.rival, .mia].contains(cat[c].objetivo), !cat[c].conSujeto || cat[c].objetivo == .rival, case let o = Set(b.todas.map(\.objeto)), o.count == 1 { b.objeto = o.first! }
        if !taller.guia.pendiente("quienHace"), cat[c].conSujeto, case let s = Set(b.todas.map(\.sujetos)), s.count == 1 { b.sujetos = s.first! }
        borrador = b; prepara()
        return true
    }
    private func firmeza(_ x: Pieza) -> Double { x.prueba.flatMap { taller.memoria.palabras[$0.carta + "/" + $0.clase.rawValue]?.estabilidad } ?? 0 }
    /// How player `j` says that he goes to `c` this turn: the same however often the card is picked up, and not as he said it last time.
    private func viaje(_ c: Int, _ j: Int) -> Lengua.Viaje {
        let v = Lengua.viaje(carta(c), p, j, nivel: taller.memoria.nivelDeViaje, menos: ultimoViaje[j], semilla: apunte.semilla &+ UInt64(p.turno * 1000 + c))
        porViajar[j] = v.paso; return v
    }
    /// A creature or an object on the table. Returns false if tapping it means nothing now.
    @discardableResult func toca(_ id: Int) -> Bool {
        if let b = borrador {
            guard let c = con(.criatura(id), b) else { return false }
            aviso = nil; borrador = c; prepara(); return true
        }
        guard vivas.contains(.criatura(id)) else { return false }
        aviso = nil
        if let o = recoge { ejercicio = haz(Lengua.coge(id, o, p), .coger(objeto: o, criatura: id), Lengua.picks(id, o, p)); if ejercicio!.huecos.isEmpty { dilo() }; return true }
        if modo == .principal {
            if recogibles.contains(id) { suelta(); recoge = id; return true }
            if let k = atacan.firstIndex(of: id) { if !p.obligadas.contains(id) { atacan.remove(at: k) } } else { atacan.append(id); atacan += p.obligadas.filter { !atacan.contains($0) } }
            prepara()
        } else if modo == .bloquear {
            if let q = bloqueador {
                if q != id { bloqueos.append(Bloqueo(quien: q, a: id)) }
                bloqueador = nil
            } else {
                bloqueos.removeAll { $0.quien == id }
                let a = p.ataque.filter { bloquea(id, $0) }
                if a.count == 1, !taller.guia.pendiente(Guia.aQuienBloquea.id) { bloqueos.append(Bloqueo(quien: id, a: a[0])) } else { bloqueador = id }
            }
            prepara()
        }
        return true
    }
    /// The rival in person, for a fire.
    func tocaRival() { if let b = borrador, let c = con(.jugador(1), b) { aviso = nil; borrador = c; prepara() } }

    func suelta() { borrador = nil; ejercicio = nil; atacan = []; bloqueos = []; bloqueador = nil; recoge = nil; aviso = nil }

    /// A form for the gap that is open.
    func responde(_ forma: String) {
        guard var e = ejercicio, let k = e.actual, let q = e.piezas[k].prueba else { return }
        let x = e.piezas[k], bien = forma == x.texto, n = (e.fallos[k]?.count ?? 0) + 1
        apunta(x, q, forma, bien, false, n, e)
        if bien { e.hechos.insert(k); aviso = nil } else {
            aviso = Lengua.explica(x, dijo: forma, objeto: e.objeto)
            e.fallos[k, default: []].append(forma)
            if n == 2 { e.hechos.insert(k); e.regalados.insert(k) }
        }
        ejercicio = e
        if e.actual == nil { dilo() }
    }
    /// The whole sentence, typed.
    func escribe(_ s: String) {
        guard var e = ejercicio, e.escrito else { return }
        let r = Dictado(s, e.piezas); e.intentos += 1; e.dictado = r
        for (k, x) in e.piezas.enumerated() { if let q = x.prueba { apunta(x, q, r.fallos[k] ?? x.texto, r.fallos[k] == nil, true, e.intentos, e) } }
        if r.bien {
            aviso = r.acentos.isEmpty ? nil : "Mind the accent: *" + r.acentos.joined(separator: ", ") + "*."
            ejercicio = e; dilo(); return
        }
        let k = r.fallos.keys.sorted().first { !e.piezas[$0].señala || e.piezas[$0].prueba != nil } ?? r.fallos.keys.sorted().first
        if let k, let dijo = r.fallos[k] {
            let x = e.piezas[k]
            if x.opciones.contains(dijo) { aviso = Lengua.explica(x, dijo: dijo, objeto: e.objeto) }
            else if dijo.isEmpty { aviso = "A word is missing" + (k > 0 ? " after *\(e.piezas[k - 1].texto)*." : " at the beginning.") }
            else { aviso = "*\(dijo.prefix(1).uppercased() + dijo.dropFirst())* isn’t the word" + (k > 0 ? " after *\(e.piezas[k - 1].texto)*." : " to begin with.") }
        } else { aviso = r.desorden ? "The right words, in another order." : "There is a word too many." }
        if e.intentos == 2 { e.regalados = Set(r.fallos.keys); e.hechos = Set(e.huecos); aviso = nil; ejercicio = e; dilo() } else { ejercicio = e }
    }
    private func apunta(_ x: Pieza, _ q: Prueba, _ dada: String, _ bien: Bool, _ memoria: Bool, _ n: Int, _ e: Ejercicio) {
        let f = Lengua.une(e.piezas)
        taller.anota(Respuesta(carta: q.carta, clase: q.clase.rawValue, pedida: x.texto, dada: dada, bien: bien, deMemoria: memoria, intento: n, frase: f))
        guard !bien else { return }
        cuenta += 1
        if let k = dificiles.firstIndex(where: { $0.frase == f }) { if !dada.isEmpty, !dificiles[k].dijo.contains(dada) { dificiles[k] = Dificil(id: dificiles[k].id, frase: f, en: e.en, dijo: dificiles[k].dijo + [dada]) } }
        else { dificiles.append(Dificil(id: cuenta, frase: f, en: e.en, dijo: dada.isEmpty ? [] : [dada])) }
    }

    /// Says the sentence that is ready.
    func dilo() {
        guard let e = ejercicio, !ocupado else { return }
        ocupado = true
        let b = borrador
        Task {
            let a = e.accion
            let quienes = b.map { Set($0.sujetos + ($0.objeto.criatura.map { [$0] } ?? [])) } ?? Set(atacan + bloqueos.map(\.quien))
            await muestra(Habla(id: nueva(), de: 0, piezas: e.piezas, es: Lengua.une(e.piezas), en: e.en, señala: quienes, actúan: b.map { Set($0.sujetos.isEmpty ? $0.objeto.criatura.map { [$0] } ?? [] : $0.sujetos) } ?? quienes))
            if case .decir = a, let b {
                let principal = carta(b.carta)
                dichas.append(principal.lema); taller.juega(principal)
                for adj in b.adjetivos { let k = carta(adj); dichas.append(k.lema); taller.juega(k) }
                if e.escrito, e.regalados.isEmpty, !p.jugadores[0].haEscrito { p.haz(.tinta); apunta(.tinta); efectos.numero("+1 tinta", .jugador(0), Color(pigmento: "celeste")); await pausa(0.5) }
            }
            let antes = p
            let eraLlegada = b.map { cat[$0.carta].tipo == .Criatura && !$0.gramatica.contains(.dos) && $0.adjetivos.isEmpty && carta($0.carta).dice == nil } ?? false
            if case .ir(let i) = a { ultimoViaje[0] = porViajar[0]; taller.anota(Respuesta(carta: carta(mano[i]).lema, clase: Memoria.viaje, pedida: porViajar[0]?.rawValue ?? "", dada: "", bien: e.fallos.isEmpty && e.intentos < 2, deMemoria: e.escrito, intento: 1, frase: Lengua.une(e.piezas))) }
            await aplica(a); suelta()
            if eraLlegada { ultimaLlegada[0] = porLlegar[0] }
            if case .decir(let f) = a, p.pila.isEmpty { cuentaDaño(antes, f) }
            if let b, e.fallos.isEmpty, e.intentos < 2 { for c in [b.carta] + b.adjetivos where carta(c).gastada == true { restaura(carta(c)) } }
            await corre()
        }
    }
    /// The first time a creature bites or hits another, the numbers behind what happened.
    private func cuentaDaño(_ q: Partida, _ f: Frase) {
        guard taller.guia.magic == false, taller.guia.pendiente("cuentas"), cat[q.jugadores[0].mano[f.carta]].hace(.golpea), f.sujetos.count == 1, let s = q.indice(f.sujetos[0]), let id = f.objeto.criatura, let o = q.indice(id) else { return }
        taller.guia.aprende("cuentas")
        let (n, t) = (q.cuerpo(q.mesa[s]).p, q.cuerpo(q.mesa[o]).t), quien = "*\(carta(q.mesa[s].carta).titulo)*", aQuien = "*\(carta(q.mesa[o].carta).titulo)*"
        aviso = "\(quien) hits with \(n), and \(aQuien) can take \(t). " + (p.indice(id) == nil ? "So it’s dead, and your creature isn’t hurt." : "So it’s hurt but alive, and it heals when the turn ends.")
    }
    /// A worn card said without a mistake is a step nearer to being whole again, from the next match on.
    private func restaura(_ c: Carta) {
        guard let n = taller.restaura(c.lema) else { return }
        aviso = n == 0 ? "*\(c.titulo)* is restored: from the next match it costs what it should." : "*\(c.titulo)*: \(n) more without a mistake and it is restored."
    }
    func pasa() {
        guard !ocupado else { return }
        // Hungry creatures attack before the turn can end.
        if modo == .principal, case let o = p.obligadas, !o.isEmpty { suelta(); atacan = o; prepara(); aviso = "Hungry creatures attack every turn. The turn ends after that."; return }
        let a: Accion = modo == .bloquear ? .bloquear([]) : .pasar
        suelta(); ocupado = true
        Task { await aplica(a); await corre() }
    }
    /// Lets all remaining priority stops pass automatically until the next turn.
    func dejaPasarTurno() {
        guard !ocupado else { return }
        dejaPasar = true
        if modo == .prioridad { pasa() }
    }
    /// Turns Arena-style full control on or off (recorded so the match stays replayable).
    func ponControlTotal(_ on: Bool) {
        guard p.control[0] != on else { return }
        p.haz(.control(0, on)); apunta(.control(0, on))
        if !on, !ocupado, p.decide != 0 { ocupado = true; Task { await corre() } }
    }
    /// Goes on after reading what the rival said.
    func sigue() { let t = toque; toque = nil; t?.resume() }

    // MARK: the story

    private func nueva() -> Int { cuenta += 1; return cuenta }
    func pausa(_ s: Double) async { if ritmo > 0 { try? await Task.sleep(for: .seconds(s * ritmo)) } else { await Task.yield() } }

    private func muestra(_ h: Habla) async {
        cronica.append(Linea(id: h.id, de: h.de, es: h.tapada ? Self.tapada(h.piezas) : h.es, en: h.en))
        withAnimation(.snappy) { habla = h }
        efectos.gesticulan(h.actúan)
        taller.di(h.tapada ? Self.tapada(h.piezas).replacingOccurrences(of: "…", with: ",") : h.es, h.de == 1 ? .rival : .jugador)
        if h.espera { await withCheckedContinuation { toque = $0 } ; withAnimation(.snappy) { habla?.espera = false } } else { await pausa(0.35 + 0.05 * Double(h.piezas.count)) }
    }
    /// The creatures that are the subject of a sentence: whoever does it, or else whoever it happens to.
    private func actúan(_ d: Dicha) -> Set<Int> { Set(d.sujetos.isEmpty ? d.objeto.criatura.map { [$0] } ?? [] : d.sujetos) }
    /// A sentence without its names.
    static func tapada(_ q: [Pieza]) -> String {
        var r: [Pieza] = []
        for x in q { if !x.señala { r.append(x) } else if r.last?.texto != "…" { var y = x; y.texto = "…"; r.append(y) } }
        return Lengua.une(r)
    }

    /// Lets the rival act until the player has something to decide.
    private func corre() async {
        while !dejada {
            if p.turno != ultimoTurno { ultimoTurno = p.turno; dejaPasar = false }
            if case .fin(let g) = p.espera { acaba(g); return }
            if p.decide == 0 {
                if case .pregunta(let d) = p.espera {
                    ocupado = false
                    withAnimation(.snappy) { habla = nil }
                    let r = await pregunta(d); if dejada { return }
                    ocupado = true
                    await aplica(r)
                    continue
                }
                if case .prioridad(let paso) = p.espera {
                    let sinJugadas = !p.puedeResponder(0, en: paso) || Rival().frases(p, 0, rapidas: true, todas: true).isEmpty
                    if dejaPasar || (!controlTotal && sinJugadas) {
                        ocupado = true; await aplica(.pasar); continue
                    }
                }
                if case .principal = p.espera, !controlTotal, !taller.guia.pendiente("fin"), p.obligadas.isEmpty {
                    let sinLugar = p.jugadores[0].haIdo || !p.jugadores[0].mano.contains { cat[$0].tipo == .Lugar }
                    let sinHechizos = Rival().frases(p, 0, rapidas: false, todas: true).isEmpty
                    let sinAtaque = p.haAtacado || !p.criaturas(0).contains { p.puedeAtacar($0) && p.cuerpo($0).p > 0 }
                    if sinLugar && sinHechizos && sinAtaque && recogibles.isEmpty {
                        ocupado = true
                        await pausa(0.35)
                        if dejada { return }
                        await aplica(.pasar)
                        continue
                    }
                }
                ocupado = false
                if modo == .bloquear { suelta() }
                withAnimation(.snappy) { habla = nil }
                return
            }
            ocupado = true
            var a = rival.decide(p)
            if a == .pasar, p.espera == .principal, !p.obligadas.isEmpty { a = .atacar(p.obligadas) }
            await presenta(a); if dejada { return }
            let eraLlegadaRival: Bool = {
                if case .decir(let f) = a {
                    let d = p.dicha(f, 1)
                    return cat[d.carta].tipo == .Criatura && !d.dos && d.adjetivos.isEmpty && cat[d.carta].carta.dice == nil
                }
                return false
            }()
            await aplica(a)
            if eraLlegadaRival { ultimaLlegada[1] = porLlegar[1] }
        }
    }
    /// What the rival is about to do, said before it happens.
    private func presenta(_ a: Accion) async {
        var h: Habla?
        var sinEspera = false
        switch a {
        case .ir(let i): let v = viaje(p.jugadores[1].mano[i], 1); ultimoViaje[1] = v.paso; h = Habla(id: nueva(), de: 1, piezas: v.piezas, es: Lengua.une(v.piezas), en: v.en)
        case .decir(let f):
            var d = p.dicha(f, 1); d.enRespuesta = !p.pila.isEmpty
            let esNo = cat[d.carta].hace(.contra)
            let llegada = llegadaDe(d, en: p)
            let base = llegada?.piezas ?? Lengua.piezas(d, p), q = d.enRespuesta ? Lengua.respuesta(base, esNo: esNo) : base
            let enBase = llegada?.en ?? Lengua.english(d, p, tapada: d.si), en = d.enRespuesta ? Lengua.englishRespuesta(enBase, esNo: esNo) : enBase
            h = Habla(id: nueva(), de: 1, piezas: q, es: Lengua.une(q), en: en, tapada: d.si, carta: d.si ? nil : d.carta, señala: d.si ? [] : Set(d.sujetos + (d.objeto.criatura.map { [$0] } ?? [])), actúan: d.si ? [] : actúan(d))
            // If the player will immediately get priority on the stack to answer this sentence, don't make them tap Sigue first.
            var prueba = p; prueba.cuenta = false; prueba.haz(a)
            if case .prioridad(let paso) = prueba.espera, prueba.decide == 0, !prueba.pila.isEmpty, !dejaPasar, prueba.puedeResponder(0, en: paso) { sinEspera = true }
        case .coger(let o, let c): let q = Lengua.coge(c, o, p); h = Habla(id: nueva(), de: 1, piezas: q, es: Lengua.une(q), en: Lengua.picks(c, o, p), señala: [c, o], actúan: [c])
        case .atacar(let ids): let q = Lengua.ataca(ids, p); h = Habla(id: nueva(), de: 1, piezas: q, es: Lengua.une(q), en: Lengua.attacks(ids, p), señala: Set(ids), actúan: Set(ids))
        case .bloquear(let b) where !b.isEmpty:
            let g = Lengua.bloquea(b, p)
            h = Habla(id: nueva(), de: 1, piezas: g.enumerated().flatMap { k, s in s.enumerated().map { i, x in var y = x; if i == 0, k > 0 { y.texto = x.texto.prefix(1).uppercased() + x.texto.dropFirst() }; if i == s.count - 1, k < g.count - 1 { y.texto += "." }; return y } },
                      es: Lengua.bloqueo(b, p), en: Lengua.blocks(b, p), señala: Set(b.map(\.quien) + b.map(\.a)), actúan: Set(b.map(\.quien)))
        default: break
        }
        guard var h else { return }
        h.espera = !sinEspera
        // Going somewhere (or anything while "let it all through" is active) moves on by itself unless its English is being read.
        if !sinEspera, (a.esIr || dejaPasar) { let id = h.id, s = dejaPasar ? 1.6 : 2.6; Task { await pausa(s); if habla?.id == id, !glosaDeHabla { sigue() } } }
        glosaDeHabla = false
        await muestra(h)
    }
    /// The English of what the rival is saying is showing.
    var glosaDeHabla = false

    /// Takes a decision: what springs from it is said, blows are struck, and the table changes.
    private func aplica(_ a: Accion) async {
        var q = p; let k = q.sucesos.count, antes = p
        q.haz(a); apunta(a)
        let nuevos = Array(q.sucesos[k...])
        // Capture frozen display pieces for every sentence that entered the stack.
        for s in nuevos {
            switch s {
            case .dice(let d, _): enPila[d.id] = construyeHabla(d, en: antes)
            case .salta(let d, let t):
                let h = Habla(id: nueva(), de: d.de, piezas: Lengua.piezas(d, antes), es: t, en: Lengua.english(d, antes), tono: .salta, señala: Set(d.sujetos + (d.objeto.criatura.map { [$0] } ?? [])), actúan: actúan(d), espera: q.pila.isEmpty || q.decide != 0)
                enPila[d.id] = h
                glosaDeHabla = false
                await muestra(h); if dejada { return }
            case .repite(let d, let t):
                let h = Habla(id: nueva(), de: d.de, piezas: Lengua.piezas(d, antes), es: t, en: Lengua.english(d, antes), tono: .repite, señala: Set(d.sujetos + (d.objeto.criatura.map { [$0] } ?? [])), actúan: actúan(d), espera: true)
                glosaDeHabla = false
                await muestra(h); if dejada { return }
            case .noPasa(_, let motivo):
                let en = motivo == "No pasa nada." ? "Nothing happens." : motivo.contains("demasiado fuerte") ? "Nothing happens: it’s too strong now." : "Nothing happens: the target is no longer there."
                if motivo != "No pasa nada." {
                    let h = Habla(id: nueva(), de: 0, piezas: [Pieza(motivo)], es: motivo, en: en, espera: false)
                    cronica.append(Linea(id: h.id, de: 0, es: motivo, en: en))
                    withAnimation(.snappy) { habla = h }
                    taller.di(motivo, .regla)
                    await pausa(1.1)
                } else {
                    cronica.append(Linea(id: nueva(), de: 0, es: motivo, en: en))
                }
            default: break
            }
        }
        let g = golpes(a, nuevos, q)
        // What the rival takes out of the hand.
        var quedan = q.jugadores[0].mano; let perdidas = p.decide == 1 ? p.jugadores[0].mano.filter { c in if let k = quedan.firstIndex(of: c) { quedan.remove(at: k); return false }; return true } : []
        if !perdidas.isEmpty { aviso = perdidas.map { "*Pierdes: \(carta($0).lema).* You lose “\(carta($0).en)” from your hand." }.joined(separator: " ") }
        if !g.isEmpty { await efectos.embisten(g, self) }

        var muertas: [Int: Int] = [:]
        for s in nuevos { if case .muere(let c, let de) = s { muertas[c * 2 + de, default: 0] += 1 } }
        for c in antes.mesa where antes.esCriatura(c) && q.indice(c.id) == nil {
            if let n = muertas[c.carta * 2 + c.de], n > 0 { muertas[c.carta * 2 + c.de] = n - 1; efectos.arruina(c.id, taller.pintura(carta(c.carta))) }
        }
        for s in nuevos {
            switch s {
            case .daño(.criatura(let id), let n): efectos.numero("−\(n)", .criatura(id), Color(pigmento: "rojo"))
            case .vida(let j, let n): efectos.numero(n > 0 ? "+\(n)" : "−\(-n)", .jugador(j), Color(pigmento: n > 0 ? "verde" : "rojo"))
            default: break
            }
        }
        if !a.esIr {
            for j in 0...1 {
                let extra = q.jugadores[j].lugares.count - antes.jugadores[j].lugares.count
                if extra > 0 { efectos.numero("+\(extra) \(extra == 1 ? "lugar" : "lugares")", .jugador(j), Color(pigmento: "verde")) }
            }
        }
        // A new state is called out over the creature, and stays written on it.
        for c in q.mesa { let ya = antes.indice(c.id).map { porHoy(antes.mesa[$0]) } ?? []; for x in porHoy(c) where !ya.contains(x) { efectos.numero(x, .criatura(c.id), Color(pigmento: "amarillo")) } }
        let activas = Set(q.pila.map(\.id))
        enPila = enPila.filter { activas.contains($0.key) }
        withAnimation(.spring(duration: ritmo == 0 ? 0 : 0.45, bounce: 0.2)) { p = q }
        efectos.gesticulan(q.mesa.filter { q.esCriatura($0) && antes.indice($0.id) == nil }.map(\.id))
        await efectos.vuelven(self)
        let pasa = nuevos.contains { if case .turno = $0 { return true }; return false }
        let soloPila = !q.pila.isEmpty && g.isEmpty && !nuevos.contains { if case .resuelve = $0 { return true }; return false }
        await pausa(g.isEmpty ? (soloPila ? 0.15 : pasa ? 0.25 : 0.45) : 0.9)
    }
    /// Who strikes whom, and how.
    private func golpes(_ a: Accion, _ s: [Partida.Suceso], _ q: Partida) -> [Golpe] {
        var r: [Golpe] = []
        func de(_ d: Dicha) {
            let f = cat[d.carta]
            guard d.objeto != .nada, !d.si else { return }
            if f.hace(.golpea) || f.hace(.come) { r += d.sujetos.filter { p.indice($0) != nil }.map { Golpe(quien: $0, a: d.objeto, marca: f.carta.lema == "golpear" ? .estrella : .dientes) } }
            else if f.hace(.hiere) { r.append(Golpe(quien: nil, a: d.objeto, marca: .llamas)) }
        }
        for x in s {
            switch x {
            case .resuelve(let d): de(d)
            case .repite(let d, _): de(d)
            default: break
            }
        }
        // The fight itself.
        var atacan = p.ataque, b = p.bloqueos, hayDaño = false
        for x in s { if case .ataca(let ids, _) = x { atacan = ids } else if case .bloquea(let y, _) = x { b = y } else if case .daño = x { hayDaño = true } }
        if hayDaño, !atacan.isEmpty, q.ataque.isEmpty {
            for i in atacan where p.indice(i) != nil {
                let d = b.filter { $0.a == i }
                r.append(Golpe(quien: i, a: d.first.map { .criatura($0.quien) } ?? .jugador(1 - p.activo), marca: .estrella))
            }
        }
        return r
    }

    /// Runs a question's riddle when the question resolves off the stack, and returns the player's answer.
    private func pregunta(_ d: Dicha) async -> Accion {
        guard let que = qué(d.carta) else { return .respondePregunta(carta: nil, criatura: nil) }
        let n = taller.memoria.nivelDePistas, semilla = apunte.semilla &+ UInt64(p.sucesos.count)
        let a: Acertijo? = switch que {
        case .dónde:
            (d.pide ?? p.mejorNombre(0).map { p.jugadores[0].mazo[$0] }).map {
                .dónde(cat, pide: $0, mazo: p.jugadores[0].mazo.filter { [.Lugar, .Criatura, .Objeto].contains(cat[$0].tipo) }, nivel: n, semilla: semilla)
            }
        case .qué: .qué(p, a: 1, nivel: n, semilla: semilla)
        case .quién: .quién(p, a: 1, nivel: n, semilla: semilla)
        }
        guard let a else { return .respondePregunta(carta: nil, criatura: nil) }
        for c in a.casillas { _ = taller.pintura(carta(c.carta)) }
        let frase = enPila[d.id]?.es ?? Lengua.frase(d, p)
        withAnimation(.snappy) { pregunta = Pregunta(que: que, acertijo: a, frase: frase) }
        let dice = a.pistas.map(\.es).joined(separator: " ")
        taller.di(dice, .rival)
        for x in a.pistas { cronica.append(Linea(id: nueva(), de: 1, es: x.es, en: x.en)) }
        await withCheckedContinuation { toque = $0 }
        guard !dejada, let i = pregunta?.elegida else { return .respondePregunta(carta: nil, criatura: nil) }
        taller.anota(Respuesta(carta: ["dónde", "qué", "quién"][que == .dónde ? 0 : que == .qué ? 1 : 2], clase: "comprensión", pedida: carta(a.casillas[a.buena].carta).lema, dada: carta(a.casillas[i].carta).lema, bien: i == a.buena, deMemoria: false, intento: 1, frase: dice))
        await pausa(0.4)
        await withCheckedContinuation { toque = $0 }
        withAnimation(.snappy) { pregunta = nil }
        switch que {
        case .dónde, .qué: return .respondePregunta(carta: a.casillas[i].carta, criatura: nil)
        case .quién: return .respondePregunta(carta: nil, criatura: i == a.buena ? p.criaturas(1)[i].id : nil)
        }
    }
    /// A card of the question grid.
    func destapa(_ i: Int) {
        guard let q = pregunta, q.elegida == nil, q.acertijo.casillas[i].posible else { return }
        withAnimation(.spring(duration: 0.5)) { pregunta!.elegida = i }
        sigue()
    }

    private func apunta(_ a: Accion) { apunte.acciones.append(a); if ritmo > 0 { taller.diario.apunte = apunte } }

    private func acaba(_ g: Int?) {
        let j = p.jugadores, gana = g == 0, pierde = j[gana ? 1 : 0]
        let como = pierde.vida <= 0 ? (gana ? "Tu rival se queda sin vida." : "Te quedas sin vida.") : (gana ? "Tu rival se queda sin cartas." : "Te quedas sin cartas.")
        var queda: [String: Int] = [:]; for c in j[0].mazo { queda[carta(c).clave, default: 0] += 1 }
        let robadas = apunte.mazos[0].filter { l in if let n = queda[l], n > 0 { queda[l] = n - 1; return false }; return true }
        let r = Resultado(mios: apunte.mios, suyos: apunte.suyos, nivel: apunte.nivel, gana: gana, turnos: p.turno, vida: j[0].vida, vidaRival: j[1].vida, como: como, mazo: apunte.mazos[0], mazoRival: apunte.mazos[1], robadas: robadas, dichas: dichas, draftSemilla: apunte.draftSemilla, mazoId: apunte.mazoId)
        taller.diario.apunte = nil; taller.registraPartida(r)
        withAnimation(.smooth(duration: ritmo)) { habla = nil; resultado = r }
        taller.di((gana ? "¡Ganas! " : "Pierdes. ") + como, .regla)
    }
}

extension Objetivo { var criatura: Int? { if case .criatura(let id) = self { return id }; return nil } }
extension Accion { var esIr: Bool { if case .ir = self { return true }; return false } }
