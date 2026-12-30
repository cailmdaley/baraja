@testable import Baraja
@testable import BarajaVista
import Foundation
import Testing

@Test func constructedDeckPrioritizesFreshCopiesAndBuildsFortyCards() {
    let colJugador: [Ejemplar] = [
        Ejemplar("loba", gastada: true),
        Ejemplar("loba", gastada: false),
        Ejemplar("loba", gastada: false),
        Ejemplar("perro", gastada: true),
        Ejemplar("oso", gastada: false),
    ]
    let m = MazoGuardado(nombre: "Prueba", cartas: ["loba", "loba", "loba", "perro", "oso"])
    let ks = m.claves(coleccion: colJugador)
    // Two fresh copies of loba go first, the third uses the worn copy.
    #expect(ks == ["loba", "loba", "loba*", "perro*", "oso"])
    #expect(m.cuantasGastadas(coleccion: colJugador) == 2)
    #expect(m.copiasGastadas(de: "loba", coleccion: colJugador) == 1)

    // Restoring the worn loba in the collection immediately heals it in the deck.
    var restaurada = colJugador
    restaurada[0].gastada = false
    #expect(m.claves(coleccion: restaurada) == ["loba", "loba", "loba", "perro*", "oso"])
    #expect(m.cuantasGastadas(coleccion: restaurada) == 1)

    // Colorless-only deck still builds 40 cards with lands, reports 0 colors, and enforces 4-copy validity.
    let artefactos = (0..<23).map { _ in Ejemplar("espada", gastada: false) }
    let mArt = MazoGuardado(nombre: "Espadas", cartas: Array(repeating: "espada", count: 23))
    #expect(!mArt.vale, "23 copies of one card must fail 4-copy validation")
    let armado = mArt.construido(cat, coleccion: artefactos, semilla: 7)
    #expect(armado.cartas.count == 40 && armado.lugares.map(\.n).reduce(0, +) == 17 && armado.colores.isEmpty)

    // Mono-color deck reports 1 color (never fabricating a phantom second color).
    let verdes = ["loba", "perro", "oso", "caballo", "madre", "comer"].flatMap { Array(repeating: $0, count: 4) }.prefix(23)
    let colVerde = verdes.map { Ejemplar($0, gastada: false) }
    let mVerde = MazoGuardado(nombre: "", cartas: Array(verdes))
    #expect(mVerde.vale && mVerde.coloresActuales(cat) == [.verde])
    #expect(mVerde.construido(cat, coleccion: colVerde, semilla: 5).colores == [.verde])
    #expect(MazoGuardado.nombreSugerido(para: Array(verdes), cat) == "El campo")
    // Clamping copiasGastadas when deck has unowned copies.
    #expect(MazoGuardado(nombre: "X", cartas: ["loba", "loba", "loba"]).copiasGastadas(de: "loba", coleccion: [Ejemplar("loba", gastada: true)]) == 1)
}

@Test func suggestedDeckRespectsFourCopyCapAndColorFilter() {
    // Simulate 3 drafts worth of owned copies, including >4 copies of some commons.
    let m = Memoria()
    var coleccion: [Ejemplar] = []
    for s in 1...4 {
        var d = Draft(cat, col.medidas, m, semilla: UInt64(s))
        while !d.acabado { d.toma(d.sugiere(cat, col.medidas), gastada: d.tomas.count % 9 == 0, cat, col.medidas, m) }
        coleccion += d.tomas.map { Ejemplar($0.lema, gastada: $0.gastada) }
    }
    // Add 8 extra copies of loba to verify the 4-copy constructed cap.
    for _ in 0..<8 { coleccion.append(Ejemplar("loba", gastada: false)) }

    let sugerido = MazoGuardado.sugiere(de: coleccion, cat, col.medidas)
    #expect(sugerido.count == Draft.palabras)
    var cuenta: [String: Int] = [:]
    for l in sugerido { cuenta[l, default: 0] += 1 }
    #expect(cuenta.values.allSatisfy { $0 <= MazoGuardado.limiteCopias })

    let verdeNegro = MazoGuardado.sugiere(de: coleccion, colores: [.verde, .negro], cat, col.medidas)
    #expect(verdeNegro.count == Draft.palabras)
    let mazo = MazoGuardado(nombre: MazoGuardado.nombreSugerido(para: verdeNegro, cat), cartas: verdeNegro)
    let armado = mazo.construido(cat, coleccion: coleccion, semilla: 3)
    #expect(armado.cartas.count == 40 && armado.colores.count == 2)
}

