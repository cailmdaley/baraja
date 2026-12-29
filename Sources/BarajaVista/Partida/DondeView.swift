import Baraja
import SwiftUI

/// "¿Dónde está…?": cards face down among a few face up, and the rival's directions on the wall above.
struct DondeView: View {
    let e: Encuentro, q: Pregunta
    var body: some View {
        GeometryReader { g in
            let c = CGFloat(Donde.columnas), f = CGFloat(Donde.filas), w = min((g.size.width - 24) / c - 8, ((g.size.height - 16) / f - 8) / 1.2), h = w * 1.2
            VStack(spacing: 8) {
                ForEach(0..<Donde.filas, id: \.self) { y in HStack(spacing: 8) { ForEach(0..<Donde.columnas, id: \.self) { x in casilla(y * Donde.columnas + x, w, h) } } }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func casilla(_ i: Int, _ w: CGFloat, _ h: CGFloat) -> some View {
        let abierta = q.elegida != nil, (c, vista): (Int, Bool) = { switch q.donde.casillas[i] { case .vista(let k): (k, true); case .oculta(let k): (k, false) } }()
        return ZStack {
            if vista || abierta {
                VStack(spacing: 0) {
                    Cuadro(c: e.carta(c), taller: e.taller)
                    Text(e.carta(c).titulo).font(Letra.titulo(w * 0.15)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color(pigmento: "tinta")).frame(maxWidth: .infinity).frame(height: h * 0.2).background(Color(pigmento: "yeso"))
                }.opacity(!vista && i != q.elegida && i != q.donde.buena ? 0.45 : 1)
            } else { Reverso() }
        }
        .frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Color(pigmento: abierta && i == q.donde.buena ? "amarillo" : i == q.elegida ? "rojo" : "tinta"), lineWidth: abierta && (i == q.donde.buena || i == q.elegida) ? 5 : 2.4) }
        .rotation3DEffect(.degrees(!vista && abierta ? 360 : 0), axis: (0, 1, 0))
        .shadow(color: .black.opacity(0.4), radius: 4, y: 3)
        .onTapGesture { if q.elegida == nil { e.destapa(i) } else { e.sigue() } }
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
