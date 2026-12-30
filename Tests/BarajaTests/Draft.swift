@testable import Baraja
@testable import BarajaVista
import Foundation
import Testing

private func carta(_ l: String) -> Carta { cat[cat.indice[l]!].carta }
private func anotada(_ l: String, _ clase: String, _ t: Date, _ bien: Bool = true, _ deMemoria: Bool = true) -> Respuesta {
    Respuesta(carta: l, clase: clase, pedida: l, dada: l, bien: bien, deMemoria: deMemoria, intento: 1, frase: "", cuando: t)
}

@Test func wordsAreSpelledWithTheirArticlesAndAccents() {
    #expect(carta("árbol").juzga("el árbol") == .bien && carta("árbol").juzga(" El Árbol. ") == .bien)
    #expect(carta("árbol").juzga("el arbol") == .acento && carta("niña").juzga("la nina") == .acento)
    #expect(carta("árbol").juzga("árbol") == .sinArtículo && carta("árbol").juzga("la árbol") == .otroArtículo)
    #expect(carta("caballero").juzga("el cabalero") == .casi && carta("caballero").juzga("el caballreo") == .casi)
    #expect(carta("mujer").juzga("la madre", otras: col.cartas) == .otra("madre"))
    #expect(carta("morder").juzga("morder") == .bien && carta("dónde").juzga("¿dónde?") == .bien && carta("dónde").juzga("donde") == .acento)
    #expect(carta("hambre").juzga("el hambre") == .bien && carta("loba").juzga("") == .no && carta("loba").juzga("la") == .no)
    // A decomposed accent, as some keyboards send it.
    #expect(carta("árbol").juzga("el a\u{301}rbol") == .bien)
}

