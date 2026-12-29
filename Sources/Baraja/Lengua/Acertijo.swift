import Foundation

/// A question and its answer in clues: some cards, one of them meant, and true sentences that together fit only that one.
/// Where it is, what kind of word, its color, what it does, what it carries, how it compares: whatever the cards really show.
public struct Acertijo: Sendable {
    public struct Pista: Hashable, Sendable {
        public var es: String, en: String
        /// The places it could be said of, taking it as loosely as a listener might.
        let vale: Set<Int>
        public static func == (a: Pista, b: Pista) -> Bool { a.es == b.es }
        public func hash(into h: inout Hasher) { h.combine(es) }
    }
    public struct Casilla: Hashable, Sendable {
        public var carta: Int
        /// Face up.
        public var vista = true
        /// Could be the one meant; the others are only there to point at.
        public var posible = true
        // What it is like now, for a creature on the table.
        var fuerza: Int?, rasgos: Rasgos = [], duerme = false, colores: UInt8 = 0, lleva: [Int] = []
        init(_ i: Int, _ cat: Catalogo) { carta = i; let f = cat[i]; rasgos = f.rasgos.subtracting(.dormido); fuerza = f.tipo == .Criatura ? f.p : nil; colores = f.da.map { $0 < 5 ? 1 << UInt8($0) : 0 } ?? f.colores }
    }
    /// By rows.
    public let casillas: [Casilla], columnas: Int
    public let buena: Int
    public let pistas: [Pista]
    public static let niveles = 1...3

    /// "¿Dónde está…?" The card asked for, face down among others of the deck, with three face up to point at.
    public static func dónde(_ cat: Catalogo, pide: Int, mazo: [Int], nivel: Int, semilla: UInt64) -> Acertijo {
        var azar = Azar(s: semilla)
        let lugares = (0..<12).shuffled(using: &azar), visibles = cat.criaturas.filter { $0 != pide }.shuffled(using: &azar)
        var otras = Array(Set(mazo).subtracting([pide])).sorted().shuffled(using: &azar); if otras.isEmpty { otras = [pide] }
        var c = [Casilla](repeating: Casilla(pide, cat), count: 12)
        for (k, i) in lugares.enumerated() {
            if k < 3 { c[i] = Casilla(visibles[k], cat); c[i].posible = false } else { if k > 3 { c[i] = Casilla(otras[k % otras.count], cat) }; c[i].vista = false }
        }
        return Acertijo(cat, c, columnas: 4, buena: lugares[3], nivel: nivel, &azar)
    }
    /// "¿Qué tienes?" A card the rival holds, among three it could have held.
    public static func qué(_ p: Partida, a rival: Int, nivel: Int, semilla: UInt64) -> Acertijo? {
        var azar = Azar(s: semilla)
        guard let buena = p.jugadores[rival].mano.randomElement(using: &azar) else { return nil }
        let suyas = p.jugadores[rival].mano + p.jugadores[rival].mazo + p.jugadores[rival].tumba + p.jugadores[rival].lugares.map(\.carta), colores = suyas.reduce(UInt8(0)) { $0 | p.cat[$1].colores }
        let otras = p.cat.fichas.indices.filter { p.cat[$0].carta.ficha != true && p.cat[$0].tipo != .Gramática && p.cat[$0].colores & ~colores == 0 && !p.jugadores[rival].mano.contains($0) }.shuffled(using: &azar).prefix(3)
        let c = ([buena] + otras).shuffled(using: &azar)
        return Acertijo(p.cat, c.map { Casilla($0, p.cat) }, columnas: 4, buena: c.firstIndex(of: buena)!, nivel: nivel, &azar)
    }
    /// "¿Quién ataca?" One of the rival's creatures that means to attack. Its place in the riddle is its place among `criaturas`.
    public static func quién(_ p: Partida, a rival: Int, nivel: Int, semilla: UInt64) -> Acertijo? {
        var azar = Azar(s: semilla)
        let cs = p.criaturas(rival)
        let pueden = cs.indices.filter { !cs[$0].noAtaca && p.cuerpo(cs[$0]).p > 0 && !p.cuerpo(cs[$0]).r.contains(.quieto) }.sorted { p.cuerpo(cs[$0]).p > p.cuerpo(cs[$1]).p }
        guard let buena = pueden.prefix(3).randomElement(using: &azar) else { return nil }
        let c = cs.map { x in var k = Casilla(x.carta, p.cat), b = p.cuerpo(x); b.r.remove(.dormido); k.fuerza = b.p; k.rasgos = b.r; k.duerme = x.sueño > 0; k.colores = x.colores; k.lleva = p.mesa.filter { $0.lleva == x.id }.map(\.carta); return k }
        return Acertijo(p.cat, c, columnas: min(4, max(1, c.count)), buena: buena, nivel: nivel, &azar)
    }

