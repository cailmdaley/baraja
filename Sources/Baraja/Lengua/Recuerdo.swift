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
        let propias = Set((formas + [lema, titulo]).flatMap { Self.llana(Self.limpia($0)).split(separator: " ").map(String.init) }.filter { $0.count > 2 })
        let raíz = Self.llana(lema), r = raíz.count > 4 ? String(raíz.prefix(raíz.count - 2)) : raíz
        var sale = "", w = ""
        func suelta() { let k = Self.llana(w.lowercased()); sale += !w.isEmpty && (propias.contains(k) || k.hasPrefix(r)) ? "▒▒▒" : w; w = "" }
        for c in regla.es { if c.isLetter { w.append(c) } else { suelta(); sale.append(c) } }
        suelta(); return sale
    }
}