@Test func estadisticasComputesExactAlsaWithWheelsGihIwdAndLanguageFunnel() {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var mem = Memoria()
    var d = Draft(cat, col.medidas, mem, semilla: 42, ahora: t0)
    while !d.acabado {
        let pick = d.sugiere(cat, col.medidas)
        d.toma(pick, gastada: d.tomas.count == 0, cat, col.medidas, mem, ahora: t0.addingTimeInterval(Double(d.tomas.count * 15)))
    }
    let coleccion = d.tomas.map { Ejemplar($0.lema, gastada: $0.gastada) }

    // Verify wheel tracking on pack 1 pick 1 (index 0) vs pack 1 pick 9 (index 8).
    let p1p1 = d.tomas[0]
    let p1p9 = d.tomas[8]
    let wheeled = Set(p1p9.habia)
    #expect(!wheeled.isEmpty && wheeled.isSubset(of: Set(p1p1.habia)))

    // Create 3 synthetic matches with known drawn/not-drawn cards (including a worn key `lema*`).
    let spells = Array(Set(d.mazo.map { d.tomas[$0].lema })).sorted()
    let cardA = spells[0], cardB = spells[1]
    let mazoMatch = [cardA + "*", cardB] + Array(spells.dropFirst(2)) + Array(repeating: "campo", count: 17)
    let r1 = Resultado(mios: [.verde, .negro], suyos: [.rojo, .blanco], nivel: .normal, gana: true, turnos: 16, vida: 14, vidaRival: 0, como: "Sin vida", mazo: mazoMatch, mazoRival: mazoMatch, robadas: [cardA + "*"], dichas: [cardA], draftSemilla: d.semilla)
    let r2 = Resultado(mios: [.verde, .negro], suyos: [.azul, .blanco], nivel: .normal, gana: true, turnos: 18, vida: 9, vidaRival: 0, como: "Sin vida", mazo: mazoMatch, mazoRival: mazoMatch, robadas: [cardA, cardB], dichas: [cardA], draftSemilla: d.semilla)
    let r3 = Resultado(mios: [.verde, .negro], suyos: [.rojo, .azul], nivel: .difícil, gana: false, turnos: 20, vida: 0, vidaRival: 6, como: "Sin vida", mazo: mazoMatch, mazoRival: mazoMatch, robadas: [cardB], dichas: [cardB], draftSemilla: d.semilla)

    // Seed Spanish responses spanning all stages.
    let rs: [Respuesta] = [
        Respuesta(carta: cardA, clase: Respuesta.jugada, pedida: cardA, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: t0),
        Respuesta(carta: cardA, clase: Respuesta.reconoce, pedida: cardA, dada: cardA, bien: true, deMemoria: false, intento: 1, frase: "audio", cuando: t0),
        Respuesta(carta: cardB, clase: Respuesta.jugada, pedida: cardB, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: t0),
        Respuesta(carta: cardB, clase: Respuesta.reconoce, pedida: cardB, dada: "mal", bien: false, deMemoria: false, intento: 1, frase: "audio", cuando: t0),
    ]
    for x in rs { mem.anota(x) }

    let stats = Estadisticas(cat: cat, medidas: col.medidas, coleccion: coleccion, drafts: [d], partidas: [r1, r2, r3], respuestas: rs, memoria: mem, ahora: t0.addingTimeInterval(600))

    // Card A: in deck 3 games, drawn in 2 wins (GIH WR = 100%), not drawn in 1 loss (GND WR = 0%) => IWD = +100.0, Cast rate = 100%.
    let stA = stats.porLema[cardA]!
    #expect(stA.gp == 3 && stA.gih == 2 && stA.gnd == 1)
    #expect(stA.gihWR == 1.0 && stA.gndWR == 0.0 && stA.iwd == 100.0 && stA.tasaUso == 1.0)

    // Card B: in deck 3 games, drawn in 1 win & 1 loss (GIH WR = 50%), not drawn in 1 win (GND WR = 100%) => IWD = -50.0.
    let stB = stats.porLema[cardB]!
    #expect(stB.gp == 3 && stB.gih == 2 && stB.gnd == 1)
    #expect(stB.gihWR == 0.5 && stB.gndWR == 1.0 && stB.iwd == -50.0 && stB.tasaUso == 0.5)

    // Unplayed card must report nil (rendered as "—"), never 0%.
    let unplayed = stats.cartas.first { $0.gp == 0 && $0.vistas == 0 }!
    #expect(unplayed.gpWR == nil && unplayed.gihWR == nil && unplayed.iwd == nil && unplayed.alsa == nil && unplayed.ata == nil)

    // Draft summary links the 3 matches (2-1), tracks exact wheel set on P1P1, and matches bot 100%.
    #expect(stats.drafts.count == 1)
    let dr = stats.drafts[0]
    #expect(dr.partidas == 3 && dr.ganadas == 2 && dr.acuerdoBot == 1.0)
    #expect(dr.picks[0].rueda == wheeled)

    // ALSA on a card that wheeled in P1P1 must reflect pick 9 (not pick 1) for that pack.
    let wheeledCard = p1p9.habia[0]
    let stW = stats.porLema[wheeledCard]!
    #expect(stW.vistas >= 1 && (stW.alsa ?? 0) > 1.0)

    // Color pair VN has 3 games, 2 wins; recent streak is -1 (loss after 2 wins), NOT -1 summed across all losses.
    let vn = stats.parejas.first { $0.id == "NV" }!
    #expect(vn.partidas == 3 && vn.ganadas == 2)
    #expect(stats.partidas.racha == -1)

    // Verify win streak breaks properly at an intervening loss: [W, L, W, W] => +2 (not +3).
    let statsRacha = Estadisticas(cat: cat, medidas: col.medidas, coleccion: [], drafts: [], partidas: [r1, r3, r1, r2], respuestas: [], memoria: Memoria())
    #expect(statsRacha.partidas.racha == 2)

    // Language funnel buckets are mutually exclusive and sum to all draftable words.
    let l = stats.lengua
    #expect(l.nuevas + l.etapa1 + l.etapa2 + l.etapa3 + l.seguras == l.draftables)
    #expect(l.dificiles.contains { $0.carta.lema == cardB })
}

