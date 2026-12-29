@testable import Baraja
import CoreGraphics
import Foundation
import Testing

let col = try! Coleccion(), cat = try! Catalogo(col.cartas)

@Test func everyCardHasAPictureThatPaints() throws { for k in col.cartas { _ = try col.arte(k).pinta(escala: 0.25) } }
/// Taking a picture apart and putting it back gives the picture, at rest and in the middle of a swing.
@Test func thePiecesOfAPictureFitTogether() throws {
    func pixeles(_ dibuja: (CGContext) -> Void) -> [UInt8] {
        let c = CGContext(data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 1600, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: 300); c.scaleBy(x: 1, y: -1); dibuja(c)
        return Array(UnsafeBufferPointer(start: c.data!.assumingMemoryBound(to: UInt8.self), count: 480_000))
    }
    func pon(_ c: CGContext, _ i: CGImage, _ r: CGRect) { c.saveGState(); c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(i, in: CGRect(origin: .zero, size: r.size)); c.restoreGState() }
    for l in ["morder", "siesta", "sirena", "bailar", "crecer"] {
        let a = try col.arte(col.cartas.first { $0.lema == l }!), f = try a.figurillas(.figura, escala: 1)
        #expect(f.contains { !$0.vaivenes.isEmpty })
        for t in [0.0, 0.2] {
            let entera = try a.pinta(.figura, escala: 1, t: t)
            let x = pixeles { pon($0, entera, CGRect(x: 0, y: 0, width: 400, height: 300)) }
            let y = pixeles { c in for p in f { c.saveGState(); c.concatenate(p.transforma(t)); pon(c, p.imagen, p.marco); c.restoreGState() } }
            let lejos = zip(x, y).filter { abs(Int($0) - Int($1)) > 60 }.count
            #expect(Double(lejos) / 480_000 < 0.05, "\(l) at \(t): \(lejos)")
        }
    }
}
@Test func pathsParse() throws {
    #expect(try Trazo.camino("M10-5l.5.5h10v10z").boundingBox == CGRect(x: 10, y: -5, width: 10.5, height: 10.5))
    let c = try Trazo.camino("M0 10a10 10 0 1 1 20 0a10 10 0 1 1-20 0z").boundingBox
    #expect(abs(c.width - 20) < 0.5 && abs(c.height - 20) < 0.5)
    #expect(throws: Fallo.self) { try Trazo.camino("M0 0 K3") }
}
@Test func costs() {
    #expect(Coste("2VV").total == 4 && Coste("2VV")[.verde] == 2 && Coste("2VV").description == "2VV")
    var m = SIMD8<Int16>.zero; m[4] = 1; m[5] = 1
    #expect(Partida.llega(m, Coste("VV")) && !Partida.llega(m, Coste("1VV")) && !Partida.llega(m, Coste("RRV")))
}

/// A table set up by hand: what is on each side, and what player 0 holds, with mana for anything.
func mesa(_ mias: [String], _ suyas: [String], mano: [String]) -> Partida {
    let relleno = Array(repeating: cat.indice["perro"]!, count: 40)
    var p = Partida(cat, [relleno, relleno], semilla: 1)
    for j in 0...1 { p.jugadores[j].mano = []; p.jugadores[j].lugares = Array(repeating: Lugar(carta: cat.indice["baño"]!), count: 12) }
    for (j, l) in [(0, mias), (1, suyas)] { for c in l { p.entra(cat.indice[c]!, de: j, dueño: j, ficha: false) } }
    for i in p.mesa.indices { p.mesa[i].nueva = false; p.mesa[i].girada = false }
    p.jugadores[0].vida = 20; p.jugadores[1].vida = 20
    p.jugadores[0].mano = mano.map { cat.indice[$0]! }
    return p
}
func frase(_ p: Partida, _ carta: String, _ g: Gramatica = [], sujetos: [String] = [], objeto: String? = nil, con adj: [String] = []) -> Frase {
    func id(_ s: String) -> Int { p.mesa.first { cat.fichas[$0.carta].carta.lema == s }!.id }
    let mano = p.jugadores[0].mano
    var f = Frase(carta: mano.firstIndex(of: cat.indice[carta]!)!)
    f.gramatica = g; f.sujetos = sujetos.map(id); f.objeto = objeto.map { .criatura(id($0)) } ?? .nada
    f.adjetivos = adj.map { mano.firstIndex(of: cat.indice[$0]!)! }
    return f
}
func dice(_ p: Partida, _ f: Frase) -> String { Lengua.frase(p.dicha(f, 0), p) }

