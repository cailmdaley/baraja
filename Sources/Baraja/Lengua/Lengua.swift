import Foundation

/// One word or chunk of a sentence.
public struct Pieza: Hashable, Sendable {
    public var texto: String
    /// The forms a player chooses among, the right one included. Empty when there is nothing to choose.
    public var opciones: [String] = []
    init(_ t: String, _ o: [String] = []) { texto = t; opciones = o.count > 1 ? o : [] }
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
    /// Whether its article is "el": masculine nouns, and feminine ones that begin with a stressed a, like "el hambre".
    static func conEl(_ c: Carta) -> Bool { c.formas.first.map { $0.hasPrefix("el ") } ?? !femenino(c) }
    static func un(_ c: Carta) -> Pieza { Pieza(conEl(c) ? "un" : "una", ["un", "una"]) }
    /// "y", or "e" before an i sound.
    static func y(_ siguiente: String) -> Pieza {
        let s = siguiente.folding(options: .diacriticInsensitive, locale: nil).lowercased()
        return Pieza((s.hasPrefix("i") || s.hasPrefix("hi")) && !["hia", "hie", "hio", "hiu", "ia", "ie", "io", "iu"].contains(where: s.hasPrefix) ? "e" : "y")
    }
    static func verbo(_ v: Carta, _ persona: Int) -> Pieza {
        guard v.formas.count == 6 else { return Pieza(v.lema) }
        return Pieza(v.formas[persona], [v.formas[0], v.formas[2], v.formas[5]])
    }
    static let atacar = ["ataco", "atacas", "ataca", "atacamos", "atacáis", "atacan"], bloquear = ["bloqueo", "bloqueas", "bloquea", "bloqueamos", "bloqueáis", "bloquean"]

