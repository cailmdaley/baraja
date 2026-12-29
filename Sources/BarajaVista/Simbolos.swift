import Baraja
import SwiftUI

/// The mark of a color of mana: sun, wave, moon, flame, leaf. `nil` is mana of any color.
public struct SimboloView: View {
    let m: Mana?, lado: CGFloat
    public init(_ m: Mana?, _ lado: CGFloat) { self.m = m; self.lado = lado }

    public var body: some View {
        Canvas { g, s in
            let k = s.width / 24, tinta = Color(pigmento: "tinta")
            g.scaleBy(x: k, y: k)
            let disco = Path(ellipseIn: CGRect(x: 1.2, y: 1.2, width: 21.6, height: 21.6))
            guard let m else {
                for (i, c) in Mana.allCases.enumerated() {
                    var p = Path(); p.move(to: CGPoint(x: 12, y: 12))
                    p.addArc(center: CGPoint(x: 12, y: 12), radius: 10.8, startAngle: .degrees(Double(i) * 72 - 90), endAngle: .degrees(Double(i) * 72 - 18), clockwise: false); p.closeSubpath()
                    g.fill(p, with: .color(Color(pigmento: c == .blanco ? "amarillo" : Marco.pigmento(c))))
                }
                g.stroke(disco, with: .color(tinta), lineWidth: 1.9); return
            }
            g.fill(disco, with: .color(Color(pigmento: ["amarillo", "azul", "negro", "rojo", "verde"][m.rawValue])))
            g.stroke(disco, with: .color(tinta), lineWidth: 1.9)
            let claro = GraphicsContext.Shading.color(Color(pigmento: "blanco"))
            switch m {
            case .blanco:
                for i in 0..<8 {
                    var r = Path(); r.addLines([CGPoint(x: 10.7, y: 6.6), CGPoint(x: 12, y: 3.2), CGPoint(x: 13.3, y: 6.6)]); r.closeSubpath()
                    g.fill(r.applying(CGAffineTransform(translationX: -12, y: -12).concatenating(.init(rotationAngle: .pi / 4 * Double(i))).concatenating(.init(translationX: 12, y: 12))), with: .color(Color(pigmento: "rojo")))
                }
                g.fill(Path(ellipseIn: CGRect(x: 7.6, y: 7.6, width: 8.8, height: 8.8)), with: .color(Color(pigmento: "rojo")))
                g.fill(Path(ellipseIn: CGRect(x: 9.1, y: 9.1, width: 5.8, height: 5.8)), with: claro)
            case .azul:
                for y in [8.6, 12.4, 16.2] {
                    var w = Path(); w.move(to: CGPoint(x: 5, y: y))
                    w.addCurve(to: CGPoint(x: 12, y: y), control1: CGPoint(x: 7, y: y - 3.6), control2: CGPoint(x: 10, y: y + 3.6)); w.addCurve(to: CGPoint(x: 19, y: y), control1: CGPoint(x: 14, y: y - 3.6), control2: CGPoint(x: 17, y: y + 3.6))
                    g.stroke(w, with: claro, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                }
            case .negro:
                var l = Path(); l.move(to: CGPoint(x: 14.6, y: 5.2))
                l.addCurve(to: CGPoint(x: 14.6, y: 18.8), control1: CGPoint(x: 4, y: 5.4), control2: CGPoint(x: 4, y: 18.6)); l.addCurve(to: CGPoint(x: 14.6, y: 5.2), control1: CGPoint(x: 10, y: 15.6), control2: CGPoint(x: 10, y: 8.4))
                g.fill(l, with: claro); g.fill(Path(ellipseIn: CGRect(x: 15.2, y: 8.6, width: 2.2, height: 2.2)), with: claro); g.fill(Path(ellipseIn: CGRect(x: 16.6, y: 13.4, width: 1.7, height: 1.7)), with: claro)
            case .rojo:
                var f = Path(); f.move(to: CGPoint(x: 12.6, y: 4))
                f.addCurve(to: CGPoint(x: 17, y: 14), control1: CGPoint(x: 13, y: 8), control2: CGPoint(x: 17.4, y: 9.4)); f.addCurve(to: CGPoint(x: 7, y: 14), control1: CGPoint(x: 16.8, y: 20.6), control2: CGPoint(x: 7.2, y: 20.6))
                f.addCurve(to: CGPoint(x: 9.2, y: 9.6), control1: CGPoint(x: 6.8, y: 12), control2: CGPoint(x: 8.2, y: 10.8)); f.addCurve(to: CGPoint(x: 12.6, y: 4), control1: CGPoint(x: 10.8, y: 11), control2: CGPoint(x: 12, y: 7)); f.closeSubpath()
                g.fill(f, with: .color(Color(pigmento: "amarillo"))); g.fill(Path(ellipseIn: CGRect(x: 10, y: 12.8, width: 4, height: 4.8)), with: claro)
            case .verde:
                var h = Path(); h.move(to: CGPoint(x: 6.4, y: 17.8)); h.addCurve(to: CGPoint(x: 18, y: 5.8), control1: CGPoint(x: 4.8, y: 8.8), control2: CGPoint(x: 11, y: 5.4)); h.addCurve(to: CGPoint(x: 6.4, y: 17.8), control1: CGPoint(x: 18.6, y: 13), control2: CGPoint(x: 14.6, y: 18.8)); h.closeSubpath()
                g.fill(h, with: claro)
                var n = Path(); n.move(to: CGPoint(x: 5.6, y: 18.8)); n.addQuadCurve(to: CGPoint(x: 15.4, y: 8.4), control: CGPoint(x: 9, y: 12.4)); g.stroke(n, with: .color(Color(pigmento: "verde")), lineWidth: 1.4)
            }
        }
        .frame(width: lado, height: lado)
    }
}

/// A cost, as a row of marks: a number for mana of any color, then the colors.
public struct CosteView: View {
    let c: Coste, lado: CGFloat
    public init(_ c: Coste, _ lado: CGFloat) { self.c = c; self.lado = lado }
    public var body: some View {
        HStack(spacing: lado * 0.1) {
            if c.generico > 0 {
                Text("\(c.generico)").font(.custom("Luminari", size: lado * 0.68)).foregroundStyle(Color(pigmento: "tinta")).frame(width: lado, height: lado)
                    .background(Circle().fill(Color(pigmento: "piedra")).padding(lado * 0.05)).overlay(Circle().stroke(Color(pigmento: "tinta"), lineWidth: lado * 0.08).padding(lado * 0.05))
            }
            ForEach(Mana.allCases, id: \.self) { m in ForEach(0..<c[m], id: \.self) { _ in SimboloView(m, lado) } }
        }
    }
}
