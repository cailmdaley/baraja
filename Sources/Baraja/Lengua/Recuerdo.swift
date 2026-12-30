import Foundation

/// A word typed from its picture: right to the letter, article and accents included, or what is wrong with it.
public enum Recordada: Equatable, Sendable {
    case bien
    /// The word without its article, or with the other one.
    case sinArtículo, otroArtículo
    /// The right letters with an accent missing, added or misplaced (ñ and ü count as accents here).
    case acento
    /// One letter away.
    case casi
    /// Another card's word.
    case otra(String)
    case no
}

extension Carta {
    /// The word as it has to be remembered: a noun with its article, a verb in the infinitive.
    public var palabra: String { clase == "nombre" ? formas.first ?? lema : lema }

    private static func limpia(_ s: String) -> String { s.precomposedStringWithCanonicalMapping.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }.joined(separator: " ") }
    private static func llana(_ s: String) -> String { s.folding(options: .diacriticInsensitive, locale: Locale(identifier: "es")) }
    private static func parte(_ s: String) -> (artículo: String?, resto: String) {
        for a in ["el ", "la "] where s.hasPrefix(a) { return (String(a.dropLast()), String(s.dropFirst(3))) }
        return (nil, s)
    }
    private static func aUna(_ a: [Character], _ b: [Character]) -> Bool {
        if abs(a.count - b.count) > 1 || a == b { return a == b }
        let i = zip(a, b).prefix { $0 == $1 }.count, x = a.dropFirst(i), y = b.dropFirst(i)
        return a.count == b.count ? x.dropFirst() == y.dropFirst() || (x.count > 1 && y.count > 1 && x[i] == y[i + 1] && x[i + 1] == y[i] && x.dropFirst(2) == y.dropFirst(2)) : a.count > b.count ? x.dropFirst() == y : x == y.dropFirst()
    }

    /// `otras` are the cards whose words it might be mistaken for.
    public func juzga(_ escrito: String, otras: [Carta] = []) -> Recordada {
        let dada = Self.limpia(escrito), buena = Self.limpia(palabra)
        if dada == buena { return .bien }
        let d = Self.parte(dada), b = Self.parte(buena)
        if d.resto == b.resto { return d.artículo == nil ? .sinArtículo : b.artículo == nil ? .no : .otroArtículo }
        if Self.llana(d.resto) == Self.llana(b.resto) { return .acento }
        if !d.resto.isEmpty, let o = otras.first(where: { $0.lema != lema && Self.llana(Self.parte(Self.limpia($0.palabra)).resto) == Self.llana(d.resto) }) { return .otra(o.lema) }
        return b.resto.count > 3 && Self.aUna(Array(Self.llana(d.resto)), Array(Self.llana(b.resto))) ? .casi : .no
    }
    /// What to say after a first miss: enough to find the mistake, not the answer. English, with Spanish between asterisks.
    public func pista(_ r: Recordada, otras: [Carta] = []) -> String {
        let w = Self.parte(palabra).resto
        switch r {
        case .bien: return ""
        case .sinArtículo: return "That’s the word. Is it *el* or *la*?"
        case .otroArtículo: return "That’s the word, with the wrong article."
        case .acento: return "The right letters. Say it aloud: where does the accent go" + (w.contains("ñ") || w.contains("ü") ? ", or the mark over a letter?" : "?")
        case .casi: return "Almost. One letter is off."
        case .otra(let l): if let o = otras.first(where: { $0.lema == l }) { return "*\(o.palabra.prefix(1).uppercased() + o.palabra.dropFirst())* is “\(o.en)”. This one begins with *\(w.prefix(1))*." }; fallthrough
        case .no: return "It begins with *\(w.prefix(1))* and has \(w.count) letters."
        }
    }

    /// The rule with this card's own word rubbed out, so that reading it doesn't give the answer away.
    public var reglaTapada: String {
        let articulos: Set<String> = ["los", "las", "una", "del", "con", "por"]
        let propias = Set((formas + [lema, titulo]).flatMap { Self.llana(Self.limpia($0)).split(separator: " ").map(String.init) }.filter { $0.count > 2 && !articulos.contains($0) })
        let raíz = Self.llana(lema), r = raíz.count > 4 ? String(raíz.prefix(raíz.count - 2)) : raíz
        var sale = "", w = ""
        func suelta() { let k = Self.llana(w.lowercased()); sale += !w.isEmpty && (propias.contains(k) || k.hasPrefix(r)) ? "▒▒▒" : w; w = "" }
        for c in regla.es { if c.isLetter { w.append(c) } else { suelta(); sale.append(c) } }
        suelta(); return sale
    }

    /// Whether this card has inflected forms to practice at Stage 3 (plural noun, verb conjugation, or ser/estar adjective).
    public var tieneForma: Bool { ejercicioForma(paso: 0) != nil }

    /// A Stage 3 living-grammar prompt for a word whose dictionary form is already known.
    public func ejercicioForma(paso: Int = 0) -> EjercicioForma? {
        if (clase == "nombre" || lema == "fuego"), formas.count >= 2 {
            let sing = formas[0], plur = formas[1], enPlur = Lengua.plural(Lengua.ingles(self))
            return EjercicioForma(tipo: .plural(singular: sing), es: "\(sing)  →  ___", en: "the \(enPlur) — write the plural with los or las", respuesta: plur, pistaCampo: "los… / las…")
        }
        if clase == "verbo", formas.count == 6 {
            let v = Lengua.ingles(self), v3 = v + "s"
            let casos: [(String, String, Int)] = (persona == "yo" || persona == nil)
                ? [("Yo", "I \(v)", 0), ("Ella", "She \(v3)", 2), ("Ellos", "They \(v)", 5)]
                : [("La loba", "The she-wolf \(v3)", 2), ("Los perros", "The dogs \(v)", 5), ("Yo", "I \(v)", 0)]
            let (suj, en, idx) = casos[abs(paso) % casos.count]
            return EjercicioForma(tipo: .verbo(persona: idx, sujeto: suj), es: "\(suj) ___", en: "\(en) (\(lema))", respuesta: formas[idx], pistaCampo: "…")
        }
        if clase == "adjetivo", (subtipo == "ser" || subtipo == "estar"), !formas.isEmpty {
            let esSer = subtipo == "ser", adjEn = Lengua.ingles(self)
            let casos: [(String, String, Bool, Bool)] = [
                ("La loba", "The she-wolf is \(adjEn)", true, false),
                ("Los perros", "The dogs are \(adjEn)", false, true),
                ("Las lobas", "The she-wolves are \(adjEn)", true, true),
            ]
            let (suj, en, fem, plur) = casos[abs(paso) % casos.count]
            let verbo = esSer ? (plur ? "son" : "es") : (plur ? "están" : "está")
            let forma = Lengua.concuerda(self, fem, plur)
            return EjercicioForma(tipo: .adjetivo(esSer: esSer, fem: fem, plural: plur, sujeto: suj), es: "\(suj) ___", en: "\(en) (\(lema))", respuesta: "\(verbo) \(forma)", pistaCampo: "es / está…")
        }
        return nil
    }
}

