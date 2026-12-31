import Foundation

/// The same plays in English, for whoever taps a sentence to see what it means.
extension Lengua {
    // MARK: words

    /// One meaning, without "to": "knight" for "knight, gentleman", "bite" for "to bite".
    static func ingles(_ c: Carta) -> String {
        let s = c.en.split(whereSeparator: { ",;".contains($0) }).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? c.en
        return s.hasPrefix("to ") ? String(s.dropFirst(3)) : s
    }
    private static let plurales = ["man": "men", "woman": "women", "thief": "thieves", "she-wolf": "she-wolves", "fish": "fish", "baby": "babies", "volcano": "volcanoes"]
    static func plural(_ s: String) -> String { plurales[s] ?? (s.hasSuffix("ch") || s.hasSuffix("s") ? s + "es" : s + "s") }
    static func a(_ s: String) -> String {
        let low = s.folding(options: .diacriticInsensitive, locale: nil).lowercased()
        return ("aeiou".contains(low.first ?? "x") ? "an " : "a ") + s
    }
    /// People and spirits are "he" and "she"; animals and trees are "it".
    private static func caso(_ c: Carta) -> (sujeto: String, objeto: String, suyo: String) {
        guard c.subtipo == "persona" || c.subtipo == "espíritu", c.lema != "criatura" else { return ("it", "it", "its") }
        return femenino(c) ? ("she", "her", "her") : ("he", "him", "his")
    }
    private static func the(_ c: Cosa, _ p: Partida, _ habla: Int, con: [String] = []) -> String {
        let d = distingue(c, p), adj = (d.adjetivo.map { [ingles(p.cat[$0].carta)] } ?? []) + con
        if d.uno { return "one of \(c.de == habla ? "my" : "your") \(plural(ingles(p.cat[c.carta].carta)))" + (con.isEmpty ? "" : ", the \(con.joined(separator: " and ")) one,") }
        return (d.dueño ? (c.de == habla ? "my " : "your ") : "the ") + (adj.isEmpty ? "" : adj.joined(separator: " and ") + " ") + ingles(p.cat[c.carta].carta)
    }
    /// Several together, those of a kind counted, as in `grupos`.
    private static func them(_ cs: [Cosa], _ p: Partida, _ habla: Int) -> [String] {
        let numbers = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
        var contados = Set<Int>()
        return cs.compactMap { c in
            let n = cs.filter { $0.carta == c.carta }.count
            guard n > 1, n < numbers.count else { return the(c, p, habla) }
            guard contados.insert(c.carta).inserted else { return nil }
            let iguales = p.mesa.filter { $0.carta == c.carta }, my = c.de == habla ? "my" : "your", s = plural(ingles(p.cat[c.carta].carta))
            if iguales.filter({ $0.de == c.de }).count > n { return "\(numbers[n]) of \(my) \(s)" }
            return "\(iguales.count > n ? my : "the") \(numbers[n]) \(s)"
        }
    }
    static func quienesEn(_ cs: [Cosa], _ p: Partida, _ habla: Int) -> String { y(them(cs, p, habla)) }
    private static func y(_ g: [String]) -> String { g.count < 2 ? g.first ?? "" : g.dropLast().joined(separator: ", ") + " and " + g.last! }
    private static func oración(_ s: String) -> String {
        var s = s
        if let i = s.firstIndex(where: \.isLetter) { s.replaceSubrange(i...i, with: s[i].uppercased()) }
        return s.last.map { "?!.".contains($0) } == true ? s : s + "."
    }

