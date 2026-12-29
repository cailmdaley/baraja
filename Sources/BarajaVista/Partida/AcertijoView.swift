import Baraja
import SwiftUI

/// The rival's answer to a question: the cards it could mean, in the places the clues talk about.
struct AcertijoView: View {
    let e: Encuentro, q: Pregunta
    var body: some View {
        GeometryReader { g in
            let a = q.acertijo, c = a.columnas, filas = (a.casillas.count + c - 1) / c
            let w = min(190, min((g.size.width - 16) / CGFloat(c) - 8, ((g.size.height - 16) / CGFloat(filas) - 8) / 1.2)), h = w * 1.2
            VStack(alignment: .leading, spacing: 8) {
                ForEach(0..<filas, id: \.self) { y in HStack(spacing: 8) { ForEach(y * c..<min((y + 1) * c, a.casillas.count), id: \.self) { casilla($0, w, h) } } }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func casilla(_ i: Int, _ w: CGFloat, _ h: CGFloat) -> some View {
        let x = q.acertijo.casillas[i], abierta = q.elegida != nil, buena = q.acertijo.buena, c = e.carta(x.carta)
        return ZStack {
            if x.vista || abierta {
                VStack(spacing: 0) {
                    Cuadro(c: c, taller: e.taller)
                        .overlay(alignment: .topLeading) { if x.vista, x.posible { Group { if c.esLugar { SimboloView(c.da == "*" ? nil : c.da.flatMap { Mana($0.first!) }, w * 0.2) } else { CosteView(c.coste, w * 0.18) } }.padding(3) } }
                        .overlay(alignment: .bottomTrailing) { if x.posible, let (p, t) = cuerpo(i, c) { Text("\(p)/\(t)").font(Letra.titulo(w * 0.15)).foregroundStyle(Color(pigmento: "tinta")).padding(.horizontal, 4).background(Color(pigmento: "amarillo")).overlay(Rectangle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.4)) } }
                    Text(c.titulo).font(Letra.titulo(w * 0.15)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color(pigmento: "tinta")).frame(maxWidth: .infinity).frame(height: h * 0.2).background(Color(pigmento: "yeso"))
                }
                .padding(3).background(Color(pigmento: Marco.color(c)))
                .opacity(abierta && x.posible && i != q.elegida && i != buena ? 0.4 : 1)
            } else { Reverso() }
        }
        .frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Color(pigmento: abierta && i == buena ? "amarillo" : i == q.elegida ? "rojo" : "tinta"), lineWidth: abierta && (i == buena || i == q.elegida) ? 5 : 2.4) }
        .overlay { if !abierta, x.posible { Perlas(color: Color(pigmento: "amarillo"), r: 1.4, radio: 9).padding(-3) } }
        .rotation3DEffect(.degrees(!x.vista && abierta ? 360 : 0), axis: (0, 1, 0))
        .shadow(color: .black.opacity(0.4), radius: 4, y: 3)
        .onTapGesture { toca(i) }
        .accessibilityElement(children: .ignore).accessibilityLabel(x.vista || abierta ? c.titulo : "Boca abajo").accessibilityAddTraits(.isButton).accessibilityAction { toca(i) }
    }
    private func toca(_ i: Int) { if q.elegida == nil { e.destapa(i) } else { e.sigue() } }
    /// Strength and toughness: as they are now, for the rival's creatures.
    private func cuerpo(_ i: Int, _ c: Carta) -> (Int, Int)? {
        if q.que == .quién { let b = e.p.cuerpo(e.p.criaturas(1)[i]); return (b.p, b.t) }
        return c.fuerza.flatMap { f in c.resistencia.map { (f, $0) } }
    }
}

/// The back of a card: a painted wall and the five marks.
struct Reverso: View {
    var body: some View {
        GeometryReader { g in
            ZStack {
                Muralla(color: "granate"); Perlas(color: Color(pigmento: "amarillo"), r: 1.3, radio: 5).padding(5)
                ForEach(Mana.allCases, id: \.self) { m in SimboloView(m, g.size.width * 0.22).offset(y: -g.size.width * 0.25).rotationEffect(.degrees(Double(m.rawValue) * 72)) }
            }
        }
    }
}
