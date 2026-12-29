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
        if let n = e.n, e.haz != .busca || n > 1 {
            #expect(c.regla.es.contains("\(n)") || c.regla.es.contains(palabras[n]!) || c.regla.es.contains("un ") || c.regla.es.contains("su hijo"), "\(c.lema)")
        }
        if let x = e.p, let y = e.t {
            let contadores = x > 1 && x == y && (c.regla.es.contains("\(x) contadores +1/+1") || c.regla.es.contains("\(palabras[x] ?? "") contadores +1/+1"))
            #expect(contadores || c.regla.es.contains(x < 0 ? "\(x)/\(y)" : "+\(x)/+\(y)"), "\(c.lema)")
        }
    } }
}

@Test func stackResolvesLIFOAndSaysPeroAntes() {
    var p = mesa(["loba"], [], mano: ["fuerte"])
    p.cuenta = true
    p.jugadores[1].mano = [cat.indice["fuego"]!]
    p.activo = 1; p.decide = 1
    let loba = p.criaturas(0)[0].id
    var fuego = Frase(carta: 0); fuego.objeto = .criatura(loba)
    p.haz(.decir(fuego))
    #expect(p.pila.count == 1 && p.decide == 0 && p.espera == .prioridad(.principal))
    var fuerte = Frase(carta: 0); fuerte.objeto = .criatura(loba)
    p.haz(.decir(fuerte))
    // Both players now have empty hands -> stack resolves top-down automatically: fuerte (+4/+4) then fuego (2 dmg).
    #expect(p.pila.isEmpty && p.criaturas(0).count == 1 && p.mesa[p.indice(loba)!].daño == 2)
    let dijo = p.sucesos.compactMap { if case .dice(_, let s) = $0 { return s }; return nil }
    #expect(dijo.contains("Pero antes, la loba está fuerte."))
}

@Test func counterWarOnTheStack() {
    var p = mesa([], ["caballero"], mano: ["muerto", "no"])
    p.jugadores[1].mano = [cat.indice["no"]!]
    let cab = p.criaturas(1)[0].id
    var muerto = Frase(carta: 0); muerto.objeto = .criatura(cab)
    p.haz(.decir(muerto))
    #expect(p.pila.count == 1 && p.decide == 1)
    let idMuerto = p.pila[0].id
    var no1 = Frase(carta: 0); no1.objeto = .dicha(idMuerto)
    p.haz(.decir(no1))
    #expect(p.pila.count == 2 && p.decide == 0)
    let idNo1 = p.pila[1].id
    var no2 = Frase(carta: 0); no2.objeto = .dicha(idNo1)
    p.haz(.decir(no2))
    // Player's "¡No!" counters rival's "¡No!", so "muerto" resolves and kills the knight.
    #expect(p.pila.isEmpty && p.criaturas(1).isEmpty)
}

@Test func targetGoneFizzlesInSpanish() {
    var p = mesa(["loba"], ["caballero"], mano: ["morder"])
    p.cuenta = true
    p.jugadores[1].mano = [cat.indice["adiós"]!]
    let loba = p.criaturas(0)[0].id, cab = p.criaturas(1)[0].id
    var morder = Frase(carta: 0); morder.sujetos = [loba]; morder.objeto = .criatura(cab)
    p.haz(.decir(morder))
    #expect(p.decide == 1 && p.pila.count == 1)
    var adios = Frase(carta: 0); adios.objeto = .criatura(cab)
    p.haz(.decir(adios))
    #expect(p.pila.isEmpty && p.criaturas(1).isEmpty && p.jugadores[1].mano.contains(cat.indice["caballero"]!))
    let fallos = p.sucesos.compactMap { if case .noPasa(_, let m) = $0 { return m }; return nil }
    #expect(fallos == ["No pasa nada: el caballero ya no está."])
}

@Test func comerFizzlesWhenTargetPumped() {
    var p = mesa(["loba", "perro"], ["caballero"], mano: ["comer"])
    p.cuenta = true
    p.jugadores[1].mano = [cat.indice["fuerte"]!]
    let loba = p.criaturas(0).first { cat[$0.carta].carta.lema == "loba" }!.id
    let cab = p.criaturas(1)[0].id
    var comer = Frase(carta: 0); comer.sujetos = [loba]; comer.objeto = .criatura(cab)
    p.haz(.decir(comer))
    #expect(p.decide == 1)
    var fuerte = Frase(carta: 0); fuerte.objeto = .criatura(cab)
    p.haz(.decir(fuerte))
    #expect(p.criaturas(1).count == 1)
    let fallos = p.sucesos.compactMap { if case .noPasa(_, let m) = $0 { return m }; return nil }
    #expect(fallos == ["No pasa nada: ahora es demasiado fuerte."])
}