    /// Sentences with a pattern of their own: {s} the subject, {o} the object, {n} its bare name, {su} the subject's possessive.
    static let dichos = [
        "adiós": "goodbye, {n}!", "campana": "the bell rings", "comer": "{s} {siempre}eats {o}", "corona": "I have the crown", "dar": "{s} gives {o} {su} strength",
        "dinero": "I have money", "espejo": "the mirror copies {o}", "huevo": "there’s an egg", "leer": "I {siempre}read a book", "llamar": "I {siempre}call the neighbors",
        "llave": "the key opens a door", "lluvia": "it {siempre}rains", "milagro": "a miracle!", "no": "no!", "qué": "what do you have?", "quién": "who attacks?", "pan": "I eat bread", "robar": "I {siempre}steal a card from you",
        "siesta": "it’s nap time", "tormenta": "there’s a storm",
    ]

    // MARK: sentences

    /// With `tapada`, only what a worn sentence still shows: no names, and pronouns for all their Spanish ones could mean.
    public static func english(_ d: Dicha, _ p: Partida, tapada: Bool = false) -> String {
        let f = p.cat[d.carta], c = f.carta, yo = d.de, v = ingles(c)
        func the(_ c: Cosa, _ p: Partida, _ yo: Int) -> String { tapada ? "…" : Self.the(c, p, yo) }
        func caso(_ c: Carta) -> (sujeto: String, objeto: String, suyo: String) { !tapada ? Self.caso(c) : femenino(c) ? ("she (or it)", "her (or it)", "her") : ("he (or it)", "him (or it)", "his") }
        func cosa(_ id: Int) -> Cosa? { p.indice(id).map { p.mesa[$0] } }
        var o: Cosa? { if case .criatura(let id) = d.objeto { return cosa(id) }; return nil }
        let sujetos = d.sujetos.compactMap(cosa), adj = d.adjetivos.map { ingles(p.cat[$0].carta) }
        var grupos = tapada ? sujetos.prefix(1).map { _ in "…" } : them(sujetos, p, yo)
        if !adj.isEmpty, !tapada, let s = sujetos.first { grupos[0] = Self.the(s, p, yo, con: adj) }
        let s = y(grupos), siempre = d.siempre ? "always " : "", veces = d.dos ? " twice" : ""
        let verbo = v + (sujetos.count > 1 ? "" : "s")

        if d.gramatica.contains(.si), let o {
            let k = caso(p.cat[o.carta].carta), antes = "if \(the(o, p, yo)) attacks, "
            if f.tipo == .Adjetivo { return oración(antes + "\(k.sujeto) \(c.lema == "muerto" ? "is" : "gets") \(v)") }
            if f.tipo == .Interjección { return oración(antes + v + "!") }
            if c.persona == "paciente" { return oración(antes + (c.lema == "dormir" ? "\(k.sujeto) falls asleep" : "\(k.sujeto) \(v)s")) }
            return oración(antes + (f.conSujeto ? "\(s) \(verbo) \(k.objeto)" : "I \(v) \(k.objeto)"))
        }
        if let t = dichos[c.lema] {
            // Giver and taker of a kind: "one of my dogs gives the other his strength".
            let otra = f.hace(.presta) && sujetos.contains { $0.carta == o?.carta && $0.de == o?.de }
            return oración(t.replacingOccurrences(of: "{o}", with: otra ? "the other" : "{o}").replacingOccurrences(of: "{s}", with: s).replacingOccurrences(of: "{siempre}", with: siempre)
                .replacingOccurrences(of: "{o}", with: o.map { the($0, p, yo) } ?? "").replacingOccurrences(of: "{n}", with: o.map { ingles(p.cat[$0.carta].carta) } ?? "")
                .replacingOccurrences(of: "{su}", with: sujetos.first.map { caso(p.cat[$0.carta].carta).suyo } ?? "") + veces)
        }
        switch f.tipo {
        case .Criatura:
            let n = (adj.isEmpty ? "" : adj.joined(separator: " and ") + " ") + (d.dos ? plural(v) : v)
            return oración(d.dos ? "two \(n) come" : "\(a(n)) comes")
        case .Objeto: return oración((f.equipo ? o : nil).map { "\(the($0, p, yo)) has \(a(v))" } ?? "I have \(a(v))")
        case .Idea: return oración(o.map { "\(the($0, p, yo)) is hungry" } ?? "there’s \(a(v))")
        case .Adjetivo: return oración(o.map { x in "\(the(x, p, yo)) is \(c.subtipo == "ser" && x.encima.contains { p.cat[$0.carta].carta.subtipo == "ser" } ? "now " : "")\(v)" } ?? v)
        case .Adverbio: return oración(o.map { "\(the($0, p, yo)) never attacks or blocks" } ?? v)
        case .Pregunta: return "Where is " + ((d.pide ?? p.mejorNombre(yo).map { p.jugadores[yo].mazo[$0] }).map { "the " + ingles(p.cat[$0].carta) } ?? "everything") + "?"
        case .Verbo:
            if c.lema == "dormir", !d.siempre, let o { return oración("\(the(o, p, yo)) falls asleep\(veces)") }
            if c.persona == "paciente", let o { return oración("\(the(o, p, yo)) \(siempre)\(v)s\(veces)") }
            return oración((f.conSujeto ? "\(s) \(siempre)\(verbo)" : "I \(siempre)\(v)") + (o.map { " " + the($0, p, yo) } ?? "") + veces)
        case .Interjección: return oración(v + "!")
        default: return oración(v)
        }
    }
    public static func englishRespuesta(_ s: String, esNo: Bool = false) -> String {
        guard !esNo, !s.isEmpty else { return s }
        let baja = s.hasPrefix("I ") || s.hasPrefix("I’") ? s : s.prefix(1).lowercased() + s.dropFirst()
        return "Before that, " + baja
    }
    public static func going(_ c: Carta) -> String { "I’m going to the \(ingles(c))." }
    public static func picks(_ criatura: Int, _ objeto: Int, _ p: Partida) -> String {
        oración("\(the(p.mesa[p.indice(criatura)!], p, p.activo)) picks up the \(ingles(p.cat[p.mesa[p.indice(objeto)!].carta].carta))")
    }
    public static func attacks(_ ids: [Int], _ p: Partida) -> String { oración(y(them(ids.compactMap(p.indice).map { p.mesa[$0] }, p, p.activo)) + (ids.count > 1 ? " attack" : " attacks")) }
    public static func blocks(_ b: [Bloqueo], _ p: Partida) -> String {
        Dictionary(grouping: b, by: \.a).sorted { $0.key < $1.key }.compactMap { a, bs in
            guard let i = p.indice(a) else { return nil }
            return oración(y(them(bs.compactMap { p.indice($0.quien) }.map { p.mesa[$0] }, p, 1 - p.activo)) + (bs.count > 1 ? " block " : " blocks ") + the(p.mesa[i], p, 1 - p.activo))
        }.joined(separator: " ")
    }

