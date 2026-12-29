import Foundation

/// What choosing a form asks of the player: which word is being tried, and what decides the answer.
public struct Prueba: Hashable, Sendable {
    public enum Clase: String, Codable, Sendable { case artículo, contracción, posesivo, persona, concuerda, ser, número, pronombre }
    public var clase: Clase
    /// The word whose memory the answer feeds: a card's lemma, or one of the few verbs that have no card.
    public var carta: String
    /// The noun, or the subject, that the form has to agree with.
    public var por = ""
    public var fem = false, plural = false
    /// The speaker is the one who does it.
    public var yo = false
    /// What a verb means, without "to": "bite".
    public var en = ""
}

/// One word or chunk of a sentence.
public struct Pieza: Hashable, Sendable {
    /// A place in an unfinished sentence that still needs a creature.
    public enum Falta: Sendable { case quién, aQuién }
    public var texto: String
    /// The forms a player chooses among, the right one included. Empty when there is nothing to choose.
    public var opciones: [String] = []
    public var prueba: Prueba?
    public var falta: Falta?
    /// Part of a name: what the fallen plaster takes with it when a sentence waits face up.
    public var señala = false
    init(_ t: String, _ o: [String] = [], _ p: Prueba? = nil) { texto = t; if o.count > 1 { opciones = o; prueba = p } }
    init(falta: Falta) { texto = falta == .quién ? "¿quién?" : "¿a quién?"; self.falta = falta }
}

/// Turns plays into Spanish. Only the words on the cards and a few small ones between them are needed,
/// so the grammar is exact and no language model is involved.
public enum Lengua {
    // MARK: words

    static func femenino(_ c: Carta) -> Bool { c.genero == "f" }
    /// The bare noun, without its article.
    static func nombre(_ c: Carta, plural: Bool = false) -> String {
        let f = c.formas.count > 1 && plural ? c.formas[1] : c.formas.first ?? c.lema
        return f.split(separator: " ").last.map(String.init) ?? c.lema
    }
    /// The form of an adjective that agrees. Adjectives list two forms (azul, azules) or four (negro, negra, negros, negras).
    static func concuerda(_ a: Carta, _ fem: Bool, _ plural: Bool = false) -> String {
        a.formas.count >= 4 ? a.formas[(plural ? 2 : 0) + (fem ? 1 : 0)] : a.formas.count == 2 ? a.formas[plural ? 1 : 0] : a.lema
    }
    /// What is on a creature, as it is said of it: "negra", "hambre".
    public static func dicho(_ a: Carta, de c: Carta) -> String { a.tipo == "Adjetivo" ? concuerda(a, femenino(c)) : nombre(a) }
    static func un(_ c: Carta) -> Pieza { Pieza(femenino(c) ? "una" : "un", ["un", "una"], Prueba(clase: .artículo, carta: c.lema, por: nombre(c), fem: femenino(c))) }
    static func el(_ c: Carta) -> Pieza { Pieza(femenino(c) ? "la" : "el", ["el", "la"], Prueba(clase: .artículo, carta: c.lema, por: nombre(c), fem: femenino(c))) }
    static func al(_ c: Carta) -> Pieza { Pieza(femenino(c) ? "a la" : "al", ["al", "a la"], Prueba(clase: .contracción, carta: c.lema, por: nombre(c), fem: femenino(c))) }
    static func pronombre(_ c: Carta) -> Pieza { Pieza(femenino(c) ? "la" : "lo", ["lo", "la"], Prueba(clase: .pronombre, carta: c.lema, por: nombre(c), fem: femenino(c))) }
    static func adjetivo(_ a: Carta, de c: Carta, plural: Bool = false) -> Pieza {
        Pieza(concuerda(a, femenino(c), plural), a.formas, Prueba(clase: .concuerda, carta: a.lema, por: nombre(c, plural: plural), fem: femenino(c), plural: plural))
    }
    /// "es" for what a creature is from now on, "está" for how it is today.
    static func ser(_ a: Carta) -> Pieza { a.subtipo == "ser" ? Pieza("es", ["es", "está"], Prueba(clase: .ser, carta: a.lema, en: ingles(a))) : Pieza("está", ["es", "está"], Prueba(clase: .ser, carta: a.lema, en: ingles(a))) }
    /// A verb in the first person, the third, or the third plural, for the subject `por`.
    static func verbo(_ v: Carta, _ persona: Int, por: String = "") -> Pieza {
        guard v.formas.count == 6 else { return Pieza(v.lema) }
        return conjuga(v.formas, persona, v.lema, ingles(v), por)
    }
    static func conjuga(_ f: [String], _ persona: Int, _ lema: String, _ en: String, _ por: String = "") -> Pieza {
        Pieza(f[persona], [f[0], f[2], f[5]], Prueba(clase: .persona, carta: lema, por: por, plural: persona == 5, yo: persona == 0, en: en))
    }
    static let tener = ["tengo", "tienes", "tiene", "tenemos", "tenéis", "tienen"], venir = ["vengo", "vienes", "viene", "venimos", "venís", "vienen"], coger = ["cojo", "coges", "coge", "cogemos", "cogéis", "cogen"]
    static let atacar = ["ataco", "atacas", "ataca", "atacamos", "atacáis", "atacan"], bloquear = ["bloqueo", "bloqueas", "bloquea", "bloqueamos", "bloqueáis", "bloquean"]

