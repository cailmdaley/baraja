import Foundation

/// What choosing a form asks of the player: which word is being tried, and what decides the answer.
public struct Prueba: Hashable, Sendable {
    public enum Clase: String, Codable, Sendable { case artículo, contracción, posesivo, persona, concuerda, ser, número, pronombre, sentido }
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
    /// What to say about particular wrong forms, when the general comment wouldn't do.
    public var notas: [String: String] = [:]
}

/// One word or chunk of a sentence.
public struct Pieza: Hashable, Sendable {
    /// A place in an unfinished sentence that still needs a creature.
    public enum Falta: Sendable {
        case quién, aQuién
        /// A word whose form is still to be chosen: it stands as the dictionary has it, or as three dots.
        case forma
    }
    public var texto: String
    /// The forms a player chooses among, the right one included. Empty when there is nothing to choose.
    public var opciones: [String] = []
    public var prueba: Prueba?
    public var falta: Falta?
    /// Part of a name: what the fallen plaster takes with it when a sentence waits face up.
    public var señala = false
    public init(_ t: String, _ o: [String] = [], _ p: Prueba? = nil) { texto = t; if o.count > 1 { opciones = o; prueba = p } }
    init(sinForma t: String = "…") { texto = t; falta = .forma }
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
    /// Whether its article is "el": masculine nouns, and feminine ones that begin with a stressed a, like "el hambre".
    static func conEl(_ c: Carta) -> Bool { c.formas.first.map { $0.hasPrefix("el ") } ?? !femenino(c) }
    private static func artículo(_ c: Carta, _ m: String, _ f: String, _ clase: Prueba.Clase = .artículo) -> Pieza { Pieza(conEl(c) ? m : f, [m, f], Prueba(clase: clase, carta: c.lema, por: nombre(c), fem: !conEl(c))) }
    static func un(_ c: Carta) -> Pieza { artículo(c, "un", "una") }
    static func el(_ c: Carta) -> Pieza { artículo(c, "el", "la") }
    static func al(_ c: Carta) -> Pieza { artículo(c, "al", "a la", .contracción) }
    /// "y", or "e" before an i sound.
    static func y(_ siguiente: String) -> Pieza {
        let s = siguiente.folding(options: .diacriticInsensitive, locale: nil).lowercased()
        return Pieza((s.hasPrefix("i") || s.hasPrefix("hi")) && !["hia", "hie", "hio", "hiu", "ia", "ie", "io", "iu"].contains(where: s.hasPrefix) ? "e" : "y")
    }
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
        if d.uno { return marca((a ? [Pieza("a")] : []) + [artículo(k, "uno", "una"), Pieza("de"), Pieza(c.de == habla ? "mis" : "tus"), Pieza(nombre(k, plural: true))]) }
        var r = d.dueño ? (a ? [Pieza("a")] : []) + [Pieza(c.de == habla ? "mi" : "tu", ["mi", "tu"], Prueba(clase: .posesivo, carta: "mi", por: nombre(k), yo: c.de == habla)), n] : [a ? al(k) : el(k), n]
        if let q = d.adjetivo { r.append(adjetivo(p.cat[q].carta, de: k)) }
        return marca(r)
    }
    private static func marca(_ r: [Pieza]) -> [Pieza] { r.map { var x = $0; x.señala = true; return x } }
    /// What tells a creature apart from others of the same name: whose it is, an adjective only it has.
    /// `uno`: nothing does, and it is one of several.
    static func distingue(_ c: Cosa, _ p: Partida) -> (dueño: Bool, adjetivo: Int?, uno: Bool) {
        let iguales = p.mesa.filter { $0.id != c.id && $0.carta == c.carta }
        let suyos = Set(iguales.flatMap { $0.encima.map(\.carta) })
        let varias = iguales.contains { $0.de == c.de }
        let adj = varias ? c.encima.first { !suyos.contains($0.carta) && p.cat[$0.carta].tipo == .Adjetivo }?.carta : nil
        return (iguales.contains { $0.de != c.de }, adj, varias && adj == nil)
    }
    /// The creature a verb falls on. People and animals take "a"; a tree doesn't.
    static func complemento(_ c: Cosa, _ p: Partida, _ habla: Int) -> [Pieza] { señala(c, p, habla, a: p.cat[c.carta].carta.subtipo != "planta") }
    /// The one who is given something: always with "a", and "al otro" when giver and taker are of a kind.
    static func aOtra(_ c: Cosa, _ quienes: [Cosa], _ p: Partida, _ habla: Int) -> [Pieza] {
        guard quienes.contains(where: { $0.carta == c.carta && $0.de == c.de }) else { return señala(c, p, habla, a: true) }
        let k = p.cat[c.carta].carta, dos = p.mesa.filter { $0.carta == c.carta && $0.de == c.de }.count == 2
        return marca([dos ? al(k) : Pieza("a"), artículo(k, "otro", "otra")])
    }
    static let numeros = ["cero", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez", "once", "doce"]
    /// Several creatures together, those of a kind counted: "los dos perros", "tres de mis vecinos", "la niña".
    static func grupos(_ cs: [Cosa], _ p: Partida, _ habla: Int) -> [[Pieza]] {
        var contados = Set<Int>()
        return cs.compactMap { c in
            let g = cs.filter { $0.carta == c.carta }
            guard g.count > 1, g.count < numeros.count else { return señala(c, p, habla) }
            guard contados.insert(c.carta).inserted else { return nil }
            let k = p.cat[c.carta].carta, iguales = p.mesa.filter { $0.carta == c.carta }, mis = c.de == habla ? "mis" : "tus", fem = femenino(k)
            let nombres = Pieza(nombre(k, plural: true), [nombre(k), nombre(k, plural: true)], Prueba(clase: .número, carta: k.lema, por: nombre(k), plural: true)), n = Pieza(numeros[g.count])
            if iguales.filter({ $0.de == c.de }).count > g.count { return marca([n, Pieza("de"), Pieza(mis), nombres]) }
            return marca([iguales.count > g.count ? Pieza(mis, ["mis", "tus"], Prueba(clase: .posesivo, carta: "mi", por: nombre(k, plural: true), plural: true, yo: c.de == habla))
                : Pieza(fem ? "las" : "los", ["los", "las"], Prueba(clase: .artículo, carta: k.lema, por: nombre(k), fem: fem)), n, nombres])
        }
    }
    static func lista(_ g: [[Pieza]]) -> [Pieza] {
        g.enumerated().flatMap { i, x -> [Pieza] in
            guard i > 0 else { return x }
            guard i == g.count - 1 else { return [Pieza(",")] + x }
            return [y(x[0].texto)] + x
        }
    }

    // MARK: sentences

    public static func piezas(_ d: Dicha, _ p: Partida) -> [Pieza] {
        let f = p.cat[d.carta], c = f.carta, yo = d.de
        let sujetos = d.sujetos.compactMap(p.indice).map { p.mesa[$0] }
        var objeto: Cosa? { if case .criatura(let id) = d.objeto { return p.indice(id).map { p.mesa[$0] } }; return nil }
        // The subject, with the adjectives said along with it on the first of its creatures.
        var varios = grupos(sujetos, p, yo)
        if let s = sujetos.first { for a in d.adjetivos {
            let q = adjetivo(p.cat[a].carta, de: p.cat[s.carta].carta)
            varios[0] += (varios[0].last!.prueba?.clase == .concuerda ? [y(q.texto)] : []) + [q]
        } }
        let sujeto = lista(varios), quienes = une(sujeto, suelta: true)
        let siempre = d.siempre ? [Pieza("siempre")] : [], veces = d.dos ? [Pieza("dos"), Pieza("veces")] : []

        // "Si el caballero ataca, está muerto." (both when set as a trap and when sprung on the stack)
        if d.gramatica.contains(.si), let o = objeto, c.persona != "criatura" || c.dice != nil {
            let k = p.cat[o.carta].carta, lo = pronombre(k)
            let antes = siAtaca(o, p, yo)
            if f.tipo == .Adjetivo { return antes + (c.lema == "muerto" ? [ser(c)] : [Pieza("se"), Pieza("pone")]) + [adjetivo(c, de: k)] }
            if f.tipo == .Interjección { return antes + [Pieza("¡\(c.lema)!")] }
            if c.persona == "paciente" { return antes + [Pieza("se"), verbo(c, 2, por: une(señala(o, p, yo), suelta: true))] }
            if f.hace(.come) { return antes + sujeto + [Pieza("se"), lo, verbo(c, 2, por: quienes)] }
            return antes + [lo, verbo(c, 0)]
        }
        if let t = c.dice {
            var r: [Pieza] = []
            let palabras = (t.hasSuffix(".") ? t.dropLast() : t[...]).split(separator: " ").map(String.init)
            for (i, w) in palabras.enumerated() {
                switch w.trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "{}"))) {
                case "{s}": r += sujeto + siempre
                case "{o}":
                    if let o = objeto { r += f.hace(.presta) ? aOtra(o, sujetos, p, yo) : complemento(o, p, yo) } else { r += [Pieza("a"), Pieza("mi"), Pieza("rival")] }
                case "{n}":
                    if let o = objeto { r.append(Pieza(nombre(p.cat[o.carta].carta) + (w.hasSuffix("!") ? "!" : ""))) }
                default:
                    // The verb and the article of the card's own noun are forms to choose, here as anywhere.
                    let limpia = w.trimmingCharacters(in: .punctuationCharacters).lowercased(), sigue = i + 1 < palabras.count ? palabras[i + 1].trimmingCharacters(in: .punctuationCharacters) : ""
                    var q = Pieza(w)
                    if let k = c.formas.firstIndex(of: limpia), c.formas.count == 6 { q = verbo(c, k, por: quienes) }
                    else if limpia == "tengo" { q = conjuga(tener, 0, "tener", "have") }
                    else if limpia == "tienes" { q = Pieza("tienes?", ["tengo?", "tienes?", "tiene?"], Prueba(clase: .persona, carta: "tener", por: "tú", en: "have")) }
                    else if limpia == "ataca" { q = Pieza("ataca?", ["ataco?", "ataca?", "atacan?"], Prueba(clase: .persona, carta: "atacar", por: "quién", en: "attack")) }
                    else if sigue == nombre(c), ["un", "una"].contains(limpia) { q = un(c) } else if sigue == nombre(c), ["el", "la"].contains(limpia) { q = el(c) }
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
            return [Pieza(d.dos ? "vienen" : "viene", ["viene", "vienen"], Prueba(clase: .persona, carta: "venir", por: nombre(c, plural: d.dos), plural: d.dos, en: "come"))] + quien + (adj.count == 2 ? [adj[0], y(adj[1].texto), adj[1]] : adj)
        case .Objeto:
            if f.equipo, let o = objeto { return señala(o, p, yo) + [conjuga(tener, 2, "tener", "have", une(señala(o, p, yo), suelta: true)), un(c), Pieza(nombre(c))] }
            return [conjuga(tener, 0, "tener", "have"), un(c), Pieza(nombre(c))]
        case .Idea:
            if let o = objeto { return señala(o, p, yo) + [Pieza("tiene", ["es", "está", "tiene"], Prueba(clase: .ser, carta: c.lema, por: "tener", en: ingles(c))), Pieza(nombre(c))] }
            return [Pieza("hay"), Pieza(nombre(c))]
        case .Adjetivo:
            guard let o = objeto else { return [Pieza(c.lema)] }
            // A dog that was black and turns white: "el perro negro ahora es blanco".
            let ya = c.subtipo == "ser" && o.encima.contains { p.cat[$0.carta].carta.subtipo == "ser" }
            return señala(o, p, yo) + (ya ? [Pieza("ahora")] : []) + [ser(c), adjetivo(c, de: p.cat[o.carta].carta)]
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
                return señala(o, p, yo) + siempre + (c.lema == "dormir" && !d.siempre ? [Pieza("se")] : []) + [verbo(c, 2, por: une(señala(o, p, yo), suelta: true))] + veces
            }
            let quien = c.persona == "criatura" ? sujeto : []
            let v = verbo(c, c.persona == "criatura" ? (sujetos.count > 1 ? 5 : 2) : 0, por: quienes)
            guard let o = objeto else {
                if case .jugador = d.objeto { return quien + siempre + [Pieza("te"), v] + veces }
                return quien + siempre + [v] + veces
            }
            if d.gramatica.contains(.si) {
                return siAtaca(o, p, yo) + quien + [pronombre(p.cat[o.carta].carta), v]
            }
            return quien + siempre + [v] + complemento(o, p, yo) + veces
        case .Interjección: return [Pieza("¡\(c.lema)!")]
        default: return [Pieza(c.lema)]
        }
    }

    private static func siAtaca(_ o: Cosa, _ p: Partida, _ yo: Int) -> [Pieza] {
        [Pieza("si")] + señala(o, p, yo) + [Pieza("ataca", ["ataca", "atacan"], Prueba(clase: .persona, carta: "atacar", por: une(señala(o, p, yo), suelta: true), en: "attack")), Pieza(",")]
    }

    /// A sentence still being put together: what is missing appears as a question, and forms that will be asked for aren't given away.
    public static func borrador(_ d: Dicha, _ p: Partida) -> [Pieza] {
        let f = p.cat[d.carta], c = f.carta, yo = d.de
        func cosa(_ id: Int) -> Cosa? { p.indice(id).map { p.mesa[$0] } }
        var objeto: Cosa? { if case .criatura(let id) = d.objeto { return cosa(id) }; return nil }
        let quien = d.sujetos.isEmpty ? [Pieza(falta: .quién)] : lista(grupos(d.sujetos.compactMap(cosa), p, yo)) + (c.persona == "criatura" && f.objetivo == .nada && d.sujetos.count == 1 ? [Pieza("y"), Pieza(falta: .quién)] : [])
        let quienes = quien + d.adjetivos.map { Pieza(p.cat[$0].carta.lema) }
        let aQuien = objeto.map { complemento($0, p, yo) } ?? [Pieza(falta: .aQuién)]
        let sujetoPasivo = objeto.map { señala($0, p, yo) } ?? [Pieza(falta: .quién)]
        let siempre = d.siempre ? [Pieza("siempre")] : [], veces = d.dos ? [Pieza("dos"), Pieza("veces")] : []
        let v = Pieza(sinForma: c.lema), es = Pieza(sinForma: "…")
        let r: [Pieza]
        if d.si {
            let antes = [Pieza("si")] + sujetoPasivo + [Pieza(sinForma: "atacar"), Pieza(",")]
            r = antes + (f.conSujeto ? quienes : []) + (f.tipo == .Adjetivo ? [es, v] : f.tipo == .Interjección ? [Pieza("¡\(c.lema)!")] : [v])
        } else if let t = c.dice, t.contains("{s}") { r = quienes + siempre + [v] + (t.contains("{o}") ? aQuien : []) + veces
        } else if f.tipo == .Adjetivo { r = sujetoPasivo + [es, v]
        } else if f.tipo == .Idea || f.equipo { r = sujetoPasivo + [es, Pieza(nombre(c))]
        } else if f.tipo == .Adverbio { r = sujetoPasivo + [Pieza(c.lema), Pieza(sinForma: "atacar"), Pieza("ni"), Pieza(sinForma: "bloquear")]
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

    /// Prepends "Pero antes," when answering another sentence on the stack (except "¡No!").
    public static func respuesta(_ ps: [Pieza], esNo: Bool = false) -> [Pieza] {
        esNo ? ps : [Pieza("pero"), Pieza("antes"), Pieza(",")] + ps
    }
    /// Why a sentence fizzled when its creature left the table.
    public static func falla(_ c: Carta?) -> String {
        guard let c else { return "No pasa nada." }
        return "No pasa nada: \(el(c).texto) \(nombre(c)) ya no está."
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
    public static func frase(_ d: Dicha, _ p: Partida, enRespuesta: Bool = false) -> String {
        let ps = piezas(d, p)
        return une(enRespuesta ? respuesta(ps, esNo: p.cat[d.carta].hace(.contra)) : ps)
    }

    public static func ataca(_ ids: [Int], _ p: Partida) -> [Pieza] {
        let g = lista(grupos(ids.compactMap(p.indice).map { p.mesa[$0] }, p, p.activo))
        return g + [conjuga(atacar, ids.count > 1 ? 5 : 2, "atacar", "attack", une(g, suelta: true))]
    }
    public static func ataque(_ ids: [Int], _ p: Partida) -> String { une(ataca(ids, p)) }
    /// One sentence for each attacker that is stopped.
    public static func bloquea(_ b: [Bloqueo], _ p: Partida) -> [[Pieza]] {
        Dictionary(grouping: b, by: \.a).sorted { $0.key < $1.key }.compactMap { a, bs in
            guard let i = p.indice(a) else { return nil }
            let g = lista(grupos(bs.compactMap { p.indice($0.quien) }.map { p.mesa[$0] }, p, 1 - p.activo))
            return g + [conjuga(bloquear, bs.count > 1 ? 5 : 2, "bloquear", "block", une(g, suelta: true))] + complemento(p.mesa[i], p, 1 - p.activo)
        }
    }
    public static func bloqueo(_ b: [Bloqueo], _ p: Partida) -> String { bloquea(b, p).map { une($0) }.joined(separator: " ") }
}
