@testable import Baraja
@testable import BarajaVista
import Foundation
import Testing

private func carta(_ l: String) -> Carta { cat[cat.indice[l]!].carta }
private func anotada(_ l: String, _ clase: String, _ t: Date, _ bien: Bool = true) -> Respuesta { Respuesta(carta: l, clase: clase, pedida: l, dada: l, bien: bien, deMemoria: true, intento: 1, frase: "", cuando: t) }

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
        #expect(d.tomas.count == 42 && d.suyas.allSatisfy { $0.count == 42 } && d.mazo.count == 23 && d.nuevas.count <= 55)
        for k in [d.mio(cat)] + (0..<7).map({ d.suyo($0, cat, col.medidas) }) { #expect(k.cartas.count == 40 && k.colores.count == 2) }
        // Saved half way and taken up again, it goes on the same.
        var a = Draft(cat, col.medidas, m, semilla: UInt64(s)); a.toma(a.sobre[0], gastada: false, cat, col.medidas, m)
        var b = try! JSONDecoder().decode(Draft.self, from: JSONEncoder().encode(a))
        a.toma(a.sobre[0], gastada: false, cat, col.medidas, m); b.toma(b.sobre[0], gastada: false, cat, col.medidas, m)
        #expect(a.sobre == b.sobre && a.suyas == b.suyas)
    }
}
@Test func aWordIsAskedForWhenItIsDue() {
    let t = Date(timeIntervalSince1970: 1_800_000_000); var m = Memoria()
    #expect(!m.toca("loba", t))
    m.anota(anotada("loba", Respuesta.presentada, t)); #expect(m.toca("loba", t) && m.palabras.isEmpty)
    // An article got right in a match says nothing about the word.
    m.anota(anotada("loba", "artículo", t)); #expect(m.toca("loba", t))
    m.anota(anotada("loba", Respuesta.palabra, t)); #expect(!m.toca("loba", t + 600) && m.toca("loba", t + 86400))
    m.anota(anotada("loba", Respuesta.palabra, t + 86400, false)); #expect(m.toca("loba", t + 86400))
}
@Test func aWornCardCostsOneMore() {
    let k = try! Catalogo(col.cartas, mazos: [["loba*", "loba"], ["perro"]]), i = k.indice["loba*"]!
    #expect(k[i].coste.description == "2V" && k[i].carta.lema == "loba" && k[k.indice["loba"]!].coste.description == "1V" && !k.criaturas.contains(i))
    #expect(k.indice["perro*"] == nil && k.fichas.count == cat.fichas.count + 1)
}
@Test @MainActor func aNewCardStaysVisibleUntilItsPackPasses() {
    let dir = NSTemporaryDirectory() + "baraja-sala-test-\(UUID().uuidString)"
    setenv("BARAJA_DIARIO", dir, 1)
    defer { unsetenv("BARAJA_DIARIO"); try? FileManager.default.removeItem(atPath: dir) }
    let t = Taller(pinta: false); t.callado = true
    let s = Sala(t, nuevo: true)
    let a = s.d.sobre[0], b = s.d.sobre[1], c = s.d.sobre[2]
    #expect(s.nueva(a) && !s.toca(a) && s.nueva(b) && s.nueva(c))
    // Peek at A, put it back, peek at B, put it back: both stay visible and free during this pick.
    s.abre(a); #expect(!s.pide); s.vuelve()
    #expect(!s.nueva(a) && !s.toca(a))
    s.abre(b); #expect(!s.pide); s.vuelve()
    #expect(!s.nueva(b) && !s.toca(b))
    // Going back to A on the same pick still takes it without quizzing.
    s.abre(a); #expect(!s.pide); s.quiero()
    // Once the pack passes, both opened cards are met and due; untouched C stays new.
    #expect(t.memoria.presentadas.contains(a) && t.memoria.presentadas.contains(b))
    #expect(!t.memoria.presentadas.contains(c) && s.nueva(c) && !s.toca(c))
    #expect(s.toca(a) && s.toca(b))
}
