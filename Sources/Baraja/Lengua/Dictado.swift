import Foundation

/// A sentence typed by heart, set against the one it should be. Accents, capitals and punctuation don't count.
public struct Dictado: Sendable {
    /// What was typed, word by word, and whether each word belongs.
    public var palabras: [(texto: String, bien: Bool)] = []
    public var bien = false
    /// Words that were right but for their accents, as they are spelled.
    public var acentos: [String] = []
    /// What was typed where each piece should be; nil where the piece is right.
    public var fallos: [Int: String] = [:]
    /// Right words in an order that isn't.
    public var desorden = false

    static func llano(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es")).filter { $0.isLetter || $0.isNumber } }

    public init(_ escrito: String, _ piezas: [Pieza]) {
        let buenas = piezas.enumerated().flatMap { k, x in x.texto.split(separator: " ").map { (String($0).trimmingCharacters(in: .punctuationCharacters), k) } }.filter { !Self.llano($0.0).isEmpty }
        let dadas = escrito.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { String($0).trimmingCharacters(in: .punctuationCharacters) }.filter { !Self.llano($0).isEmpty }
        let a = buenas.map { Self.llano($0.0) }, b = dadas.map(Self.llano)
        // The longest run of words both have in common.
        var t = [[Int]](repeating: [Int](repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in a.indices.reversed() { for j in b.indices.reversed() { t[i][j] = a[i] == b[j] ? t[i + 1][j + 1] + 1 : max(t[i + 1][j], t[i][j + 1]) } }
        var i = 0, j = 0, par = [Int: Int]()
        while i < a.count, j < b.count { if a[i] == b[j] { par[i] = j; i += 1; j += 1 } else if t[i + 1][j] >= t[i][j + 1] { i += 1 } else { j += 1 } }
        // "Un perro viene" is as good as "viene un perro"; "Pero antes," is optional when typing in response.
        let sinAntes = a.count > 2 && a[0] == "pero" && a[1] == "antes" ? Array(a.dropFirst(2)) : nil
        let vuelta = ["viene", "vienen"].contains(a.first ?? "") && b == Array(a.dropFirst()) + [a[0]]
        let vueltaSinAntes = sinAntes.map { ["viene", "vienen"].contains($0.first ?? "") && b == Array($0.dropFirst()) + [$0[0]] } ?? false
        bien = a == b || vuelta || b == sinAntes || vueltaSinAntes; desorden = !bien && a.sorted() == b.sorted()
        let usadas = Set(par.values)
        palabras = dadas.indices.map { (dadas[$0], bien || usadas.contains($0)) }
        if bien {
            let esp: [(String, Int)] = b == sinAntes ? Array(buenas.dropFirst(2)) : vueltaSinAntes ? Array(buenas.dropFirst(3)) + [buenas[2]] : vuelta ? Array(buenas.dropFirst()) + [buenas[0]] : buenas
            acentos = zip(esp, dadas).filter { $0.0.0.lowercased() != $0.1.lowercased() }.map { $0.0.0.lowercased() }
        }
        guard !bien else { return }
        // Words that don't belong are shared out, in order, among the pieces missing at that point.
        var desde = 0
        for i in a.indices {
            if let k = par[i] { desde = k + 1; continue }
            guard fallos[buenas[i].1] == nil else { continue }
            let pieza = piezas[buenas[i].1], sobran = Array(b[desde...].enumerated().prefix { !usadas.contains($0.offset + desde) }.map(\.element))
            let forma = pieza.opciones.map { $0.split(separator: " ").map { Self.llano(String($0)) } }.filter { sobran.starts(with: $0) }.map(\.count).max()
            let n = forma ?? min(1, sobran.count)
            fallos[buenas[i].1] = dadas[desde..<desde + n].joined(separator: " ").lowercased(); desde += n
        }
    }
}