@Test func theFirstTwoSentences() {
    var p = mesa(["perro", "loba"], ["caballero"], mano: ["morder", "negro"])
    let a = frase(p, "morder", sujetos: ["perro"], objeto: "caballero", con: ["negro"]), b = frase(p, "morder", sujetos: ["perro", "loba"], objeto: "caballero")
    #expect(dice(p, a) == "El perro negro muerde al caballero.")
    #expect(dice(p, b) == "El perro y la loba muerden al caballero.")
    p.haz(.decir(a))
    #expect(p.criaturas(1).isEmpty && p.cuerpo(p.criaturas(0)[0]).p == 3)
}
@Test func agreement() {
    let p = mesa(["loba", "niña"], ["caballero", "araña"], mano: ["muerto", "negro", "hambre", "nunca", "comer", "quemar", "golpear", "perro"])
    #expect(dice(p, frase(p, "muerto", objeto: "araña")) == "La araña está muerta.")
    #expect(dice(p, frase(p, "muerto", objeto: "caballero")) == "El caballero está muerto.")
    #expect(dice(p, frase(p, "negro", objeto: "loba")) == "La loba es negra.")
    #expect(dice(p, frase(p, "hambre", objeto: "loba")) == "La loba tiene hambre.")
    #expect(dice(p, frase(p, "nunca", objeto: "caballero")) == "El caballero nunca ataca ni bloquea.")
    #expect(dice(p, frase(p, "comer", sujetos: ["loba"], objeto: "caballero")) == "La loba se come al caballero.")
    #expect(dice(p, frase(p, "golpear", .si, sujetos: ["loba"], objeto: "araña")) == "Si la araña ataca, la loba la golpea.")
    #expect(dice(p, frase(p, "muerto", .si, objeto: "caballero")) == "Si el caballero ataca, está muerto.")
    #expect(dice(p, frase(p, "quemar", .siempre, objeto: "araña")) == "Siempre quemo a la araña.")
    #expect(dice(p, frase(p, "perro", .dos, con: ["negro"])) == "Vienen dos perros negros.")
}
@Test func severalOfAKindAreCounted() {
    var p = mesa(["perro", "perro", "loba"], ["perro", "bruja", "bruja"], mano: ["golpear", "muerto"])
    let mias = p.criaturas(0).map(\.id), brujas = p.criaturas(1).filter { cat.fichas[$0.carta].carta.lema == "bruja" }.map(\.id)
    #expect(Lengua.ataque(mias, p) == "Mis dos perros y la loba atacan.")
    #expect(Lengua.ataque([mias[0], mias[2]], p) == "Uno de mis perros y la loba atacan.")
    var f = Frase(carta: 1); f.objeto = .criatura(brujas[0])
    #expect(dice(p, f) == "Una de tus brujas está muerta.")
    f = Frase(carta: 0); f.sujetos = [mias[2]]; f.objeto = .criatura(brujas[0])
    #expect(dice(p, f) == "La loba golpea a una de tus brujas.")
    p.mesa.removeAll { $0.de == 1 }
    #expect(Lengua.ataque(mias, p) == "Los dos perros y la loba atacan.")
}
@Test func smallWordsInTheirPlaces() {
    let p = mesa(["loba", "perro", "perro"], ["caballero", "árbol"], mano: ["comer", "quemar", "enfermo", "dormir", "dar", "llamar", "fuego"])
    #expect(dice(p, frase(p, "comer", .siempre, sujetos: ["loba"], objeto: "caballero")) == "La loba siempre se come al caballero.")
    #expect(dice(p, frase(p, "quemar", objeto: "árbol")) == "Quemo el árbol.")
    #expect(dice(p, frase(p, "enfermo", .si, objeto: "caballero")) == "Si el caballero ataca, se pone enfermo.")
    #expect(dice(p, frase(p, "dormir", objeto: "caballero")) == "El caballero se duerme.")
    #expect(dice(p, frase(p, "llamar", .dos)) == "Llamo a los vecinos dos veces.")
    let perros = p.criaturas(0).filter { cat.fichas[$0.carta].carta.lema == "perro" }.map(\.id)
    var f = Frase(carta: 4); f.sujetos = [perros[0]]; f.objeto = .criatura(perros[1])
    #expect(dice(p, f) == "Uno de mis perros le da su fuerza al otro.")
    #expect(!p.puedeAtacar(p.criaturas(1).last!))
}
@Test func aPromiseIsKeptWhenItsCreatureAttacks() {
    var p = mesa(["loba"], ["perro"], mano: ["golpear"])
    p.haz(.decir(frase(p, "golpear", .si, sujetos: ["loba"], objeto: "perro")))
    #expect(p.trampas.count == 1 && p.criaturas(1).count == 1)
    p.haz(.pasar)
    let perro = p.criaturas(1)[0].id, mano = p.jugadores[0].mano.count
    p.haz(.atacar([perro]))
    #expect(p.criaturas(1).isEmpty && p.trampas.isEmpty && p.jugadores[0].mano.count == mano + 1)
}
@Test func theCatHasSevenLives() {
    var p = mesa([], ["gato"], mano: Array(repeating: "fuego", count: 7))
    for n in 1...7 {
        var f = Frase(carta: 0); f.objeto = .criatura(p.criaturas(1)[0].id); p.haz(.decir(f))
        #expect(p.criaturas(1).count == (n < 7 ? 1 : 0))
    }
}
@Test func habitsOutliveTheirVictim() {
    var p = mesa(["jabalí"], ["perro", "niña"], mano: ["morder"])
    p.haz(.decir(frase(p, "morder", .siempre, sujetos: ["jabalí"], objeto: "perro")))
    #expect(p.criaturas(1).count == 1)
    p.haz(.pasar); p.haz(.pasar)
    #expect(p.criaturas(1).filter { cat.fichas[$0.carta].carta.lema == "niña" }.isEmpty)
}
@Test func matchesEnd() {
    let s = Simulacion.corre(cat, 40)
    #expect(s.partidas >= 38 && s.turnos / s.partidas < 40)
}
/// Every number a card promises is one the engine carries out.
@Test func numbersInTheTextAreTheNumbersInTheRules() {
    let palabras = [1: "una", 2: "dos", 3: "tres", 4: "cuatro"]
    for c in col.cartas { for e in c.efectos ?? [] {
        if let n = e.n, e.haz != .busca || n > 1 { #expect(c.regla.es.contains(palabras[n]!) || c.regla.es.contains("un ") || c.regla.es.contains("su hijo"), "\(c.lema)") }
        if let x = e.p, let y = e.t { #expect(c.regla.es.contains(x < 0 ? "\(x)/\(y)" : "+\(x)/+\(y)"), "\(c.lema)") }
    } }
}