    /// The words that point at a creature on the table: "la loba", "mi perro" when both players have one,
    /// "el perro negro" when that is what tells it apart. `a` puts "a" in front, as Spanish does before a living object.
    static func señala(_ c: Cosa, _ p: Partida, _ habla: Int, a: Bool = false) -> [Pieza] {
        let k = p.cat[c.carta].carta, n = Pieza(nombre(k)), d = distingue(c, p)
        var r = d.dueño ? (a ? [Pieza("a")] : []) + [Pieza(c.de == habla ? "mi" : "tu", ["mi", "tu"], Prueba(clase: .posesivo, carta: "mi", por: nombre(k), yo: c.de == habla)), n] : [a ? al(k) : el(k), n]
        if let q = d.adjetivo { r.append(adjetivo(p.cat[q].carta, de: k)) }
        for i in r.indices { r[i].señala = true }
        return r
    }
    /// What tells a creature apart from others of the same name: whose it is, an adjective only it has.
    static func distingue(_ c: Cosa, _ p: Partida) -> (dueño: Bool, adjetivo: Int?) {
        let iguales = p.mesa.filter { $0.id != c.id && $0.carta == c.carta }
        let suyos = Set(iguales.flatMap { $0.encima.map(\.carta) })
        let adj = iguales.contains { $0.de == c.de } ? c.encima.first { !suyos.contains($0.carta) && p.cat[$0.carta].tipo == .Adjetivo }?.carta : nil
        return (iguales.contains { $0.de != c.de }, adj)
    }
    static func lista(_ g: [[Pieza]]) -> [Pieza] {
        g.enumerated().flatMap { i, x -> [Pieza] in
            guard i > 0 else { return x }
            guard i == g.count - 1 else { return [Pieza(",")] + x }
            let s = x.map(\.texto).joined().lowercased()
            return [Pieza(s.hasPrefix("i") || (s.hasPrefix("hi") && !s.hasPrefix("hie")) ? "e" : "y")] + x
        }
    }

    // MARK: sentences

