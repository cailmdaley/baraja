import Baraja
import SwiftUI

/// One stacked pile of duplicate cards inside a mana-cost column.
struct PilaCarta: Identifiable {
    let id: String
    let carta: Carta
    let cantidad: Int
    let gastadas: Int
    /// Optional explicit badge text (e.g. `×3·1*` in constructed decks when fresh and worn share a pile).
    var etiqueta: String? = nil
    var mv: Int { carta.coste.total }
}

/// Self-sizing Arena-style deckbuilder layout: cards stacked by duplicate and arranged in columns by mana value.
struct ColumnasMazo: View {
    let pilas: [PilaCarta]
    let taller: Taller
    let anchoDisponible: CGFloat
    let alTocar: (PilaCarta) -> Void
    let alLeer: (Carta) -> Void
    var tenue: Bool = false

    var body: some View {
        let anchoTotal = max(280, anchoDisponible)
        let seisCols = anchoTotal >= 520
        let cubos = seisCols ? [1, 2, 3, 4, 5, 6] : [1, 2, 3, 4, 5]
        let espacio: CGFloat = seisCols ? 7 : 4
        let colW = floor((anchoTotal - espacio * CGFloat(cubos.count - 1)) / CGFloat(cubos.count))
        let cardH = colW * 1.12
        let paso = max(38, colW * 0.51)
        let saltoTipo: CGFloat = 8
        let agrupadas = cubos.map { mv in ordenadas(para: mv, tope: cubos.last!) }
        let maxAlto = agrupadas.map { col -> CGFloat in
            guard !col.isEmpty else { return max(46, cardH * 0.52) }
            let ys = offsets(col, paso: paso, saltoTipo: saltoTipo)
            return (ys.last ?? 0) + cardH + 6
        }.max() ?? max(46, cardH * 0.52)

        HStack(alignment: .top, spacing: espacio) {
            ForEach(Array(cubos.enumerated()), id: \.offset) { idx, mv in
                let col = agrupadas[idx]
                let totalCopias = col.reduce(0) { $0 + $1.cantidad }
                let posiciones = offsets(col, paso: paso, saltoTipo: saltoTipo)
                let altoPila = col.isEmpty ? max(46, cardH * 0.52) : (posiciones.last ?? 0) + cardH + 6

                VStack(spacing: 5) {
                    encabezado(mv: mv, esTope: mv == cubos.last!, total: totalCopias, colW: colW)
                    ZStack(alignment: .top) {
                        if col.isEmpty {
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(Color(pigmento: "blanco").opacity(0.14), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                                .frame(width: colW, height: altoPila)
                        } else {
                            ForEach(Array(col.enumerated()), id: \.element.id) { i, pila in
                                TarjetaColumna(pila: pila, taller: taller, ancho: colW, alto: cardH)
                                    .offset(y: posiciones[i] + (pila.cantidad > 1 ? 4 : 0))
                                    .zIndex(Double(i))
                                    .onTapGesture { withAnimation(.snappy) { alTocar(pila) } }
                                    .onLongPressGesture(minimumDuration: 0.3) { alLeer(pila.carta) }
                            }
                        }
                    }
                    .frame(width: colW, height: altoPila, alignment: .top)
                }
                .frame(width: colW)
            }
        }
        .frame(width: anchoTotal, height: maxAlto + 34, alignment: .top)
        .opacity(tenue ? 0.8 : 1)
    }

    private func ordenadas(para mv: Int, tope: Int) -> [PilaCarta] {
        pilas.filter { p in
            let v = max(1, p.mv)
            return mv == tope ? v >= tope : v == mv
        }.sorted { a, b in
            let ca = a.carta.tipo == "Criatura" ? 0 : 1
            let cb = b.carta.tipo == "Criatura" ? 0 : 1
            if ca != cb { return ca < cb }
            if a.mv != b.mv { return a.mv < b.mv }
            let ma = a.carta.colores.first?.rawValue ?? 9
            let mb = b.carta.colores.first?.rawValue ?? 9
            if ma != mb { return ma < mb }
            if a.carta.lema != b.carta.lema { return a.carta.lema < b.carta.lema }
            return a.gastadas < b.gastadas
        }
    }

    private func offsets(_ col: [PilaCarta], paso: CGFloat, saltoTipo: CGFloat) -> [CGFloat] {
        var r: [CGFloat] = []
        var y: CGFloat = 0
        for (i, p) in col.enumerated() {
            if i > 0 {
                let prevCriatura = col[i - 1].carta.tipo == "Criatura"
                let esCriatura = p.carta.tipo == "Criatura"
                y += paso + (prevCriatura && !esCriatura ? saltoTipo : 0)
            }
            r.append(y)
        }
        return r
    }

    private func encabezado(mv: Int, esTope: Bool, total: Int, colW: CGFloat) -> some View {
        let circ = max(18, min(24, colW * 0.28))
        return HStack(spacing: 4) {
            Text(esTope ? "\(mv)+" : "\(mv)")
                .font(Letra.titulo(circ * 0.62))
                .foregroundStyle(Color(pigmento: "tinta"))
                .frame(width: circ, height: circ)
                .background(Circle().fill(Color(pigmento: total > 0 ? "amarillo" : "piedra").opacity(total > 0 ? 0.95 : 0.45)))
                .overlay(Circle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.3))
            Text("\(total)")
                .font(Letra.titulo(max(13, min(17, colW * 0.19))))
                .foregroundStyle(Color(pigmento: total > 0 ? "blanco" : "piedra"))
                .opacity(total > 0 ? 0.92 : 0.45)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(total > 0 ? 0.32 : 0.16)))
    }
}