@Test func aHiddenRuleDoesNotGiveItsWordAway() {
    for f in cat.fichas where Draft.sirve(f) {
        let c = f.carta, llana = { (s: String) in s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
        #expect(c.juzga(c.palabra) == .bien, "\(c.lema)")
        if c.clase == "nombre" { #expect(c.palabra.hasPrefix("el ") || c.palabra.hasPrefix("la "), "\(c.palabra)") }
        #expect(!llana(c.reglaTapada).split { !$0.isLetter }.map(String.init).contains(llana(c.lema)), "\(c.lema): \(c.reglaTapada)")
        for r in [Recordada.sinArtículo, .acento, .casi, .no] { #expect(!c.pista(r).contains(c.palabra)) }
    }
    #expect(!carta("bailaora").reglaTapada.contains("▒▒▒"), "articles like las/los must not be blanked out in rules")
}

@Test func stageThreeGrammarFormsCoverAllInflectableCards() {
    var conForma = 0
    for f in cat.fichas where Draft.sirve(f) {
        let c = f.carta
        if (c.clase == "nombre" && c.formas.count >= 2) || c.clase == "verbo" || c.clase == "adjetivo" {
            #expect(c.tieneForma, "\(c.lema) should have Stage 3 form prompts")
            conForma += 1
            for paso in 0..<3 {
                let ej = c.ejercicioForma(paso: paso)!
                #expect(ej.juzga(ej.respuesta, carta: c) == nil, "\(c.lema) paso \(paso) rejected its own answer \(ej.respuesta)")
                #expect(ej.juzga(ej.respuesta.uppercased(), carta: c) == nil)
                let pista = ej.juzga("zzz", carta: c)
                let palabrasPista = pista?.lowercased().split { !$0.isLetter }.map(String.init) ?? []
                let palabrasResp = ej.respuesta.lowercased().split { !$0.isLetter }.map(String.init)
                let contieneResp = palabrasResp.count == 1 ? palabrasPista.contains(palabrasResp[0]) : pista?.lowercased().contains(ej.respuesta.lowercased()) == true
                #expect(pista != nil && !contieneResp, "\(c.lema) leaked answer in hint: \(pista ?? "")")
            }
        }
    }
    #expect(conForma >= 74)
    // Specific guided-nudge checks for nouns, verbs, and ser/estar adjectives.
    let pez = carta("pez"), ejPez = pez.ejercicioForma(paso: 0)!
    #expect(ejPez.respuesta == "los peces")
    #expect(ejPez.juzga("el pez", carta: pez)?.contains("singular") == true)
    #expect(ejPez.juzga("peces", carta: pez)?.contains("*los* or *las*") == true)
    #expect(ejPez.juzga("las peces", carta: pez)?.contains("wrong article") == true)
    let arbol = carta("árbol"), ejArbol = arbol.ejercicioForma(paso: 0)!
    #expect(ejArbol.juzga("los arboles", carta: arbol)?.contains("accent") == true)
    let dormir = carta("dormir"), ejDormir = dormir.ejercicioForma(paso: 0)!
    #expect(ejDormir.respuesta == "duerme")
    #expect(ejDormir.juzga("dormir", carta: dormir)?.contains("infinitive") == true)
    #expect(ejDormir.juzga("duermen", carta: dormir)?.contains("wrong person") == true)
    let muerto = carta("muerto"), ejMuerto = muerto.ejercicioForma(paso: 0)!
    #expect(ejMuerto.respuesta == "está muerta")
    #expect(ejMuerto.juzga("es muerta", carta: muerto)?.contains("*estar*") == true)
    #expect(ejMuerto.juzga("esta muerta", carta: muerto)?.contains("accent") == true)
    #expect(ejMuerto.juzga("está muerto", carta: muerto)?.contains("agreement") == true)
    // Mass nouns without plurals stay at Stage 2.
    #expect(!carta("dinero").tieneForma && !carta("hambre").tieneForma)
}

@Test func aDraftGoesRound() {
    for s in 1...20 {
        let m = Memoria(); var d = Draft(cat, col.medidas, m, semilla: UInt64(s)), antes: [String] = []
        #expect(d.vocabulario.count == 43)
        while !d.acabado {
            #expect(d.sobre.count == Draft.porSobre - (d.vez - 1) && Set(d.sobre).count == d.sobre.count)
            // Packs are ordered by rarity descending (mythic/rare -> uncommon -> common).
            let rarezas = d.sobre.map { carta($0).rareza.rawValue }
            #expect(rarezas == rarezas.sorted(by: >), "pack not sorted by rarity: \(d.sobre)")
            if d.vez == 1 { antes = d.sobre } else if d.vez == 9 { #expect(Set(d.sobre).isSubset(of: antes)) }
            d.toma(d.sugiere(cat, col.medidas), gastada: s % 2 == 0, cat, col.medidas, m)
        }
        #expect(d.tomas.count == 42 && d.suyas.allSatisfy { $0.count == 42 } && d.mazo.count == 23 && d.vocabulario.count == 43)
        for k in [d.mio(cat)] + (0..<7).map({ d.suyo($0, cat, col.medidas) }) { #expect(k.cartas.count == 40 && k.colores.count == 2) }
        // Saved half way and taken up again, it goes on the same.
        var a = Draft(cat, col.medidas, m, semilla: UInt64(s)); a.toma(a.sobre[0], gastada: false, cat, col.medidas, m)
        var b = try! JSONDecoder().decode(Draft.self, from: JSONEncoder().encode(a))
        a.toma(a.sobre[0], gastada: false, cat, col.medidas, m); b.toma(b.sobre[0], gastada: false, cat, col.medidas, m)
        #expect(a.sobre == b.sobre && a.suyas == b.suyas)
    }
}

@Test func matureVocabularyDripsFewUnseenCardsPerDraft() {
    var m = Memoria()
    let t = Date(timeIntervalSince1970: 1_800_000_000)
    // Mark 45 cards (9 per color across all 5 colors + 3 colorless) as played in matches.
    let draftables = cat.fichas.filter(Draft.sirve)
    var elegidas: [String] = []
    for color in Mana.allCases.map({ Optional($0) }) + [nil] {
        let deColor = draftables.filter { $0.carta.colores.first == color }.prefix(color == nil ? 3 : 8).map(\.carta.lema)
        elegidas += deColor
    }
    for l in elegidas { m.anota(anotada(l, Respuesta.jugada, t)) }
    let d = Draft(cat, col.medidas, m, semilla: 7, ahora: t)
    #expect(d.nuevas.count <= 6, "expected <= 6 unseen drip cards, got \(d.nuevas.count): \(d.nuevas)")
    #expect(Set(elegidas).isSubset(of: d.vocabulario))
}

@Test func aWordGraduatesOnMatchCastAndAdvancesThroughThreeStages() {
    let t = Date(timeIntervalSince1970: 1_800_000_000); var m = Memoria()
    let loba = carta("loba"), dinero = carta("dinero")
    // Legacy browse-only `presentada` and incidental match gap-fills do NOT graduate a word.
    m.anota(anotada("loba", Respuesta.presentada, t))
    m.anota(anotada("loba", "artículo", t))
    #expect(!m.toca("loba", t) && m.etapa(loba, t) == nil)

    // Casting a card in a match graduates it to Stage 1 (.reconoce).
    m.anota(anotada("loba", Respuesta.jugada, t))
    #expect(m.toca("loba", t) && m.etapa(loba, t) == .reconoce)

    // Passing Stage 1 keeps it fresh within the same sitting, then advances it to Stage 2 (.palabra) once due.
    m.anota(anotada("loba", Respuesta.reconoce, t, true, false))
    #expect(!m.toca("loba", t + 1200) && m.etapa(loba, t + 1200) == nil)
    #expect(m.toca("loba", t + 14_400) && m.etapa(loba, t + 14_400) == .palabra)

    // Passing Stage 2 keeps it fresh for hours, then advances it to Stage 3 (.forma) once due.
    let t2 = t + 86_400
    m.anota(anotada("loba", Respuesta.palabra, t2, true, true))
    #expect(!m.toca("loba", t2 + 3600))
    let t3 = t2 + 86_400 * 5
    #expect(m.etapa(loba, t3) == .forma && m.pasoForma("loba") == 0)

    // Answering Stage 3 rotates `pasoForma`; failing drops stability so it stays due.
    m.anota(anotada("loba", Respuesta.forma, t3, false, true))
    #expect(m.pasoForma("loba") == 1 && m.toca("loba", t3))

    // An invariant card (`dinero`) stays at Stage 2 after passing Stage 2.
    m.anota(anotada("dinero", Respuesta.jugada, t))
    m.anota(anotada("dinero", Respuesta.reconoce, t, true, false))
    m.anota(anotada("dinero", Respuesta.palabra, t2, true, true))
    #expect(m.etapa(dinero, t3) == .palabra)
}

@Test func aWornCardCostsOneMore() {
    let k = try! Catalogo(col.cartas, mazos: [["loba*", "loba"], ["perro"]]), i = k.indice["loba*"]!
    #expect(k[i].coste.description == "2V" && k[i].carta.lema == "loba" && k[k.indice["loba"]!].coste.description == "1V" && !k.criaturas.contains(i))
    #expect(k.indice["perro*"] == nil && k.fichas.count == cat.fichas.count + 1)
}

@Test @MainActor func browsingDraftPacksNeverScratchesOffNamesAndStageOneWorks() {
    let dir = NSTemporaryDirectory() + "baraja-sala-test-\(UUID().uuidString)"
    setenv("BARAJA_DIARIO", dir, 1)
    defer { unsetenv("BARAJA_DIARIO"); try? FileManager.default.removeItem(atPath: dir) }
    let t = Taller(pinta: false); t.callado = true; t.sonido = true
    let s = Sala(t, nuevo: true)
    let a = s.d.sobre[0], b = s.d.sobre[1], c = s.d.sobre[2]
    #expect(s.nueva(a) && !s.toca(a) && s.nueva(b) && s.nueva(c))
    // Browsing cards in a pack and passing the pack never graduates or scratches off any of them.
    s.abre(a); #expect(!s.pide); s.vuelve()
    s.abre(b); #expect(!s.pide); s.vuelve()
    s.abre(a); #expect(!s.pide); s.quiero()
    #expect(t.memoria.jugadas.isEmpty && !s.toca(a) && !s.toca(b) && !s.toca(c))

    // Once a card is cast in a match (`t.juega`), it graduates to Stage 1 in the draft.
    let target = s.d.sobre[0]
    t.juega(s.carta(target))
    #expect(s.etapa(target) == .reconoce && !s.nueva(target))
    s.abre(target); #expect(s.pide)
    s.quiero()
    guard case .reconoce(1, true) = s.fase else { Issue.record("expected Stage 1 listening, got \(s.fase)"); return }
    #expect(s.opcionesReconoce.count == 4 && Set(s.opcionesReconoce.map(\.lema)).count == 4 && s.opcionesReconoce.contains { $0.lema == target })
    // Escape hatch switches listening to reading without losing try 1.
    s.muestraPalabraEnReconoce()
    #expect(s.fase == .reconoce(intento: 1, escuchar: false))
    // Missing try 1 eliminates that wrong option and gives a hint; right on try 2 gives a fresh card.
    let wrong = s.opcionesReconoce.first { $0.lema != target }!
    s.eligeReconoce(wrong)
    #expect(s.fase == .reconoce(intento: 2, escuchar: false) && s.descartadas.contains(wrong.lema) && s.aviso != nil)
    s.eligeReconoce(s.carta(target))
    #expect(s.fase == .llega(gastada: false))
    s.sigue()

    // Resetting word memory clears `jugadas` and `formas.jsonl` while keeping other diary files.
    t.diario.coleccion = [Ejemplar(target, gastada: false)]
    t.reiniciaMemoria()
    #expect(t.memoria.jugadas.isEmpty && t.diario.respuestas.isEmpty && t.diario.coleccion.count == 1)
}

@Test @MainActor func passingPackFlashcardDoesNotRepeatMissedCardInSameDraft() {
    let dir = NSTemporaryDirectory() + "baraja-repaso-test-\(UUID().uuidString)"
    setenv("BARAJA_DIARIO", dir, 1)
    defer { unsetenv("BARAJA_DIARIO"); try? FileManager.default.removeItem(atPath: dir) }
    let t = Taller(pinta: false); t.callado = true
    let s = Sala(t, nuevo: true)
    // Graduate all cards in the current pack so `repaso` fires when taking one.
    let todos = s.d.sobre
    for l in todos.dropFirst() { t.juega(s.carta(l)) }
    s.abre(todos[0]); s.quiero()
    guard case .repaso(false, _) = s.fase, let primero = s.carta?.lema else { Issue.record("expected repaso"); return }
    s.voltea(); s.sabia(false)
    // Even though `sabia(false)` leaves `memoria.repasa(primero) == true`, it must not reappear in `pendientes` later in this draft.
    #expect(t.memoria.repasa(primero))
    var vistas: [String] = []
    var guardas = 0
    while s.fase != .mazo && guardas < 200 {
        if case .repaso(false, _) = s.fase, let l = s.carta?.lema {
            vistas.append(l); s.voltea(); s.sabia(false)
        } else {
            s.paso()
        }
        guardas += 1
    }
    #expect(!vistas.contains(primero), "missed repaso card \(primero) repeated within the same draft")
}
