import Foundation

/// The rival's answer to "¿Dónde está…?": some cards face down, a few face up to point at, and where the one asked for is.
public struct Donde: Sendable {
    public struct Pista: Hashable, Sendable { public var es: String, en: String }
    public static let filas = 3, columnas = 4
    public enum Casilla: Hashable, Sendable { case oculta(Int), vista(Int) }
    /// Cards by row, then by column, as positions in the catalog.
    public let casillas: [Casilla]
    public let buena: Int
    public let pistas: [Pista]

    /// `pide` is the card asked for; the rest of the face-down cards come from `mazo`.
    public init(_ cat: Catalogo, pide: Int, mazo: [Int], semilla: UInt64) {
        var azar = Azar(s: semilla)
        let n = Self.filas * Self.columnas
        let lugares = (0..<n).shuffled(using: &azar), señas = Array(lugares.prefix(3)), blanco = lugares[3]
        let visibles = cat.criaturas.filter { $0 != pide }.shuffled(using: &azar)
        var otras = Array(Set(mazo).subtracting([pide])).sorted().shuffled(using: &azar)
        if otras.isEmpty { otras = [pide] }
        var c = [Casilla](), o = 0
        for i in 0..<n {
            if let k = señas.firstIndex(of: i) { c.append(.vista(visibles[k])) } else if i == blanco { c.append(.oculta(pide)) } else { c.append(.oculta(otras[o % otras.count])); o += 1 }
        }
        casillas = c; buena = blanco

        // Every true thing that can be said about the place, with the places it could also be said of.
        func fila(_ i: Int) -> Int { i / Self.columnas }
        func col(_ i: Int) -> Int { i % Self.columnas }
        func de(_ k: Int) -> String { let x = cat[visibles[k]].carta; return (x.genero == "f" ? "de la " : "del ") + Lengua.nombre(x) }
        func el(_ k: Int) -> String { let x = cat[visibles[k]].carta; return (x.genero == "f" ? "la " : "el ") + Lengua.nombre(x) }
        func the(_ k: Int) -> String { "the " + Lengua.ingles(cat[visibles[k]].carta) }
        let todas = Set(lugares.dropFirst(3))
        var dichas: [(Pista, Set<Int>)] = []
        func añade(_ es: String, _ en: String, _ f: (Int) -> Bool) { if f(blanco) { dichas.append((Pista(es: es, en: en), todas.filter(f))) } }
        for (k, s) in señas.enumerated() {
            // Said only of a neighbor, and counted as if it could mean anywhere on that side.
            let df = fila(blanco) - fila(s), dc = col(blanco) - col(s)
            if dc == 0, df == 1 { añade("Está debajo \(de(k)).", "It’s under \(the(k)).") { col($0) == col(s) && fila($0) > fila(s) } }
            if dc == 0, df == -1 { añade("Está encima \(de(k)).", "It’s above \(the(k)).") { col($0) == col(s) && fila($0) < fila(s) } }
            if df == 0, dc == 1 { añade("Está a la derecha \(de(k)).", "It’s to the right of \(the(k)).") { fila($0) == fila(s) && col($0) > col(s) } }
            if df == 0, dc == -1 { añade("Está a la izquierda \(de(k)).", "It’s to the left of \(the(k)).") { fila($0) == fila(s) && col($0) < col(s) } }
            for (m, z) in señas.enumerated() where m > k {
                añade("Está entre \(el(k)) y \(el(m)).", "It’s between \(the(k)) and \(the(m)).") { i in
                    fila(s) == fila(z) && fila(i) == fila(s) && (col(i) - col(s)) * (col(i) - col(z)) < 0 || col(s) == col(z) && col(i) == col(s) && (fila(i) - fila(s)) * (fila(i) - fila(z)) < 0
                }
            }
        }
        añade("Está en una esquina.", "It’s in a corner.") { [0, Self.filas - 1].contains(fila($0)) && [0, Self.columnas - 1].contains(col($0)) }
        dichas.shuffle(using: &azar)
        let orden = ["primera", "segunda", "tercera", "cuarta"], order = ["first", "second", "third", "fourth"]
        let alto = [("arriba", "at the top"), ("en el medio", "in the middle"), ("abajo", "at the bottom")]
        añade("Está \(alto[fila(blanco)].0).", "It’s \(alto[fila(blanco)].1).") { fila($0) == fila(blanco) }
        let porLaDerecha = Bool.random(using: &azar), k = porLaDerecha ? Self.columnas - 1 - col(blanco) : col(blanco)
        añade("Es la \(orden[k]) por la \(porLaDerecha ? "derecha" : "izquierda").", "It’s the \(order[k]) from the \(porLaDerecha ? "right" : "left").") { col($0) == col(blanco) }

        // As few clues as leave one place, preferring the ones that lean on a landmark.
        var quedan = todas, r: [Pista] = []
        for (x, s) in dichas where quedan.count > 1 && quedan.intersection(s).count < quedan.count { quedan.formIntersection(s); r.append(x) }
        pistas = r
    }
}