/// One card tile designed for vertical stacking in a mana column: title + duplicate count at the top,
/// fresco artwork + mana pips + P/T below, and layered card edges behind duplicates.
private struct TarjetaColumna: View {
    let pila: PilaCarta, taller: Taller, ancho: CGFloat, alto: CGFloat

    var body: some View {
        let c = pila.carta
        let tinta = Color(pigmento: "tinta")
        let marco = Color(pigmento: Marco.color(c))
        let innerW = ancho - 5
        let franjaH = max(19, ancho * 0.26)
        let arteH = max(24, alto - franjaH - 5)
        let capas = min(2, max(0, pila.cantidad - 1))
        let textoBadge: String? = {
            if let e = pila.etiqueta { return e }
            if pila.cantidad > 1 { return pila.gastadas > 0 ? "×\(pila.cantidad)*" : "×\(pila.cantidad)" }
            if pila.gastadas > 0 { return "*" }
            return nil
        }()

        ZStack(alignment: .top) {
            if capas > 0 {
                ForEach((1...capas).reversed(), id: \.self) { k in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(marco)
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tinta, lineWidth: 1.5))
                        .frame(width: ancho, height: alto)
                        .offset(x: CGFloat(k) * 1.4, y: -CGFloat(k) * 2.2)
                        .opacity(k == 1 ? 0.9 : 0.72)
                }
            }

            VStack(spacing: 0) {
                // Top parchment title bar — always fully visible when overlapped in a mana column.
                HStack(spacing: 2) {
                    Text(c.titulo)
                        .font(Letra.titulo(max(10.5, ancho * 0.15)))
                        .foregroundStyle(tinta)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    Spacer(minLength: 1)
                    if let badge = textoBadge {
                        Text(badge)
                            .font(Letra.titulo(max(9.5, ancho * 0.135)))
                            .foregroundStyle(Color(pigmento: pila.gastadas > 0 ? "tinta" : "blanco"))
                            .padding(.horizontal, max(3.5, ancho * 0.055))
                            .padding(.vertical, 0.5)
                            .background(Capsule().fill(Color(pigmento: pila.gastadas > 0 ? "amarillo" : "rojo")))
                            .overlay(Capsule().strokeBorder(tinta, lineWidth: 1))
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 4)
                .frame(width: innerW, height: franjaH)
                .background(Color(pigmento: "yeso"))
                .overlay(alignment: .bottom) { Rectangle().fill(tinta).frame(height: 1.4) }

                // Fresco artwork with mana pips at top-right (visible in the overlap band) and P/T at bottom-right.
                Cuadro(c: c, taller: taller)
                    .frame(width: innerW, height: arteH)
                    .clipped()
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 2) {
                            if c.rapida == true {
                                Image(systemName: "sparkle")
                                    .font(.system(size: max(6.5, ancho * 0.085), weight: .bold))
                                    .foregroundStyle(Color(pigmento: "amarillo"))
                                    .frame(width: max(11, ancho * 0.145), height: max(11, ancho * 0.145))
                                    .background(Circle().fill(tinta.opacity(0.9)))
                                    .overlay(Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: 0.9))
                            }
                            CosteView(c.coste, max(10.5, ancho * 0.155))
                        }
                        .padding(.top, 2.5)
                        .padding(.trailing, 2.5)
                    }
                    .overlay(alignment: .bottomLeading) {
                        Rectangle()
                            .fill(Marco.rareza(c.rareza))
                            .overlay(Rectangle().stroke(tinta, lineWidth: 1))
                            .frame(width: max(5.5, ancho * 0.075), height: max(5.5, ancho * 0.075))
                            .rotationEffect(.degrees(45))
                            .padding(4)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if let p = c.fuerza, let t = c.resistencia {
                            Text("\(p)/\(t)")
                                .font(Letra.titulo(max(9.5, ancho * 0.14)))
                                .foregroundStyle(tinta)
                                .padding(.horizontal, 3.5)
                                .background(Color(pigmento: "amarillo"))
                                .overlay { Rectangle().strokeBorder(tinta, lineWidth: 1.2) }
                        }
                    }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(tinta, lineWidth: 1.8) }
            .padding(2.5)
            .background { RoundedRectangle(cornerRadius: 8).fill(marco) }
            .shadow(color: .black.opacity(0.45), radius: 2.5, y: 1.5)
        }
        .frame(width: ancho, height: alto)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.titulo)\(pila.cantidad > 1 ? ", \(pila.cantidad) copias" : "")")
    }
}