    init(_ cat: Catalogo, _ c: [Casilla], columnas n: Int, buena b: Int, nivel: Int, _ azar: inout Azar) {
        casillas = c; columnas = n; buena = b
        let todas = Set(c.indices.filter { c[$0].posible }), filas = (c.count + n - 1) / n
        var dichas: [(pista: Pista, nivel: Int)] = []
        /// Adds a clue if `cierta` of the one meant; `vale` is the looser way to hear it.
        func di(_ nivel: Int, _ es: String, _ en: String, _ cierta: (Int) -> Bool, vale: ((Int) -> Bool)? = nil) {
            guard cierta(b) else { return }
            dichas.append((Pista(es: es, en: en, vale: vale.map { v in todas.filter { v($0) } } ?? todas.filter { cierta($0) }), nivel))
        }
        func fila(_ i: Int) -> Int { i / n }
        func col(_ i: Int) -> Int { i % n }
        func largo(_ f: Int) -> Int { min(n, c.count - f * n) }

        // MARK: where it is
        // A face-up card can be pointed at if no other has its name.
        let señas = c.indices.filter { i in i != b && c[i].vista && !c.indices.contains { $0 != i && c[$0].vista && c[$0].carta == c[i].carta } }
        func el(_ i: Int) -> String { let k = cat[c[i].carta].carta; return (k.clase == "nombre" ? (Lengua.conEl(k) ? "el " : "la ") + Lengua.nombre(k) : "«\(k.lema)»") }
        func de(_ i: Int) -> String { let x = el(i); return x.hasPrefix("el ") ? "del" + x.dropFirst(2) : "de " + x }
        func the(_ i: Int) -> String { let k = cat[c[i].carta].carta; return k.clase == "nombre" ? "the " + Lengua.ingles(k) : "“\(k.lema)”" }
        let lejos = señas.count < 4 && !c.allSatisfy(\.vista) ? 1 : 2
        for s in señas {
            di(lejos, "Está debajo \(de(s)).", "It’s under \(the(s)).", { col($0) == col(s) && fila($0) == fila(s) + 1 }) { col($0) == col(s) && fila($0) > fila(s) }
            di(lejos, "Está encima \(de(s)).", "It’s above \(the(s)).", { col($0) == col(s) && fila($0) == fila(s) - 1 }) { col($0) == col(s) && fila($0) < fila(s) }
            di(lejos, "Está a la derecha \(de(s)).", "It’s to the right of \(the(s)).", { fila($0) == fila(s) && col($0) == col(s) + 1 }) { fila($0) == fila(s) && col($0) > col(s) }
            di(lejos, "Está a la izquierda \(de(s)).", "It’s to the left of \(the(s)).", { fila($0) == fila(s) && col($0) == col(s) - 1 }) { fila($0) == fila(s) && col($0) < col(s) }
            di(2, "Está al lado \(de(s)).", "It’s next to \(the(s)).") { fila($0) == fila(s) && abs(col($0) - col(s)) == 1 }
            for z in señas where z > s {
                di(lejos, "Está entre \(el(s)) y \(el(z)).", "It’s between \(the(s)) and \(the(z)).") { i in
                    fila(s) == fila(z) && fila(i) == fila(s) && (col(i) - col(s)) * (col(i) - col(z)) < 0 || col(s) == col(z) && col(i) == col(s) && (fila(i) - fila(s)) * (fila(i) - fila(z)) < 0
                }
            }
        }
        if filas > 1 {
            if filas > 2, n > 2 { di(2, "Está en una esquina.", "It’s in a corner.") { [0, filas - 1].contains(fila($0)) && [0, n - 1].contains(col($0)) } }
            if filas <= 3 {
                let alto = fila(b) == 0 ? ("arriba", "at the top") : fila(b) == filas - 1 ? ("abajo", "at the bottom") : ("en el medio", "in the middle")
                di(1, "Está \(alto.0).", "It’s \(alto.1).") { fila($0) == fila(b) }
            } else {
                let ordFila = ["primera", "segunda", "tercera", "cuarta", "quinta", "sexta", "séptima", "octava"]
                let ordFilaEn = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"]
                let f = fila(b)
                let es = f < ordFila.count ? "Está en la \(ordFila[f]) fila." : "Está en la fila \(f + 1)."
                let en = f < ordFilaEn.count ? "It’s in the \(ordFilaEn[f]) row." : "It’s in row \(f + 1)."
                di(1, es, en) { fila($0) == f }
            }
        }
        let orden = [("primera", "first"), ("segunda", "second"), ("tercera", "third"), ("cuarta", "fourth"), ("quinta", "fifth"), ("sexta", "sixth")]
        if largo(fila(b)) > 1, col(b) < orden.count { di(1, "Es la \(orden[col(b)].0) por la izquierda.", "It’s the \(orden[col(b)].1) from the left.") { col($0) == col(b) } }
        if case let d = largo(fila(b)) - 1 - col(b), largo(fila(b)) > 1, d < orden.count { di(1, "Es la \(orden[d].0) por la derecha.", "It’s the \(orden[d].1) from the right.") { largo(fila($0)) - 1 - col($0) == d } }

        // MARK: what it is, when all of them can be seen
        if c.allSatisfy(\.vista) {
            func k(_ i: Int) -> Carta { cat[c[i].carta].carta }
            var clases: [(String, String, (Int) -> Bool)] = [
                ("una persona", "a person", { k($0).subtipo == "persona" }), ("un animal", "an animal", { k($0).subtipo == "animal" }), ("un espíritu", "a spirit", { k($0).subtipo == "espíritu" }), ("una planta", "a plant", { k($0).subtipo == "planta" }),
                ("un lugar", "a place", { k($0).tipo == "Lugar" }), ("un objeto", "an object", { k($0).tipo == "Objeto" }), ("una idea", "an idea", { k($0).tipo == "Idea" }), ("un verbo", "a verb", { k($0).tipo == "Verbo" }), ("un adjetivo", "an adjective", { k($0).tipo == "Adjetivo" }),
            ]
            if !c.allSatisfy({ $0.fuerza != nil }) { clases.append(("una criatura", "a creature", { c[$0].fuerza != nil })) }
            for (es, en, f) in clases { di(1, "Es \(es).", "It’s \(en).", f); di(3, "No es \(es).", "It isn’t \(en).") { !f($0) } }
            for m in Mana.allCases {
                let f = { (i: Int) in c[i].colores & 1 << UInt8(m.rawValue) != 0 }, color = ["white", "blue", "black", "red", "green"][m.rawValue]
                di(1, "Es de color \(m.nombre).", "Its color is \(color).", f); di(3, "No es de color \(m.nombre).", "Its color isn’t \(color).") { !f($0) }
            }
            for (r, es, en, no, noEn) in [
                (Rasgos.vuela, "Vuela.", "It has flying.", "No vuela.", "It doesn’t have flying."),
                (.primero, "Daña primero.", "It has first strike.", "", ""),
                (.vigila, "Tiene vigilancia.", "It has vigilance.", "", ""),
                (.arrolla, "Arrolla.", "It has trample.", "", ""),
                (.rapido, "Tiene prisa.", "It has haste.", "", ""),
                (.bebe, "Tiene vínculo vital.", "It has lifelink.", "No tiene vínculo vital.", "It doesn’t have lifelink."),
                (.envenena, "Tiene toque mortal.", "It has deathtouch.", "", ""),
                (.alcanza, "Tiene alcance.", "It has reach.", "", ""),
                (.escurre, "No puede ser bloqueada.", "It can’t be blocked.", "", ""),
                (.miedo, "Tiene amedrentar.", "It has fear.", "No tiene amedrentar.", "It doesn’t have fear."),
                (.quieto, "Tiene defensor.", "It has defender.", "", ""),
            ] {
                di(1, es, en) { c[$0].rasgos.contains(r) }
                if !no.isEmpty { di(3, no, noEn) { !c[$0].rasgos.contains(r) } }
            }
            di(1, "No se endereza en su próximo turno.", "It doesn’t untap on its next turn.") { c[$0].duerme }
            for o in Set(c.flatMap(\.lleva)) { let x = cat[o].carta; di(1, "Tiene \(Lengua.un(x).texto) \(Lengua.nombre(x)).", "It has the \(Lengua.ingles(x)).") { c[$0].lleva.contains(o) } }
            let nombres = c.indices.allSatisfy { k($0).clase == "nombre" }
            if nombres { let el = Lengua.conEl(k(b)); di(2, "Se dice «\(el ? "el" : "la")», no «\(el ? "la" : "el")».", "You say “\(el ? "el" : "la")”, not “\(el ? "la" : "el")”.") { Lengua.conEl(k($0)) == el } }
            if c.allSatisfy({ $0.fuerza != nil }), c.count > 1 {
                let f = c[b].fuerza!, números = Lengua.numeros
                if f < números.count { di(1, "Tiene fuerza \(números[f]).", "Its strength is \(f).") { c[$0].fuerza == f } }
                di(2, "Es la más fuerte.", "It’s the strongest.") { i in c.indices.allSatisfy { $0 == i || c[$0].fuerza! < c[i].fuerza! } }
                for s in señas { di(2, "Es más fuerte que \(el(s)).", "It’s stronger than \(the(s)).") { c[$0].fuerza! > c[s].fuerza! }; di(2, "Es más débil que \(el(s)).", "It’s weaker than \(the(s)).") { c[$0].fuerza! < c[s].fuerza! } }
            } else if c.allSatisfy({ cat[$0.carta].tipo != .Lugar }) {
                let t = cat[c[b].carta].coste.total
                if t > 1, t < Lengua.numeros.count { di(1, "Cuesta \(Lengua.numeros[t]).", "It costs \(t).") { cat[c[$0].carta].coste.total == t } }
                di(2, "Es la más cara.", "It’s the most expensive.") { i in c.indices.allSatisfy { $0 == i || cat[c[$0].carta].coste.total < cat[c[i].carta].coste.total } }
                di(2, "Es la más barata.", "It’s the cheapest.") { i in c.indices.allSatisfy { $0 == i || cat[c[$0].carta].coste.total > cat[c[i].carta].coste.total } }
            }
        }

        // MARK: which to say
        // One clue for a beginner, two that need each other later on; none that adds nothing. What it is before where it is.
        let sirven = dichas.filter { $0.nivel <= nivel && ($0.pista.vale.count < todas.count || todas.count == 1) }.map(\.pista).shuffled(using: &azar)
        let sitio = sirven.filter { $0.es.contains(" por la ") || $0.es.hasPrefix("Está arriba") || $0.es.hasPrefix("Está abajo") || $0.es.hasPrefix("Está en el") }, resto = sirven.filter { !sitio.contains($0) }
        func una(_ de: [Pista]) -> [Pista]? { de.first { $0.vale == [b] }.map { [$0] } }
        func dos(_ x: [Pista], _ y: [Pista]) -> [Pista]? {
            for p in x where p.vale != [b] { for q in y where q.vale != [b] && q != p && p.vale.intersection(q.vale) == [b] { return [p, q] } }
            return nil
        }
        let busca: [() -> [Pista]?] = nivel == 1 ? [{ una(resto) }, { dos(resto, resto) }, { una(sitio) }, { dos(resto, sitio) }, { dos(sitio, sitio) }]
            : [{ dos(resto, resto) }, { dos(resto, sitio) }, { una(resto) }, { dos(sitio, sitio) }, { una(sitio) }]
        pistas = busca.lazy.compactMap { $0() }.first ?? [Pista(es: "Es la número \(b + 1).", en: "It’s number \(b + 1).", vale: [b])]
    }
}