@Test func legacyResultadoJsonWithoutProvenanceFieldsDecodesCleanly() throws {
    let legacy = #"{"como":"Sin vida","cuando":"2026-12-29T20:00:00Z","dichas":["loba"],"gana":true,"mazo":["loba","campo"],"mazoRival":["perro","campo"],"mios":[4,2],"nivel":0,"robadas":["loba"],"suyos":[3,0],"turnos":12,"vida":15,"vidaRival":0}"#
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
    let r = try dec.decode(Resultado.self, from: Data(legacy.utf8))
    #expect(r.gana && r.draftSemilla == nil && r.mazoId == nil)
}

@Test @MainActor func constructedDeckPlaysThroughToCompletionAndRecordsStats() async {
    let dir = NSTemporaryDirectory() + "baraja-mazo-test-\(UUID().uuidString)"
    setenv("BARAJA_DIARIO", dir, 1)
    defer { unsetenv("BARAJA_DIARIO"); try? FileManager.default.removeItem(atPath: dir) }
    let t = Taller(pinta: false); t.callado = true
    // Finish 2 quick simulated drafts to populate the player's collection.
    for _ in 0..<2 {
        let s = Sala(t, nuevo: true)
        while s.fase != .mazo { s.paso() }
    }
    #expect(t.coleccionJugador.count == 84 && t.diario.drafts.count == 2)

    let cartas = MazoGuardado.sugiere(de: t.coleccionJugador, cat, t.medidas)
    let mazo = MazoGuardado(nombre: "Mi primer mazo", cartas: cartas)
    t.guardaMazo(mazo)
    #expect(t.mazosGuardados.count == 1 && t.diario.mazos.count == 1)

    let e = Encuentro(t, mazo: mazo, nivel: .fácil, semilla: 17, ritmo: 0)
    var quejas: [String] = []
    e.queja = { quejas.append($0) }
    e.empieza()
    let ok = await Piloto(e).juega()
    e.deja()
    #expect(ok && quejas.isEmpty && e.resultado != nil)
    #expect(e.resultado?.mazoId == mazo.id)

    let stats = t.estadisticas()
    let rec = stats.record(para: mazo)
    #expect(rec.partidas == 1 && stats.partidas.total == 1)

    // Saving a deck with a blank name falls back to the suggested color name.
    let sinNombre = MazoGuardado(nombre: "   ", cartas: cartas)
    t.guardaMazo(sinNombre)
    let guardado = t.mazosGuardados.first { $0.id == sinNombre.id }!
    #expect(!guardado.nombre.trimmingCharacters(in: .whitespaces).isEmpty)
    // A newly imported/created deck must NOT false-match matches played with another deck or draft.
    #expect(t.estadisticas().record(para: guardado).partidas == 0)

    // Verify worn copies left in the library at match end are NOT falsely logged as drawn (`robadas`).
    let wornDeck = MazoGuardado(nombre: "Gastadas", cartas: cartas)
    t.diario.coleccion = t.diario.coleccion.map { var x = $0; x.gastada = true; return x }
    t.recargaDiario()
    let eWorn = Encuentro(t, mazo: wornDeck, nivel: .fácil, semilla: 31, ritmo: 0)
    eWorn.empieza()
    let okWorn = await Piloto(eWorn).juega()
    eWorn.deja()
    #expect(okWorn)
    if let res = eWorn.resultado {
        let undrawnCount = eWorn.p.jugadores[0].mazo.count
        #expect(res.robadas.count == res.mazo.count - undrawnCount, "drawn count must equal total deck minus remaining library even for worn keys")
    }

    // Post-draft deck swaps in `Sala.cambia` propagate live into `t.estadisticas().drafts`.
    if var d = t.diario.draft, d.acabado, let quitar = d.mazo.first, let meter = d.tomas.indices.first(where: { !d.mazo.contains($0) }) {
        d.mazo.remove(quitar); d.mazo.insert(meter)
        t.actualizaDraft(d)
        let drStats = t.estadisticas().drafts.first { $0.id == d.semilla }!
        #expect(drStats.draft.mazo.contains(meter) && !drStats.draft.mazo.contains(quitar))
    }
}