@Test func vivoSavesFromMuertoAndOleReflectsFuego() {
    var p = mesa(["caballero"], [], mano: ["vivo", "olé"])
    p.jugadores[1].mano = [cat.indice["muerto"]!, cat.indice["fuego"]!]
    p.activo = 1; p.decide = 1
    let cab = p.criaturas(0)[0].id
    var muerto = Frase(carta: 0); muerto.objeto = .criatura(cab)
    p.haz(.decir(muerto))
    #expect(p.decide == 0)
    var vivo = Frase(carta: 0); vivo.objeto = .criatura(cab)
    p.haz(.decir(vivo))
    // Let vivo and muerto resolve.
    while !p.pila.isEmpty { p.haz(.pasar) }
    #expect(p.criaturas(0).count == 1 && p.decide == 1)
    // Now rival casts fuego on caballero; player answers with olé and rival takes the 2 damage!
    var fuego = Frase(carta: 0); fuego.objeto = .criatura(cab)
    p.haz(.decir(fuego))
    #expect(p.decide == 0)
    p.haz(.decir(Frase(carta: 0)))
    #expect(p.jugadores[1].vida == 18 && p.mesa[p.indice(cab)!].daño == 0)
}

@Test func flashBlockerAndDespiertoAmbushBeforeBlocks() {
    // 1. Flash in spider before blocks to kill an attacking dragon.
    var p = mesa([], ["dragón"], mano: ["araña"])
    p.activo = 1; p.decide = 1
    let dragon = p.criaturas(1)[0].id
    p.haz(.atacar([dragon]))
    #expect(p.espera == .prioridad(.ataque) && p.decide == 0)
    p.haz(.decir(Frase(carta: 0)))
    #expect(p.espera == .bloquear && p.decide == 0 && p.criaturas(0).count == 1)
    let arana = p.criaturas(0)[0].id
    p.haz(.bloquear([Bloqueo(quien: arana, a: dragon)]))
    #expect(p.criaturas(1).isEmpty)

    // 2. Wake up a tapped bear with despierto before blocks to eat an attacking soldier.
    var q = mesa(["oso"], ["soldado"], mano: ["despierto"])
    let oso = q.criaturas(0)[0].id, soldado = q.criaturas(1)[0].id
    q.mesa[q.indice(oso)!].girada = true
    q.activo = 1; q.decide = 1
    q.haz(.atacar([soldado]))
    #expect(q.espera == .prioridad(.ataque) && q.decide == 0)
    var desp = Frase(carta: 0); desp.objeto = .criatura(oso)
    q.haz(.decir(desp))
    #expect(q.espera == .bloquear && !q.mesa[q.indice(oso)!].girada)
    q.haz(.bloquear([Bloqueo(quien: oso, a: soldado)]))
    #expect(q.criaturas(1).isEmpty && q.criaturas(0).count == 1)
}

@Test func endStepFlashCanAttackNextTurn() {
    var p = mesa([], [], mano: ["ladrón"])
    p.activo = 1; p.decide = 1
    p.haz(.pasar)
    #expect(p.espera == .prioridad(.final) && p.decide == 0)
    p.haz(.decir(Frase(carta: 0)))
    #expect(p.activo == 0 && p.espera == .principal && p.criaturas(0).count == 1)
    #expect(p.puedeAtacar(p.criaturas(0)[0]))
}

@Test func siTrapGoesOnStackAndCanBeAnswered() {
    var p = mesa(["caballero"], [], mano: ["vivo"])
    p.jugadores[1].mano = [cat.indice["muerto"]!]
    p.activo = 1; p.decide = 1
    let cab = p.criaturas(0)[0].id
    var trampa = Frase(carta: 0); trampa.gramatica = .si; trampa.objeto = .criatura(cab)
    p.haz(.decir(trampa))
    // Let the trap resolve onto the table.
    p.haz(.pasar)
    #expect(p.trampas.count == 1)
    // End rival's turn (player has vivo only -> skipped at empty final).
    p.haz(.pasar)
    #expect(p.activo == 0)
    p.haz(.atacar([cab]))
    // Trap sprang onto the stack! Player gets priority to cast vivo before the trap resolves.
    #expect(p.pila.count == 1 && p.decide == 0)
    var vivo = Frase(carta: 0); vivo.objeto = .criatura(cab)
    p.haz(.decir(vivo))
    #expect(p.criaturas(0).count == 1 && p.jugadores[1].vida == 17)
}

@Test func fullControlHoldsOwnPriority() {
    var p = mesa([], ["caballero"], mano: ["fuego", "fuego"])
    let cab = p.criaturas(1)[0].id
    p.haz(.control(0, true))
    var f1 = Frase(carta: 0); f1.objeto = .criatura(cab)
    p.haz(.decir(f1))
    #expect(p.pila.count == 1 && p.decide == 0 && p.espera == .prioridad(.principal))
    var f2 = Frase(carta: 0); f2.objeto = .criatura(cab)
    p.haz(.decir(f2))
    #expect(p.pila.count == 2 && p.decide == 0)
    p.haz(.control(0, false))
    #expect(p.pila.isEmpty && p.criaturas(1).isEmpty)
}

@Test func pensarSaysPiensoAndDrawsWithInk() {
    var p = mesa([], [], mano: ["pensar"])
    #expect(dice(p, Frase(carta: 0)) == "Pienso.")
    let m0 = p.jugadores[0].mazo.count
    p.haz(.decir(Frase(carta: 0)))
    #expect(p.jugadores[0].mano.count == 1 && p.jugadores[0].mazo.count == m0 - 1 && p.jugadores[0].tinta == 1)
}
