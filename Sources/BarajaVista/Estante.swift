import Baraja
import SwiftUI

/// The album's shelves: the five colors, things, places, grammar.
enum Estante: Int, CaseIterable, Hashable {
    case blanco, azul, negro, rojo, verde, cosas, lugares, gramatica

    init(_ c: Carta) {
        self = c.tipo == "Gramática" ? .gramatica : c.esLugar ? .lugares : c.colores.first.flatMap { Estante(rawValue: $0.rawValue) } ?? .cosas
    }
    var mana: Mana? { Mana(rawValue: rawValue) }
    var nombre: String { mana?.mundo ?? ["las cosas", "los lugares", "la gramática"][rawValue - 5] }
}

/// The mark of a shelf: the color's own, a cup for things, a church window for places, an ñ for grammar.
struct MarcaView: View {
    let e: Estante, lado: CGFloat
    init(_ e: Estante, _ lado: CGFloat) { self.e = e; self.lado = lado }

    var body: some View {
        if let m = e.mana { SimboloView(m, lado) } else {
            Canvas { g, s in
                let tinta = Color(pigmento: "tinta"), claro = GraphicsContext.Shading.color(Color(pigmento: "blanco"))
                g.scaleBy(x: s.width / 24, y: s.width / 24)
                let disco = Path(ellipseIn: CGRect(x: 1.2, y: 1.2, width: 21.6, height: 21.6))
                g.fill(disco, with: .color(Color(pigmento: e == .cosas ? "gris" : e == .lugares ? "ocre" : "granate")))
                g.stroke(disco, with: .color(tinta), lineWidth: 1.9)
                switch e {
                case .cosas:
                    var c = Path(); c.move(to: CGPoint(x: 7.4, y: 5.6)); c.addLine(to: CGPoint(x: 16.6, y: 5.6))
                    c.addCurve(to: CGPoint(x: 12.9, y: 13.4), control1: CGPoint(x: 16.8, y: 10.6), control2: CGPoint(x: 15.2, y: 12.8))
                    c.addLine(to: CGPoint(x: 12.9, y: 16.2)); c.addLine(to: CGPoint(x: 15.8, y: 18.6)); c.addLine(to: CGPoint(x: 8.2, y: 18.6)); c.addLine(to: CGPoint(x: 11.1, y: 16.2)); c.addLine(to: CGPoint(x: 11.1, y: 13.4))
                    c.addCurve(to: CGPoint(x: 7.4, y: 5.6), control1: CGPoint(x: 8.8, y: 12.8), control2: CGPoint(x: 7.2, y: 10.6)); c.closeSubpath()
                    g.fill(c, with: claro)
                case .lugares:
                    func arco(_ r: CGFloat, _ y: CGFloat) -> Path {
                        var a = Path(); a.move(to: CGPoint(x: 12 - r, y: y)); a.addLine(to: CGPoint(x: 12 - r, y: 10.6))
                        a.addArc(center: CGPoint(x: 12, y: 10.6), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); a.addLine(to: CGPoint(x: 12 + r, y: y)); a.closeSubpath(); return a
                    }
                    g.fill(arco(5.4, 18.4), with: claro); g.fill(arco(2.9, 18.4), with: .color(tinta))
                default:
                    g.draw(Text("ñ").font(Letra.titulo(15)).foregroundStyle(Color(pigmento: "blanco")), at: CGPoint(x: 12, y: 11.6))
                }
            }.frame(width: lado, height: lado)
        }
    }
}