    // MARK: what a wrong form says

    /// Why a form doesn't fit: what it says when it says something, or the word it disagrees with.
    /// Spanish goes between asterisks. It never gives the right form.
    public static func explica(_ x: Pieza, dijo: String, objeto: String? = nil) -> String {
        guard let q = x.prueba else { return "" }
        if let n = q.notas[dijo] { return n }
        let d = dijo.trimmingCharacters(in: .punctuationCharacters), k = x.opciones.firstIndex(of: dijo) ?? 0
        let género = "*\(q.por.prefix(1).uppercased() + q.por.dropFirst())* is \(q.fem ? "feminine" : "masculine")"
        switch q.clase {
        case .artículo: return "\(género), and *\(d)* is for \(q.fem ? "masculine" : "feminine") nouns."
        case .contracción: return "\(género), and " + (q.fem ? "*al* is *a* + *el*, like French *au*." : "*a la* is for feminine nouns. Think of French: *à la*, but *à* + *le* becomes…")
        case .pronombre: return "*\(d.prefix(1).uppercased() + d.dropFirst())* stands for something \(q.fem ? "masculine" : "feminine"). Here it stands for *\(q.por)*, which is \(q.fem ? "feminine" : "masculine")."
        case .posesivo where q.plural: return q.yo ? "*Tus* is “your”: those would be your rival’s. These \(q.por) are yours." : "*Mis* is “my”: those would be yours. These \(q.por) are your rival’s."
        case .posesivo: return q.yo ? "*Tu* is “your”: that would be your rival’s. This \(q.por) is yours." : "*Mi* is “my”: that would be yours. This \(q.por) is your rival’s."
        case .número: return "*\(d.prefix(1).uppercased() + d.dropFirst())* is only one, and you said *dos*."
        case .concuerda:
            let g = x.opciones.count == 4 && (k % 2 == 1) != q.fem, n = (x.opciones.count == 4 ? k > 1 : k == 1) != q.plural
            let deGénero = "*\(d.prefix(1).uppercased() + d.dropFirst())* is \(q.fem ? "masculine" : "feminine"), and *\(q.por)* is \(q.fem ? "feminine" : "masculine")."
            let deNúmero = q.plural ? "There are two *\(q.por)*, and *\(d)* describes just one." : "*\(d.prefix(1).uppercased() + d.dropFirst())* describes several, and there is only one *\(q.por)*."
            return g && n ? deGénero + " " + deNúmero : g ? deGénero : deNúmero
        case .sentido: return "That isn’t what one goes there for."
        case .ser:
            if q.por == "tener" { return "“I am hunger”? In Spanish hunger is something you have, not something you are. French does the same: *avoir faim*." }
            if q.por == "dónde" { return "*Ser* says what a thing is. To say where it is right now, Spanish uses its other “to be”." }
            if d == "es" {
                if q.carta == "muerto" { return "*Es* says what something is by nature. Dead is how it has ended up: a state, even if it lasts." }
                if q.carta == "vivo" { return "*Es vivo* means lively or sharp. Being alive is a state — *estar vivo*, just like *estar muerto*." }
                if q.carta == "despierto" { return "*Es despierto* means clever. Being awake right now is a state." }
                return "*Es* would make it \(q.en) by nature, for good. This is only how it is right now."
            }
            return "*Está* is how something is right now, and it passes. This \(q.en) is for good: it’s what the creature is from now on."
        case .persona:
            let D = d.prefix(1).uppercased() + d.dropFirst(), él = q.en == "have" ? "has" : q.en + "s", sujeto = q.por.prefix(1).uppercased() + q.por.dropFirst()
            if k == 0 { return "*\(D)* is “I \(q.en)”. " + (q.en == "come" ? "Are you the one arriving?" : objeto.map { "Are you going to \(q.en) \($0) yourself?" } ?? "Are you going to do it yourself?") }
            if q.por == "tú" { return "*\(D)* is “he has” or “she has”. You’re asking your rival face to face: *tú*." }
            if q.por == "quién" { return "*\(D)* is “they attack”. *Quién* asks as if it were one, even when you don’t know how many are coming." }
            if q.yo { return k == 1 ? "*\(D)* is “he \(él)” or “she \(él)”. Who? You’re the one speaking, and you’re the one doing it." : "*\(D)* is “they \(q.en)”. Who are they? You’re doing this one alone." }
            if q.plural { return q.en == "come" ? "*\(D)* is for one, and *dos* are on their way." : "*\(D)* is for one alone. *\(sujeto)*: that’s more than one." }
            // Its article may still be a gap, so it isn't said here.
            if q.en == "come" { return "*\(D)* is “they come”, for several, and there is only one *\(q.por)*." }
            return "*\(D)* is “they \(q.en)”, for several. *\(sujeto)*: there’s only one."
        }
    }
    /// What the play acts on, in English, for a joke at the player's expense.
    public static func inglesObjeto(_ d: Dicha, _ p: Partida) -> String? {
        guard case .criatura(let id) = d.objeto, p.cat[d.carta].conSujeto, let i = p.indice(id) else { return nil }
        return the(p.mesa[i], p, d.de)
    }
}
