@testable import Baraja
import Foundation
import Testing

private func en(_ p: Partida, _ f: Frase) -> String { Lengua.english(p.dicha(f, 0), p) }

@Test func english() {
    let p = mesa(["perro", "loba", "niña"], ["caballero", "araña"], mano: ["morder", "negro", "muerto", "hambre", "comer", "golpear", "quemar", "perro", "lluvia", "dormir", "dar", "espada", "crecer"])
    #expect(en(p, frase(p, "morder", sujetos: ["perro"], objeto: "caballero", con: ["negro"])) == "The black dog bites the knight.")
    #expect(en(p, frase(p, "morder", sujetos: ["perro", "loba"], objeto: "caballero")) == "The dog and the she-wolf bite the knight.")
    #expect(en(p, frase(p, "golpear", .si, sujetos: ["loba"], objeto: "caballero")) == "If the knight attacks, the she-wolf hits him.")
    #expect(en(p, frase(p, "muerto", .si, objeto: "araña")) == "If the spider attacks, it is dead.")
    #expect(en(p, frase(p, "quemar", .siempre, objeto: "araña")) == "I always burn the spider.")
    #expect(en(p, frase(p, "perro", .dos, con: ["negro"])) == "Two black dogs come.")
    #expect(en(p, frase(p, "lluvia", .siempre)) == "It always rains.")
    #expect(en(p, frase(p, "hambre", objeto: "loba")) == "The she-wolf is hungry.")
    #expect(en(p, frase(p, "dar", sujetos: ["niña"], objeto: "loba")) == "The girl gives the she-wolf her strength.")
    #expect(en(p, frase(p, "comer", sujetos: ["loba"], objeto: "araña")) == "The she-wolf eats the spider.")
    #expect(en(p, frase(p, "crecer", objeto: "niña")) == "The girl grows.")
    #expect(en(p, frase(p, "espada", objeto: "niña")) == "The girl has a sword.")
    let q = mesa(["perro", "perro", "loba"], ["perro", "árbol"], mano: ["dar", "enfermo", "dormir", "quemar"]), perros = q.criaturas(0).map(\.id)
    var f = Frase(carta: 0); f.sujetos = [perros[0]]; f.objeto = .criatura(perros[1])
    #expect(en(q, f) == "One of my dogs gives the other its strength.")
    #expect(Lengua.attacks(Array(perros), q) == "My two dogs and the she-wolf attack." && Lengua.ataque(perros, q) == "Mis dos perros y la loba atacan.")
    #expect(en(q, frase(q, "enfermo", .si, objeto: "árbol")) == "If the tree attacks, it gets sick.")
    #expect(en(q, frase(q, "dormir", objeto: "árbol")) == "The tree falls asleep." && dice(q, frase(q, "quemar", objeto: "árbol")) == "Quemo el árbol.")
    for c in col.cartas where c.dice != nil { #expect(Lengua.dichos[c.lema] != nil, "\(c.lema)") }
}
/// Every sentence of whole matches can be put into English, and offers its right form among the ones to choose from.
@Test func everySentenceHasItsFormsAndItsEnglish() {
    let r = Rival()
    for s in 1...3 {
        var p = Simulacion(cat).partida(UInt64(s)), n = 0
        while n < 600 {
            if case .fin = p.espera { break }
            for f in r.frases(p, p.decide, rapidas: false, todas: true) {
                let d = p.dicha(f, p.decide), ps = Lengua.piezas(d, p)
                for x in ps where x.prueba != nil {
                    #expect(x.opciones.contains(x.texto), "\(Lengua.une(ps))")
                    for o in x.opciones where o != x.texto { #expect(!Lengua.explica(x, dijo: o).isEmpty) }
                }
                #expect(!Lengua.english(d, p).contains("{") && !Lengua.borrador(d, p).isEmpty)
            }
            p.haz(r.decide(p)); n += 1
        }
    }
}
@Test func wrongFormsSayWhatTheySay() {
    let p = mesa(["perro", "loba"], ["caballero"], mano: ["morder", "negro"])
    let f = frase(p, "morder", sujetos: ["perro", "loba"], objeto: "caballero"), ps = Lengua.piezas(p.dicha(f, 0), p)
    let v = ps.first { $0.texto == "muerden" }!
    #expect(Lengua.explica(v, dijo: "muerdo", objeto: "the knight") == "*Muerdo* is “I bite”. Are you going to bite the knight yourself?")
    #expect(Lengua.explica(v, dijo: "muerde").contains("El perro y la loba"))
    let n = Lengua.piezas(p.dicha(frase(p, "negro", objeto: "loba"), 0), p).last!
    #expect(Lengua.explica(n, dijo: "negro") == "*Negro* is masculine, and *loba* is feminine.")
}
@Test func eatingWithAnAdjectiveKeepsIt() {
    let p = mesa(["jabalí"], ["niña"], mano: ["comer", "negro"])
    #expect(dice(p, frase(p, "comer", .siempre, sujetos: ["jabalí"], objeto: "niña", con: ["negro"])) == "El jabalí negro siempre se come a la niña.")
}
@Test func cluesAreTrueAndLeaveOne() {
    /// Every clue is true, together they leave one place, and none is there for nothing.
    func revisa(_ a: Acertijo, _ que: String) {
        let todas = Set(a.casillas.indices.filter { a.casillas[$0].posible }), hay = a.pistas.reduce(todas) { $0.intersection($1.vale) }
        #expect(hay == [a.buena] && (1...2).contains(a.pistas.count), "\(que) \(a.pistas.map(\.es))")
        for q in a.pistas {
            #expect(q.vale.contains(a.buena))
            if a.pistas.count > 1 { #expect(q.vale.count > 1) }
            // Said back in other words: the sentence itself against the card.
            let x = a.casillas[a.buena], k = cat[x.carta].carta
            for (m, color) in ["blanco", "azul", "negro", "rojo", "verde"].enumerated() where q.es == "Es de color \(color)." { #expect(x.colores & 1 << UInt8(m) != 0) }
            if q.es == "Vuela." { #expect(x.rasgos.contains(.vuela)) }
            if q.es == "Es un animal." { #expect(k.subtipo == "animal") }
            if q.es.contains("debajo d") { let s = a.casillas[a.buena - a.columnas]; #expect(s.vista && (q.es.contains(Lengua.nombre(cat[s.carta].carta)) || q.es.contains(cat[s.carta].carta.lema))) }
            if q.es.contains("a la derecha d") { let s = a.casillas[a.buena - 1]; #expect(s.vista && (q.es.contains(Lengua.nombre(cat[s.carta].carta)) || q.es.contains(cat[s.carta].carta.lema))) }
        }
    }
    var vistas = [String: Int]()
    for s in 0..<400 {
        let nivel = s % 3 + 1
        let d = Acertijo.dónde(cat, pide: cat.indice["loba"]!, mazo: ["perro", "mar", "llave", "pez"].map { cat.indice[$0]! }, nivel: nivel, semilla: UInt64(s))
        #expect(d.casillas[d.buena].carta == cat.indice["loba"]! && d.casillas.filter(\.vista).count == 3); revisa(d, "dónde")
        var p = Simulacion(cat).partida(UInt64(s)), n = 0
        while n < 10 + s % 60 { if case .fin = p.espera { break }; p.haz(Rival().decide(p)); n += 1 }
        for a in [Acertijo.qué(p, a: 1, nivel: nivel, semilla: UInt64(s)), Acertijo.quién(p, a: 1, nivel: nivel, semilla: UInt64(s))] { if let a { revisa(a, "en la mesa"); for q in a.pistas { vistas["\(nivel) \(q.es)", default: 0] += 1 } } }
    }
    #expect(vistas.count > 60, "clues are varied")
}
@Test func memoryGrowsWithGapsAndShrinksWithMisses() {
    let t0 = Date(timeIntervalSince1970: 0), día = 86400.0
    func r(_ bien: Bool, _ d: Double, _ memoria: Bool = false) -> Respuesta { Respuesta(carta: "loba", clase: "artículo", pedida: "la", dada: bien ? "la" : "el", bien: bien, deMemoria: memoria, intento: 1, frase: "", cuando: t0 + d * día) }
    var m = Memoria([r(true, 0)])
    #expect(m.desgaste("loba", t0) == 0 && m.desgaste("perro", t0) == 0.3)
    #expect(abs(m.recuerda("loba", t0 + día)! - exp(-1)) < 1e-9)
    let s0 = m.palabras["loba"]!.estabilidad
    m.anota(r(true, 0.001)); let s1 = m.palabras["loba"]!.estabilidad   // at once: teaches almost nothing
    m.anota(r(true, 2)); let s2 = m.palabras["loba"]!.estabilidad
    #expect(s1 < s0 * 1.05 && s2 > s1 * 2)
    m.anota(r(false, 3)); #expect(m.palabras["loba"]!.estabilidad < s2 && m.desgaste("loba", t0 + 3 * día) == 0.5)
    #expect(Memoria([r(true, 0), r(true, 2, true)]).palabras["loba"]!.estabilidad > Memoria([r(true, 0), r(true, 2)]).palabras["loba"]!.estabilidad)
}
@Test func inkByHeartOnceATurn() {
    var p = mesa([], [], mano: [])
    p.haz(.tinta); p.haz(.tinta); #expect(p.jugadores[0].tinta == 1)
    p.haz(.pasar); p.haz(.pasar); p.haz(.tinta); #expect(p.jugadores[0].tinta == 2)
}
/// A match played again from its decisions is the same match.
@Test func aMatchCanBeResumed() throws {
    let m = Simulacion(cat).mazo(.verde, .negro, semilla: 3), s = Simulacion(cat).mazo(.rojo, .azul, semilla: 4), r = Rival(.fácil)
    var p = Partida(cat, [m, s], empieza: 1, semilla: 9), q = p, a: [Accion] = []
    for _ in 0..<60 { if case .fin = p.espera { break }; let x = r.decide(p); a.append(x); p.haz(x) }
    for x in try JSONDecoder().decode([Accion].self, from: JSONEncoder().encode(a)) { q.haz(x) }
    #expect(p.turno == q.turno && p.jugadores[0].mano == q.jugadores[0].mano && p.jugadores[1].vida == q.jugadores[1].vida && p.mesa.map(\.id) == q.mesa.map(\.id))
}
@Test func easierRivalsWinLess() {
    func gana(_ n: Rival.Nivel) -> Double {
        var g = 0; let rs = [Rival(), Rival(n)], total = 60
        for k in 0..<total {
            var p = Partida(cat, [Simulacion(cat).mazo(Mana(rawValue: k % 5)!, Mana(rawValue: (k + 1) % 5)!, semilla: UInt64(k)), Simulacion(cat).mazo(Mana(rawValue: (k + 2) % 5)!, Mana(rawValue: (k + 3) % 5)!, semilla: UInt64(k + 999))], empieza: k % 2, semilla: UInt64(k)), n = 0
            while n < 1500 { if case .fin(let w) = p.espera { g += w == 1 ? 1 : 0; break }; p.haz(rs[p.decide].decide(p)); n += 1 }
        }
        return Double(g) / Double(total)
    }
    let f = gana(.fácil), n = gana(.normal); print("easy wins \(f), normal \(n)")
    #expect(f < 0.35 && n < 0.5 && f < n)
}
@Test func maestroTacticsAmbushBlockAndDeathtouchBite() {
    // 1) Ambush block: rival attacks with a 4/3 oso; maestro holds a 2/2 perro and `fuerte` (+4/+4) with green mana open.
    var p = mesa(["oso"], ["perro"], mano: [])
    p.jugadores[1].mano = [cat.indice["fuerte"]!]
    p.jugadores[1].lugares = [Lugar(carta: cat.indice["campo"]!)]
    p.haz(.atacar([p.criaturas(0)[0].id]))
    #expect(p.espera == .bloquear && p.decide == 1)
    let maestro = Rival(.maestro)
    let blockAction = maestro.decide(p)
    guard case .bloquear(let bs) = blockAction, bs.count == 1 else {
        Issue.record("expected maestro to ambush-block 4/3 with 2/2 while holding fuerte, got \(blockAction)"); return
    }
    p.haz(blockAction)
    #expect(p.espera == .prioridad(.bloqueo))
    if p.decide == 0 { p.haz(.pasar) }
    let trickAction = maestro.decide(p)
    guard case .decir(let f) = trickAction, p.cat[p.jugadores[1].mano[f.carta]].carta.lema == "fuerte" else {
        Issue.record("expected maestro to cast fuerte in combat, got \(trickAction)"); return
    }
    p.haz(trickAction)
    while case .prioridad = p.espera { p.haz(.pasar) }
    #expect(p.criaturas(0).isEmpty && p.criaturas(1).count == 1, "oso should die and perro survive")

    // 2) Deathtouch bite: opponent has 7/6 jabalí; maestro has two 2/2s and a 1/1 asesino (deathtouch) + morder.
    var q = mesa(["perro", "perro", "asesino"], ["jabalí"], mano: ["morder"])
    q.jugadores[0].lugares = [Lugar(carta: cat.indice["campo"]!), Lugar(carta: cat.indice["cueva"]!)]
    let biteAction = maestro.decide(q)
    guard case .decir(let bf) = biteAction, q.cat[q.jugadores[0].mano[bf.carta]].carta.lema == "morder",
          let subj = bf.sujetos.first, let si = q.indice(subj), q.cat[q.mesa[si].carta].carta.lema == "asesino" else {
        Issue.record("expected maestro to bite jabalí with deathtouch asesino, got \(biteAction)"); return
    }
}
@Test func maestroStrongerThanDificil() {
    let maestro = Rival(.maestro), dificil = Rival(.difícil)
    var ganaM = 0, total = 0
    for s in 1...15 {
        let m0 = Simulacion(cat).mazo(Mana(rawValue: s % 5)!, Mana(rawValue: (s + 2) % 5)!, semilla: UInt64(s * 17))
        let m1 = Simulacion(cat).mazo(Mana(rawValue: (s + 1) % 5)!, Mana(rawValue: (s + 3) % 5)!, semilla: UInt64(s * 31 + 7))
        for lado in 0...1 {
            let rs = lado == 0 ? [maestro, dificil] : [dificil, maestro]
            var p = Partida(cat, lado == 0 ? [m0, m1] : [m1, m0], empieza: lado, semilla: UInt64(s * 97 + lado))
            var pasos = 0
            while pasos < 1500, p.turno < 80 {
                if case .fin(let g) = p.espera { if let g { total += 1; if g == lado { ganaM += 1 } }; break }
                p.haz(rs[p.decide].decide(p)); pasos += 1
            }
        }
    }
    print("maestro vs difícil (30 mirrored): \(ganaM)/\(total)")
    #expect(total == 30 && ganaM >= 16)
}
@Test func artifactsStayOnBoardAndCrownMoves() {
    var p = mesa(["perro"], ["loba"], mano: ["pan", "llave", "espejo", "corona"])
    let perro = p.criaturas(0)[0].id
    // Cast pan: gains 3 life, draws 1, AND stays on the battlefield.
    p.haz(.decir(frase(p, "pan")))
    #expect(p.jugadores[0].vida == 23 && p.mesa.contains { cat[$0.carta].carta.lema == "pan" && $0.de == 0 })
    // Cast llave: makes perro unblockable, draws 1, AND stays on the battlefield.
    p.haz(.decir(frase(p, "llave", objeto: "perro")))
    #expect(p.cuerpo(p.mesa[p.indice(perro)!]).r.contains(.escurre) && p.mesa.contains { cat[$0.carta].carta.lema == "llave" && $0.de == 0 })
    // Cast espejo: creates copy token AND stays on the battlefield.
    p.haz(.decir(frase(p, "espejo", objeto: "perro")))
    #expect(p.criaturas(0).count == 2 && p.mesa.contains { cat[$0.carta].carta.lema == "espejo" && $0.de == 0 })
    // Cast corona: enters on player 0's board; when rival hits player 0, corona moves to player 1's board.
    p.haz(.decir(frase(p, "corona")))
    #expect(p.corona == 0 && p.mesa.contains { cat[$0.carta].carta.lema == "corona" && $0.de == 0 })
    let loba = p.criaturas(1)[0].id
    p.hiere(.jugador(0), 2, por: loba)
    #expect(p.corona == 1 && p.mesa.contains { cat[$0.carta].carta.lema == "corona" && $0.de == 1 })
}
@Test func noPriorityHoldWithoutOpenManaAndNoDoubleLand() {
    var p = mesa(["perro"], ["loba"], mano: ["fuerte", "no", "fuego", "adiós", "araña", "campo", "bosque"])
    // Playing a second land in the same turn is rejected by the rules engine.
    p.jugadores[0].lugares = []
    let iCampo = p.jugadores[0].mano.firstIndex(of: cat.indice["campo"]!)!
    p.haz(.ir(iCampo))
    #expect(p.jugadores[0].lugares.count == 1 && p.jugadores[0].haIdo)
    let iBosque = p.jugadores[0].mano.firstIndex(of: cat.indice["bosque"]!)!
    p.haz(.ir(iBosque))
    #expect(p.jugadores[0].lugares.count == 1, "second land drop in one turn must be ignored")
    // With all lands tapped and zero ink, player 0 can never respond in any priority window.
    p.jugadores[0].lugares[0].girado = true
    p.jugadores[0].tinta = 0
    for paso in [Partida.Paso.principal, .ataque, .bloqueo, .final] {
        #expect(!p.puedeResponder(0, en: paso))
    }
    p.pila.append(Dicha(id: 99, de: 1, carta: cat.indice["loba"]!))
    for paso in [Partida.Paso.principal, .ataque, .bloqueo, .final] {
        #expect(!p.puedeResponder(0, en: paso))
    }
}
@Test func creatureArrivalsAreVariedAndGrammatical() {
    var p = mesa(["perro", "loba"], ["caballero"], mano: [])
    p.jugadores[0].lugares = [Lugar(carta: cat.indice["bosque"]!), Lugar(carta: cat.indice["playa"]!), Lugar(carta: cat.indice["campo"]!)]
    let criaturas = col.cartas.filter { $0.tipo == "Criatura" && $0.ficha != true }
    for c in criaturas {
        for entrada in Lengua.Entrada.allCases {
            if c.subtipo == "planta", [.llamo, .saleDe, .espera, .conOtra, .dosJuntas].contains(entrada) { continue }
            let v = Lengua.llegada(c, p, 0, entrada, copias: 1, lugar: col.cartas.first { $0.lema == "bosque" }!, comp: p.criaturas(0).first { cat[$0.carta].carta.lema != c.lema } ?? p.criaturas(0)[0])
            #expect(!v.en.isEmpty && v.piezas.contains { $0.prueba != nil }, "\(c.lema) \(entrada)")
            for x in v.piezas where x.prueba != nil {
                #expect(x.opciones.contains(x.texto) && Set(x.opciones).count == x.opciones.count, "\(c.lema) \(entrada): \(x.texto)")
                for o in x.opciones where o != x.texto {
                    #expect(!Lengua.explica(x, dijo: o).isEmpty, "missing hint for \(c.lema) \(entrada) \(o)")
                }
            }
        }
    }
    let loba = col.cartas.first { $0.lema == "loba" }!
    var ultima: Lengua.Entrada? = nil
    var vistas = Set<Lengua.Entrada>()
    for s in 1...40 {
        let v = Lengua.llegada(loba, p, 0, menos: ultima, semilla: UInt64(s * 13))
        #expect(v.entrada != ultima)
        ultima = v.entrada
        vistas.insert(v.entrada)
    }
    #expect(vistas.count >= 10, "expected >= 10 distinct arrival templates for loba, got \(vistas)")
}
@Test func byHeart() {
    let p = mesa(["perro", "loba"], ["murciélago"], mano: ["morder", "caballo"])
    let ps = Lengua.piezas(p.dicha(frase(p, "morder", sujetos: ["perro", "loba"], objeto: "murciélago"), 0), p)
    let a = Dictado("el perro y la loba muerden al murcielago", ps)
    #expect(a.bien && a.acentos == ["murciélago"])
    let b = Dictado("El perro y la loba muerde a la murciélago.", ps)
    #expect(!b.bien && b.fallos.values.sorted() == ["a la", "muerde"])
    #expect(Dictado("un caballo viene", Lengua.piezas(p.dicha(frase(p, "caballo"), 0), p)).bien)
    #expect(Dictado("", ps).fallos.count > 3)
}
/// Every way of going to every place, with forms that can be told apart and a comment for each wrong one.
@Test func journeysAreSaidWell() {
    var p = mesa(["loba", "perro", "perro", "árbol"], ["niña"], mano: []), azar = Azar(s: 5), vistas = Set<String>()
    let sitios = col.cartas.filter { $0.tipo == "Lugar" }
    for (i, c) in sitios.enumerated() {
        p.jugadores[0].lugares = [Lugar(carta: cat.indice[sitios[(i + 3) % sitios.count].lema]!)]
        #expect(Lengua.paraQue[c.lema] != nil)
        for paso in Lengua.Paso.allCases {
            if paso == .tengo { p.jugadores[0].lugares.append(Lugar(carta: cat.indice[c.lema]!)) }
            let v = Lengua.viaje(c, p, 0, paso, de: sitios[(i + 3) % sitios.count], con: Array(p.criaturas(0).prefix(paso == .van ? 2 : 1)), &azar)
            print("\(Lengua.une(v.piezas))   · \(v.en)")
            #expect(v.piezas.contains { $0.prueba != nil })
            for x in v.piezas where x.prueba != nil { #expect(x.opciones.contains(x.texto) && Set(x.opciones).count == x.opciones.count); for o in x.opciones where o != x.texto { #expect(!Lengua.explica(x, dijo: o).isEmpty) } }
        }
        p.jugadores[0].lugares = [Lugar(carta: cat.indice[c.lema]!), Lugar(carta: cat.indice[sitios[(i + 3) % sitios.count].lema]!)]
        for n in 1...4 { for s in 0..<30 { vistas.insert(Lengua.viaje(c, p, 0, nivel: n, menos: .voy, semilla: UInt64(s)).paso.rawValue) } }
    }
    #expect(!vistas.contains("voy") && vistas.count > 9, "\(vistas)")
}
/// Nothing that will be asked is given away while a sentence is being put together.
@Test func draftsGiveNothingAway() {
    let p = mesa(["loba", "perro"], ["caballero"], mano: ["morder", "negro", "fuerte", "hambre", "espada", "comer", "dar", "dormir", "bailar", "nunca"])
    for i in p.jugadores[0].mano.indices {
        let t = Lengua.une(Lengua.borrador(p.dicha(Frase(carta: i), 0), p)).lowercased(); print("BORRADOR \(t)")
        for mala in ["muerde", " es ", "está", "tiene", "come ", " da ", "duerme", "bailan", "ataca ", " una "] { #expect(!t.contains(mala), "\(t)") }
    }
}