@Test func invariantWordsStayAtStageTwoAndNeverMislabelAsStageThree() {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var mem = Memoria()
    // Advance `dinero` (invariant noun, tieneForma == false) through Stage 1 & Stage 2.
    mem.anota(Respuesta(carta: "dinero", clase: Respuesta.jugada, pedida: "el dinero", dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: t0))
    mem.anota(Respuesta(carta: "dinero", clase: Respuesta.reconoce, pedida: "el dinero", dada: "el dinero", bien: true, deMemoria: false, intento: 1, frase: "audio", cuando: t0))
    mem.anota(Respuesta(carta: "dinero", clase: Respuesta.palabra, pedida: "el dinero", dada: "el dinero", bien: true, deMemoria: true, intento: 1, frase: "", cuando: t0 + 86_400))
    let st = Estadisticas(cat: cat, medidas: col.medidas, coleccion: [], drafts: [], partidas: [], respuestas: [], memoria: mem, ahora: t0 + 86_500)
    // Stability is still < 4d, so it must sit in etapa2 (NOT etapa3) and sum cleanly.
    #expect(st.lengua.etapa3 == 0 && st.lengua.etapa2 == 1)
    #expect(st.lengua.nuevas + st.lengua.etapa1 + st.lengua.etapa2 + st.lengua.etapa3 + st.lengua.seguras == st.lengua.draftables)
}