    /// The words that point at a creature on the table: "la loba", "mi perro" when both players have one,
    /// "el perro negro" when that is what tells it apart. `a` puts "a" in front, as Spanish does before a living object.
    static func señala(_ c: Cosa, _ p: Partida, _ habla: Int, a: Bool = false) -> [Pieza] {
        let k = p.cat[c.carta].carta, fem = femenino(k), n = nombre(k), el = conEl(k)
        let iguales = p.mesa.filter { $0.id != c.id && $0.carta == c.carta }
        var adj: [Pieza] = []
        if iguales.contains(where: { $0.de == c.de }) {
            let suyos = Set(iguales.flatMap { $0.encima.map(\.carta) })
            if let q = c.encima.first(where: { !suyos.contains($0.carta) && p.cat[$0.carta].tipo == .Adjetivo }) { adj = [Pieza(concuerda(p.cat[q.carta].carta, fem), p.cat[q.carta].carta.formas)] }
            else { return (a ? [Pieza("a")] : []) + [Pieza(fem ? "una" : "uno", ["uno", "una"]), Pieza("de"), Pieza(c.de == habla ? "mis" : "tus"), Pieza(nombre(k, plural: true), [n, nombre(k, plural: true)])] }
        }
        if iguales.contains(where: { $0.de != c.de }) {
            return (a ? [Pieza("a")] : []) + [Pieza(c.de == habla ? "mi" : "tu", ["mi", "tu"]), Pieza(n)] + adj
        }
        if a { return [Pieza(el ? "al" : "a la", ["al", "a la"]), Pieza(n)] + adj }
        return [Pieza(el ? "el" : "la", ["el", "la"]), Pieza(n)] + adj
    }
    /// The creature a verb falls on. People and animals take "a"; a tree doesn't.
    static func complemento(_ c: Cosa, _ p: Partida, _ habla: Int) -> [Pieza] { señala(c, p, habla, a: p.cat[c.carta].carta.subtipo != "planta") }
    /// The one who is given something: always with "a", and "al otro" when giver and taker are of a kind.
    static func aOtra(_ c: Cosa, _ quienes: [Cosa], _ p: Partida, _ habla: Int) -> [Pieza] {
        guard quienes.contains(where: { $0.carta == c.carta && $0.de == c.de }) else { return señala(c, p, habla, a: true) }
        let fem = femenino(p.cat[c.carta].carta), dos = p.mesa.filter { $0.carta == c.carta && $0.de == c.de }.count == 2
        return dos ? [Pieza(fem ? "a la" : "al", ["al", "a la"]), Pieza(fem ? "otra" : "otro", ["otro", "otra"])] : [Pieza("a"), Pieza(fem ? "otra" : "otro", ["otro", "otra"])]
    }
    static let numeros = ["cero", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez", "once", "doce"]
    /// Several creatures together, those of a kind counted: "los dos perros", "tres de mis vecinos", "la niña".
    static func grupos(_ cs: [Cosa], _ p: Partida, _ habla: Int) -> [[Pieza]] {
        var contados = Set<Int>()
        return cs.compactMap { c in
            let g = cs.filter { $0.carta == c.carta }
            guard g.count > 1, g.count < numeros.count else { return señala(c, p, habla) }
            guard contados.insert(c.carta).inserted else { return nil }
            let k = p.cat[c.carta].carta, iguales = p.mesa.filter { $0.carta == c.carta }, mis = c.de == habla ? "mis" : "tus"
            let nombres = Pieza(nombre(k, plural: true), [nombre(k), nombre(k, plural: true)]), n = Pieza(numeros[g.count])
            if iguales.filter({ $0.de == c.de }).count > g.count { return [n, Pieza("de"), Pieza(mis), nombres] }
            return [iguales.count > g.count ? Pieza(mis, ["mis", "tus"]) : Pieza(femenino(k) ? "las" : "los", ["los", "las"]), n, nombres]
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
        let siempre = d.siempre ? [Pieza("siempre")] : [], veces = d.dos ? [Pieza("dos"), Pieza("veces")] : []

        // "Si el caballero ataca, está muerto."
        if d.si, let o = objeto, c.persona != "criatura" || c.dice != nil {
            let k = p.cat[o.carta].carta, fem = femenino(k), lo = Pieza(fem ? "la" : "lo", ["lo", "la"])
            let antes: [Pieza] = [Pieza("si")] + señala(o, p, yo) + [Pieza("ataca", ["ataca", "atacan"]), Pieza(",")]
            if f.tipo == .Adjetivo { return antes + (c.lema == "muerto" ? [Pieza("está", ["es", "está"])] : [Pieza("se"), Pieza("pone")]) + [Pieza(concuerda(c, fem), c.formas)] }
            if f.tipo == .Interjección { return antes + [Pieza("¡\(c.lema)!")] }
            if c.persona == "paciente" { return antes + [Pieza("se"), verbo(c, 2)] }
            if f.hace(.come) { return antes + lista(grupos(sujetos, p, yo)) + [Pieza("se"), lo, verbo(c, 2)] }
            return antes + [lo, verbo(c, 0)]
        }
        if let t = c.dice {
            var r: [Pieza] = []
            for w in (t.hasSuffix(".") ? t.dropLast() : t[...]).split(separator: " ") {
                switch w.trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "{}"))) {
                case "{s}": r += lista(grupos(sujetos, p, yo))
                case "{o}":
                    if let o = objeto { r += f.hace(.presta) ? aOtra(o, sujetos, p, yo) : complemento(o, p, yo) } else { r += [Pieza("a"), Pieza("mi"), Pieza("rival")] }
                case "{n}":
                    if let o = objeto { r.append(Pieza(nombre(p.cat[o.carta].carta) + (w.hasSuffix("!") ? "!" : ""))) }
                default: r.append(Pieza(String(w)))
                }
            }
            if d.siempre, let q = r.first {
                // "Siempre leo un libro", but "la loba siempre se come al perro".
                if t.hasPrefix("{s}") { r.insert(Pieza("siempre"), at: lista(grupos(sujetos, p, yo)).count) } else { r[0] = Pieza(q.texto.lowercased()); r.insert(Pieza("siempre"), at: 0) }
            }
            return r + veces
        }
        switch f.tipo {
        case .Criatura:
            let adj = d.adjetivos.map { Pieza(concuerda(p.cat[$0].carta, femenino(c), d.dos), p.cat[$0].carta.formas) }
            let quien = d.dos ? [Pieza("dos"), Pieza(nombre(c, plural: true), [nombre(c), nombre(c, plural: true)])] : [un(c), Pieza(nombre(c))]
            return [Pieza(d.dos ? "vienen" : "viene", ["viene", "vienen"])] + quien + (adj.count == 2 ? [adj[0], y(adj[1].texto), adj[1]] : adj)
        case .Objeto:
            if f.equipo, let o = objeto { return señala(o, p, yo) + [Pieza("tiene", ["tengo", "tiene", "tienen"]), un(c), Pieza(nombre(c))] }
            return [Pieza("tengo"), un(c), Pieza(nombre(c))]
        case .Idea:
            if let o = objeto { return señala(o, p, yo) + [Pieza("tiene", ["es", "está", "tiene"]), Pieza(nombre(c))] }
            return [Pieza("hay"), Pieza(nombre(c))]
        case .Adjetivo:
            guard let o = objeto else { return [Pieza(c.lema)] }
            // A dog that was black and turns white: "el perro negro ahora es blanco".
            let ya = c.subtipo == "ser" && o.encima.contains { p.cat[$0.carta].carta.subtipo == "ser" }
            return señala(o, p, yo) + (ya ? [Pieza("ahora")] : []) + [Pieza(c.subtipo == "ser" ? "es" : "está", ["es", "está"]), Pieza(concuerda(c, femenino(p.cat[o.carta].carta)), c.formas)]
        case .Adverbio:
            guard let o = objeto else { return [Pieza(c.lema)] }
            return señala(o, p, yo) + [Pieza(c.lema), Pieza("ataca", ["ataco", "ataca", "atacan"]), Pieza("ni"), Pieza("bloquea")]
        case .Pregunta:
            let l = (d.pide ?? p.mejorNombre(yo).map { p.jugadores[yo].mazo[$0] }).map { p.cat[$0].carta }
            return [Pieza("¿dónde"), Pieza("está", ["es", "está"])] + (l.map { [Pieza(conEl($0) ? "el" : "la", ["el", "la"]), Pieza(nombre($0) + "?")] } ?? [Pieza("todo?")])
        case .Verbo:
            guard c.persona == "criatura" || c.persona == "paciente" || objeto != nil else { return siempre + [verbo(c, 0)] + veces }
            if c.persona == "paciente" {
                guard let o = objeto else { return [verbo(c, 2)] }
                return señala(o, p, yo) + siempre + (c.lema == "dormir" && !d.siempre ? [Pieza("se")] : []) + [verbo(c, 2)] + veces
            }
            var quienes = grupos(sujetos, p, yo)
            if let s = sujetos.first { let fem = femenino(p.cat[s.carta].carta); for a in d.adjetivos { let q = Pieza(concuerda(p.cat[a].carta, fem), p.cat[a].carta.formas); quienes[0] += (p.cat.fichas.contains { $0.tipo == .Adjetivo && $0.carta.formas.contains(quienes[0].last!.texto) } ? [y(q.texto)] : []) + [q] } }
            let quien = c.persona == "criatura" ? lista(quienes) : []
            let v = verbo(c, c.persona == "criatura" ? (sujetos.count > 1 ? 5 : 2) : 0)
            guard let o = objeto else {
                if case .jugador = d.objeto { return quien + siempre + [Pieza("te"), v] + veces }
                return quien + siempre + [v] + veces
            }
            if d.si {
                let fem = femenino(p.cat[o.carta].carta)
                return [Pieza("si")] + señala(o, p, yo) + [Pieza("ataca", ["ataca", "atacan"]), Pieza(",")] + quien + [Pieza(fem ? "la" : "lo", ["lo", "la"]), v]
            }
            return quien + siempre + [v] + complemento(o, p, yo) + veces
        case .Interjección: return [Pieza("¡\(c.lema)!")]
        default: return [Pieza(c.lema)]
        }
    }

    /// Going to a place: "Voy al mar."
    public static func voy(_ c: Carta) -> String { "Voy \(conEl(c) ? "al" : "a la") \(nombre(c))." }

    public static func une(_ p: [Pieza]) -> String {
        var s = ""
        for x in p { s += (s.isEmpty || x.texto == "," ? "" : " ") + x.texto }
        // The first letter is a capital, even after an opening mark.
        if let i = s.firstIndex(where: \.isLetter) { s.replaceSubrange(i...i, with: s[i].uppercased()) }
        return s.last.map { "?!.".contains($0) } == true ? s : s + "."
    }
    public static func frase(_ d: Dicha, _ p: Partida) -> String { une(piezas(d, p)) }

    public static func ataque(_ ids: [Int], _ p: Partida) -> String {
        let g = ids.compactMap(p.indice).map { p.mesa[$0] }
        return une(lista(grupos(g, p, p.activo)) + [Pieza(atacar[g.count > 1 ? 5 : 2])])
    }
    public static func bloqueo(_ b: [Bloqueo], _ p: Partida) -> String {
        let porAtacante = Dictionary(grouping: b, by: \.a).sorted { $0.key < $1.key }
        return porAtacante.compactMap { a, bs -> String? in
            guard let i = p.indice(a) else { return nil }
            let g = bs.compactMap { p.indice($0.quien) }.map { p.mesa[$0] }
            return une(lista(grupos(g, p, 1 - p.activo)) + [Pieza(bloquear[g.count > 1 ? 5 : 2])] + complemento(p.mesa[i], p, 1 - p.activo))
        }.joined(separator: " ")
    }
}
