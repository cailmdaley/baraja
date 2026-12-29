@testable import Baraja
@testable import BarajaVista
import Foundation
import Testing

@Test func textsAsTheyAreReadAloud() {
    #expect(Lengua.hablado("Quien tiene la escoba vuela y tiene +2/+1.") == "Quien tiene la escoba vuela y tiene más dos, más uno.")
    #expect(Lengua.hablado("Una criatura está enferma: tiene -2/-2 este turno.") == "Una criatura está enferma: tiene menos dos, menos dos este turno.")
    #expect(Lengua.hablado("qué") == "¿Qué?")
    #expect(Lengua.hablado("Por 1 más, muerden dos.") == "Por uno más, muerden dos.")
    #expect(Lengua.hablado("Nuestras vidas son los ríos / que van a dar en la mar, / que es el morir.") == "Nuestras vidas son los ríos, que van a dar en la mar, que es el morir.")
    #expect(Lengua.hablado("—Yo sé quién soy —respondió don Quijote.") == "Yo sé quién soy, respondió don Quijote.")
    #expect(Lengua.hablado("La criatura es blanca: tiene +2/+2 y vigila (ataca sin cansarse).") == "La criatura es blanca: tiene más dos, más dos y vigila, ataca sin cansarse.")
    #expect(Lengua.hablado("Encanta a una criatura.\nLa criatura encantada obtiene +X/+0, donde X es 2.") == "Encanta a una criatura. La criatura encantada obtiene más equis, más cero, donde equis es dos.")
}
/// Rendered into memory: nothing reaches the speakers.
@Test func anotherSentenceCutsTheFirstOffWithoutAClick() throws {
    let a = Altavoz(); try a.enMemoria(); try a.enciende()
    a.suma([Float](repeating: 0.5, count: 24_000))
    let antes = try a.graba(4096)
    a.corta()
    let x = antes + (try a.graba(8192)), salto = zip(x.dropFirst(2048), x.dropFirst(2049)).map { abs($0 - $1) }.max()!
    #expect(antes.last! > 0.3 && salto < 0.02 && abs(x.last!) < 0.001 && a.queda == 0)
}
/// Needs the model that `make voz` brings. Rendered into memory, faster than it would be heard.
@Test(.enabled(if: FileManager.default.fileExists(atPath: Locutorio.incluida!.appendingPathComponent("modelo").path)))
func aSentenceStartsWithinAThirdOfASecond() async throws {
    let l = Locutorio(); try l.altavoz.enMemoria()
    while !l.lista { try await Task.sleep(for: .milliseconds(20)) }
    for (s, quien) in [("La mujer y la rana bloquean al diablo.", Papel.rival), ("Voy a la cárcel.", .jugador), ("La cárcel", .palabra), ("Lo bueno, si breve, dos veces bueno.", .dicho), ("Vienen dos esqueletos.", .regla)] {
        let t = ContinuousClock.now
        #expect(l.di(s, quien))
        while l.altavoz.queda < 0.05 { try await Task.sleep(for: .milliseconds(2)) }
        let d = ContinuousClock.now - t
        print(quien, s, d); #expect(d < .milliseconds(333))
    }
}
/// The sound system must not go to rest while a sentence longer than a second is being said.
@Test(.enabled(if: FileManager.default.fileExists(atPath: Locutorio.incluida!.appendingPathComponent("modelo").path)))
func aLongSentenceIsHeardToTheEnd() async throws {
    let l = Locutorio(); try l.altavoz.enMemoria()
    while !l.lista { try await Task.sleep(for: .milliseconds(20)) }
    #expect(l.di("Las dos lobas muerden al ladrón.", .jugador))
    try await Task.sleep(for: .seconds(1.8))
    #expect(l.altavoz.encendido && l.altavoz.queda > 1.5)
}