/// A Stage 3 living-grammar prompt: plural with article, conjugated verb, or ser/estar + agreeing adjective.
public struct EjercicioForma: Equatable, Sendable {
    public enum Tipo: Equatable, Sendable {
        case plural(singular: String)
        case verbo(persona: Int, sujeto: String)
        case adjetivo(esSer: Bool, fem: Bool, plural: Bool, sujeto: String)
    }
    public var tipo: Tipo
    public var es: String
    public var en: String
    public var respuesta: String
    public var pistaCampo: String

    private static func limpia(_ s: String) -> String { s.precomposedStringWithCanonicalMapping.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }.joined(separator: " ") }
    private static func llana(_ s: String) -> String { s.folding(options: .diacriticInsensitive, locale: Locale(identifier: "es")) }
    private static func aUna(_ a: [Character], _ b: [Character]) -> Bool {
        if abs(a.count - b.count) > 1 || a == b { return a == b }
        let i = zip(a, b).prefix { $0 == $1 }.count, x = a.dropFirst(i), y = b.dropFirst(i)
        return a.count == b.count ? x.dropFirst() == y.dropFirst() || (x.count > 1 && y.count > 1 && x[i] == y[i + 1] && x[i + 1] == y[i] && x.dropFirst(2) == y.dropFirst(2)) : a.count > b.count ? x.dropFirst() == y : x == y.dropFirst()
    }

    /// Returns nil when right, or a guided nudge in English (Spanish in asterisks) that never gives the answer away.
    public func juzga(_ escrito: String, carta c: Carta) -> String? {
        let dada = Self.limpia(escrito), buena = Self.limpia(respuesta)
        if dada == buena { return nil }
        if Self.llana(dada) == Self.llana(buena) {
            if case .adjetivo(let esSer, _, _, _) = tipo, !esSer { return "The right letters — watch the accent on *está* / *están*." }
            return "The right letters. Watch the accent mark (plural nouns can lose or keep their accent)."
        }
        switch tipo {
        case .plural(let singular):
            let pD = dada.split(separator: " ").map(String.init), pB = buena.split(separator: " ").map(String.init)
            if Self.llana(dada) == Self.llana(Self.limpia(singular)) { return "That’s the singular. Write the plural with *los* or *las*." }
            if pB.count == 2 {
                let artB = pB[0], restoB = pB[1]
                if pD.count == 1 && Self.llana(pD[0]) == Self.llana(restoB) { return "That’s the plural. Is it *los* or *las*?" }
                if pD.count == 2 && Self.llana(pD[1]) == Self.llana(restoB) && pD[0] != artB { return "Right plural noun, wrong article. Look at *\(singular)*: *los* or *las*?" }
                if pD.count == 2 && pD[0] == artB && Self.aUna(Array(Self.llana(pD[1])), Array(Self.llana(restoB))) { return "Almost — one letter is off in the plural noun." }
            }
            return "Write *los* or *las* plus the plural of *\(singular)*."
        case .verbo(_, let sujeto):
            if Self.llana(dada) == Self.llana(c.lema) { return "That’s the infinitive (*\(c.lema)*). Conjugate it for *\(sujeto)*." }
            if c.formas.contains(where: { Self.llana($0) == Self.llana(dada) }) { return "Right verb, wrong person — conjugate *\(c.lema)* for *\(sujeto)*." }
            if Self.aUna(Array(Self.llana(dada)), Array(Self.llana(buena))) { return "Almost — one letter is off." }
            return "Conjugate *\(c.lema)* for *\(sujeto)*; it begins with *\(buena.prefix(1))* and has \(buena.count) letters."
        case .adjetivo(let esSer, let fem, let plural, let sujeto):
            let pD = dada.split(separator: " ").map(String.init), pB = buena.split(separator: " ").map(String.init)
            if pD.count == 1 && c.formas.contains(where: { Self.llana($0) == Self.llana(pD[0]) }) { return "Include *ser* or *estar* too (e.g. *es/son* or *está/están*)." }
            if pD.count == 2 && pB.count == 2 {
                let vD = Self.llana(pD[0]), vB = Self.llana(pB[0]), aD = Self.llana(pD[1]), aB = Self.llana(pB[1])
                let serSet = ["es", "son"], estarSet = ["esta", "estan"]
                let eligioSer = serSet.contains(vD), eligioEstar = estarSet.contains(vD)
                if (eligioSer && !esSer) || (eligioEstar && esSer) {
                    return esSer ? "*Estar* is a passing state; here *\(c.lema)* is what it is by nature — use *ser*." : "*Ser* is for what something is by nature; *\(c.lema)* is a state right now — use *estar*."
                }
                if vD != vB && (eligioSer || eligioEstar) { return "Right verb, wrong number — *\(sujeto)* is \(plural ? "plural" : "singular")." }
                if vD == vB && aD != aB {
                    if c.formas.contains(where: { Self.llana($0) == aD }) {
                        return "Check agreement: *\(sujeto)* is \(fem ? "feminine" : "masculine") \(plural ? "plural" : "singular")."
                    }
                    if Self.aUna(Array(aD), Array(aB)) { return "Almost — one letter is off in the adjective." }
                }
            }
            return "Two words: the agreeing form of *ser* or *estar*, then *\(c.lema)* agreeing with *\(sujeto)*."
        }
    }
}