    public static func piezas(_ d: Dicha, _ p: Partida) -> [Pieza] {
        let f = p.cat[d.carta], c = f.carta, yo = d.de
        let sujetos = d.sujetos.compactMap(p.indice).map { p.mesa[$0] }
        var objeto: Cosa? { if case .criatura(let id) = d.objeto { return p.indice(id).map { p.mesa[$0] } }; return nil }
        // The subject, with the adjectives said along with it on the first of its creatures.
        var grupos = sujetos.map { señala($0, p, yo) }
        if let s = sujetos.first { grupos[0] += d.adjetivos.map { adjetivo(p.cat[$0].carta, de: p.cat[s.carta].carta) } }
        let sujeto = lista(grupos), quienes = une(sujeto, suelta: true)
        let siempre = d.siempre ? [Pieza("siempre")] : [], veces = d.dos ? [Pieza("dos"), Pieza("veces")] : []

        // "Si el caballero ataca, está muerto."
        if d.si, let o = objeto, c.persona != "criatura" || c.dice != nil {
            let k = p.cat[o.carta].carta, lo = pronombre(k)
            let antes = siAtaca(o, p, yo)
            if f.tipo == .Adjetivo { return antes + [ser(c), adjetivo(c, de: k)] }
            if f.tipo == .Interjección { return antes + [Pieza("¡\(c.lema)!")] }
            if c.persona == "paciente" { return antes + [Pieza("se"), verbo(c, 2, por: une(señala(o, p, yo), suelta: true))] }
            if f.hace(.come) { return antes + sujeto + [Pieza("se"), lo, verbo(c, 2, por: quienes)] }
            return antes + [lo, verbo(c, 0)]
        }
        if let t = c.dice {
            var r: [Pieza] = []
            let palabras = t.split(separator: " ").map(String.init)
            for (i, w) in palabras.enumerated() {
                switch w.trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "{}"))) {
                case "{s}": r += sujeto + siempre
                case "{o}":
                    if let o = objeto { r += señala(o, p, yo, a: true) } else { r += [Pieza("a"), Pieza("mi"), Pieza("rival")] }
                case "{n}":
                    if let o = objeto { r.append(Pieza(nombre(p.cat[o.carta].carta) + (w.hasSuffix("!") ? "!" : ""))) }
                default:
                    // The verb and the article of the card's own noun are forms to choose, here as anywhere.
                    let limpia = w.trimmingCharacters(in: .punctuationCharacters).lowercased(), sigue = i + 1 < palabras.count ? palabras[i + 1].trimmingCharacters(in: .punctuationCharacters) : ""
                    let punto = w.hasSuffix(".") ? "." : ""
                    var q = Pieza(w)
                    if let k = c.formas.firstIndex(of: limpia), c.formas.count == 6 { q = verbo(c, k, por: quienes) }
                    else if limpia == "tengo" { q = conjuga(tener, 0, "tener", "have") }
                    else if sigue == nombre(c), ["un", "una"].contains(limpia) { q = un(c) } else if sigue == nombre(c), ["el", "la"].contains(limpia) { q = el(c) }
                    if !punto.isEmpty, !q.texto.hasSuffix(".") { q.texto += "."; q.opciones = q.opciones.map { $0 + "." } }
                    r.append(q)
                }
            }
            if d.siempre, !t.contains("{s}"), let q = r.first { r[0] = Pieza(q.texto.lowercased()); r.insert(Pieza("siempre"), at: 0) }
            return r + veces
        }
        switch f.tipo {
        case .Criatura:
            let adj = d.adjetivos.map { adjetivo(p.cat[$0].carta, de: c, plural: d.dos) }
            let quien = d.dos ? [Pieza("dos"), Pieza(nombre(c, plural: true), [nombre(c), nombre(c, plural: true)], Prueba(clase: .número, carta: c.lema, por: nombre(c), plural: true))] : [un(c), Pieza(nombre(c))]
            return [Pieza(d.dos ? "vienen" : "viene", ["viene", "vienen"], Prueba(clase: .persona, carta: "venir", por: d.dos ? "dos " + nombre(c, plural: true) : (femenino(c) ? "una " : "un ") + nombre(c), plural: d.dos, en: "come"))] + quien + (adj.count == 2 ? [adj[0], Pieza("y"), adj[1]] : adj)
        case .Objeto:
            if f.equipo, let o = objeto { return señala(o, p, yo) + [conjuga(tener, 2, "tener", "have", une(señala(o, p, yo), suelta: true)), un(c), Pieza(nombre(c))] }
            return [conjuga(tener, 0, "tener", "have"), un(c), Pieza(nombre(c))]
        case .Idea:
            if let o = objeto { return señala(o, p, yo) + [Pieza("tiene", ["es", "está", "tiene"], Prueba(clase: .ser, carta: c.lema, por: "tener", en: ingles(c))), Pieza(nombre(c))] }
            return [Pieza("hay"), Pieza(nombre(c))]
        case .Adjetivo:
            guard let o = objeto else { return [Pieza(c.lema)] }
            return señala(o, p, yo) + [ser(c), adjetivo(c, de: p.cat[o.carta].carta)]
        case .Adverbio:
            guard let o = objeto else { return [Pieza(c.lema)] }
            return señala(o, p, yo) + [Pieza(c.lema), conjuga(atacar, 2, "atacar", "attack", une(señala(o, p, yo), suelta: true)), Pieza("ni"), Pieza("bloquea")]
        case .Pregunta:
            let l = (d.pide ?? p.mejorNombre(yo).map { p.jugadores[yo].mazo[$0] }).map { p.cat[$0].carta }
            return [Pieza("¿dónde"), Pieza("está", ["es", "está"], Prueba(clase: .ser, carta: "dónde", por: "dónde"))] + (l.map { [el($0), Pieza(nombre($0) + "?")] } ?? [Pieza("todo?")])
        case .Verbo:
            guard c.persona == "criatura" || c.persona == "paciente" || objeto != nil else { return siempre + [verbo(c, 0)] + veces }
            if c.persona == "paciente" {
                guard let o = objeto else { return [verbo(c, 2)] }
                return señala(o, p, yo) + siempre + [verbo(c, 2, por: une(señala(o, p, yo), suelta: true))] + veces
            }
            let quien = c.persona == "criatura" ? sujeto : []
            let v = verbo(c, c.persona == "criatura" ? (sujetos.count > 1 ? 5 : 2) : 0, por: quienes)
            guard let o = objeto else {
                if case .jugador = d.objeto { return quien + [Pieza("te")] + siempre + [v] + veces }
                return quien + siempre + [v] + veces
            }
            if d.si {
                return siAtaca(o, p, yo) + quien + [pronombre(p.cat[o.carta].carta), v]
            }
            return quien + siempre + [v] + señala(o, p, yo, a: true) + veces
        case .Interjección: return [Pieza("¡\(c.lema)!")]
        default: return [Pieza(c.lema)]
        }
    }

    private static func siAtaca(_ o: Cosa, _ p: Partida, _ yo: Int) -> [Pieza] {
        [Pieza("si")] + señala(o, p, yo) + [Pieza("ataca", ["ataca", "atacan"], Prueba(clase: .persona, carta: "atacar", por: une(señala(o, p, yo), suelta: true), en: "attack")), Pieza(",")]
    }

    /// A sentence still being put together: what is missing appears as a question, and no forms are asked for yet.
    public static func borrador(_ d: Dicha, _ p: Partida) -> [Pieza] {
        let f = p.cat[d.carta], c = f.carta, yo = d.de
        func cosa(_ id: Int) -> Cosa? { p.indice(id).map { p.mesa[$0] } }
        var objeto: Cosa? { if case .criatura(let id) = d.objeto { return cosa(id) }; return nil }
        let quien = d.sujetos.isEmpty ? [Pieza(falta: .quién)] : lista(d.sujetos.compactMap(cosa).map { señala($0, p, yo) }) + (c.persona == "criatura" && f.objetivo == .nada && d.sujetos.count == 1 ? [Pieza("y"), Pieza(falta: .quién)] : [])
        let quienes = quien + d.adjetivos.map { Pieza(p.cat[$0].carta.lema) }
        let aQuien = objeto.map { señala($0, p, yo, a: true) } ?? [Pieza(falta: .aQuién)]
        let sujetoPasivo = objeto.map { señala($0, p, yo) } ?? [Pieza(falta: .quién)]
        let siempre = d.siempre ? [Pieza("siempre")] : [], veces = d.dos ? [Pieza("dos"), Pieza("veces")] : []
        let v = c.formas.count == 6 ? Pieza(c.formas[c.persona == "criatura" ? (d.sujetos.count > 1 || f.objetivo == .nada ? 5 : 2) : c.persona == "paciente" ? 2 : 0]) : Pieza(c.lema)
        let r: [Pieza]
        if d.si {
            let antes = [Pieza("si")] + sujetoPasivo + [Pieza("ataca"), Pieza(",")]
            r = antes + (f.conSujeto ? quienes : []) + (f.tipo == .Adjetivo ? [Pieza("está"), Pieza(c.lema)] : f.tipo == .Interjección ? [Pieza("¡\(c.lema)!")] : c.persona == "paciente" ? [Pieza("se"), v] : [Pieza("…"), v])
        } else if let t = c.dice, t.contains("{s}") {
            r = t.split(separator: " ").flatMap { $0 == "{s}" ? quienes : $0 == "{o}" ? aQuien : [Pieza(String($0))] }
        } else if f.tipo == .Adjetivo { r = sujetoPasivo + [Pieza(c.subtipo == "ser" ? "es" : "está"), Pieza(c.lema)]
        } else if f.tipo == .Idea || f.equipo { r = sujetoPasivo + [Pieza("tiene")] + (f.equipo ? [un(c)] : []) + [Pieza(nombre(c))]
        } else if f.tipo == .Adverbio { r = sujetoPasivo + [Pieza(c.lema), Pieza("ataca"), Pieza("ni"), Pieza("bloquea")]
        } else if f.tipo == .Verbo {
            r = c.persona == "paciente" ? sujetoPasivo + siempre + [v] + veces : (f.conSujeto ? quienes : []) + siempre + [v] + (f.objetivo == .nada ? [] : aQuien) + veces
        } else { r = piezas(d, p) }
        return r.map { var x = $0; x.opciones = []; x.prueba = nil; return x }
    }

    /// Going to a place: "Voy al mar."
    public static func ir(_ c: Carta) -> [Pieza] { [Pieza("voy"), al(c), Pieza(nombre(c))] }
    public static func voy(_ c: Carta) -> String { une(ir(c)) }
    /// Picking up an object from the table: "El perro coge la espada."
    public static func coge(_ criatura: Int, _ objeto: Int, _ p: Partida) -> [Pieza] {
        let s = señala(p.mesa[p.indice(criatura)!], p, p.activo), o = p.cat[p.mesa[p.indice(objeto)!].carta].carta
        return s + [conjuga(coger, 2, "coger", "pick up", une(s, suelta: true)), el(o), Pieza(nombre(o))]
    }

    /// Joins pieces into a sentence, or into a loose fragment without capital or full stop.
    public static func une(_ p: [Pieza], suelta: Bool = false) -> String {
        var s = ""
        for x in p { s += (s.isEmpty || x.texto == "," ? "" : " ") + x.texto }
        if suelta { return s }
        // The first letter is a capital, even after an opening mark.
        if let i = s.firstIndex(where: \.isLetter) { s.replaceSubrange(i...i, with: s[i].uppercased()) }
        return s.last.map { "?!.".contains($0) } == true ? s : s + "."
    }
    public static func frase(_ d: Dicha, _ p: Partida) -> String { une(piezas(d, p)) }

    public static func ataca(_ ids: [Int], _ p: Partida) -> [Pieza] {
        let g = lista(ids.compactMap(p.indice).map { señala(p.mesa[$0], p, p.activo) })
        return g + [conjuga(atacar, ids.count > 1 ? 5 : 2, "atacar", "attack", une(g, suelta: true))]
    }
    public static func ataque(_ ids: [Int], _ p: Partida) -> String { une(ataca(ids, p)) }
    /// One sentence for each attacker that is stopped.
    public static func bloquea(_ b: [Bloqueo], _ p: Partida) -> [[Pieza]] {
        Dictionary(grouping: b, by: \.a).sorted { $0.key < $1.key }.compactMap { a, bs in
            guard let i = p.indice(a) else { return nil }
            let g = lista(bs.compactMap { p.indice($0.quien) }.map { señala(p.mesa[$0], p, 1 - p.activo) })
            return g + [conjuga(bloquear, bs.count > 1 ? 5 : 2, "bloquear", "block", une(g, suelta: true))] + señala(p.mesa[i], p, 1 - p.activo, a: true)
        }
    }
    public static func bloqueo(_ b: [Bloqueo], _ p: Partida) -> String { bloquea(b, p).map { une($0) }.joined(separator: " ") }
}
