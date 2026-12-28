@testable import Baraja
import Foundation
import Testing

@Test func everyCardHasAPictureThatPaints() throws {
    let c = try Coleccion()
    #expect(c.cartas.count >= 12)
    for k in c.cartas { _ = try c.arte(k).pinta(escala: 0.25) }
}
@Test func pathsParse() throws {
    #expect(try Trazo.camino("M10-5l.5.5h10v10z").boundingBox == CGRect(x: 10, y: -5, width: 10.5, height: 10.5))
    let circulo = try Trazo.camino("M0 10a10 10 0 1 1 20 0a10 10 0 1 1-20 0z").boundingBox
    #expect(abs(circulo.width - 20) < 0.5 && abs(circulo.height - 20) < 0.5)
    #expect(throws: Fallo.self) { try Trazo.camino("M0 0 K3") }
}
@Test func unknownPigmentsAreRefused() throws {
    let a = try Arte(Data(#"<svg><g id="figura"><circle cx="5" cy="5" r="3" fill="fucsia"/></g></svg>"#.utf8))
    #expect(throws: Fallo.self) { try a.pinta() }
}
