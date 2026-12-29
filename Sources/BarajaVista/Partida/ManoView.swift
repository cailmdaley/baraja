import Baraja
import SwiftUI

/// A card in the hand: name, cost and picture.
struct CartaMano: View {
    let c: Carta, taller: Taller, ancho: CGFloat, apagada: Bool
    var body: some View {
        let l = ancho / 100
        VStack(spacing: 3 * l) {
            Text(c.titulo).font(Letra.titulo(14.5 * l)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color(pigmento: "tinta"))
                .padding(.horizontal, 5 * l).frame(maxWidth: .infinity, minHeight: 21 * l, maxHeight: 21 * l, alignment: .leading)
                .background { RoundedRectangle(cornerRadius: 3).fill(Color(pigmento: "yeso")) }.overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.4) }
            Cuadro(c: c, taller: taller)
                .overlay(alignment: .topLeading) { if c.esLugar { SimboloView(c.da == "*" ? nil : c.da.flatMap { Mana($0.first!) }, 18 * l).padding(3 * l) } else { marcas(l).padding(3 * l) } }
                .overlay(alignment: .bottomTrailing) { if let f = c.fuerza, let r = c.resistencia { Text("\(f)/\(r)").font(Letra.titulo(13 * l)).foregroundStyle(Color(pigmento: "tinta")).padding(.horizontal, 4 * l).background(Color(pigmento: "amarillo")).overlay(Rectangle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.4)) } }
                .clipShape(RoundedRectangle(cornerRadius: 3)).overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.8) }
        }
        .padding(6 * l).frame(width: ancho, height: ancho * 1.32)
        .background { Image(decorative: Marco.muro(Marco.color(c)), scale: 2).resizable() }
        .clipShape(RoundedRectangle(cornerRadius: 8 * l)).overlay { RoundedRectangle(cornerRadius: 8 * l).strokeBorder(Color(red: 0.09, green: 0.065, blue: 0.055), lineWidth: 2.4) }
        .overlay { if apagada { RoundedRectangle(cornerRadius: 8 * l).fill(.black.opacity(0.42)) } }
    }
    /// The cost (and the instant/flash star) runs down the left edge, where a fanned card still shows it.
    private func marcas(_ l: CGFloat) -> some View {
        VStack(spacing: 1) {
            if c.coste.generico > 0 { CosteView(Coste("\(c.coste.generico)"), 18 * l) }
            ForEach(Mana.allCases, id: \.self) { m in ForEach(0..<c.coste[m], id: \.self) { _ in SimboloView(m, 18 * l) } }
            if c.rapida == true {
                Image(systemName: "sparkle").font(.system(size: 10.5 * l, weight: .bold)).foregroundStyle(Color(pigmento: "amarillo"))
                    .frame(width: 18 * l, height: 18 * l).background(Circle().fill(Color(pigmento: "tinta").opacity(0.9)))
                    .overlay(Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: 1.3 * l))
            }
        }
    }
}

/// The hand, fanned. A tap says the card, a long press reads it.
struct ManoView: View {
    let e: Encuentro
    @Binding var lee: Carta?
    @State private var encima: Int?
    var body: some View {
        GeometryReader { g in
            let m = e.mano, w = min(g.size.height * 0.68, g.size.width * 0.27), n = CGFloat(m.count), paso = n > 1 ? min(w + 5, (g.size.width - w - 14) / (n - 1)) : 0
            let jugables = e.jugables, medio = (n - 1) / 2
            ForEach(Array(m.enumerated()), id: \.offset) { i, c in
                let x = CGFloat(i) - medio, sube = encima == i, giro = Double(x) * min(3.2, 18 / Double(max(1, n)))
                CartaMano(c: e.carta(c), taller: e.taller, ancho: w, apagada: e.modo != .nada && e.modo != .escucha && !jugables.contains(c))
                    .shadow(color: .black.opacity(0.5), radius: 4, x: -2, y: 2)
                    .overlay { Señal(k: 1.2) { $0.carta == i } }
                    // Accessibility finds each card by the part of it that shows.
                    .contentShape(.accessibility, Tira(ancho: i == m.count - 1 ? w : min(w, paso)))
                    .rotationEffect(.degrees(sube ? 0 : giro)).scaleEffect(sube ? 1.12 : 1, anchor: .bottom)
                    .offset(y: sube ? -14 : (jugables.contains(c) || e.modo == .nada || e.modo == .escucha ? 0 : 8) + abs(x) * abs(x) * 1.1)
                    .onTapGesture { elige(i) }
                    .onLongPressGesture(minimumDuration: 0.3) { lee = e.carta(c) }
                    .onHover { d in withAnimation(.snappy(duration: 0.18)) { encima = d ? i : encima == i ? nil : encima } }
                    .position(x: g.size.width / 2 + x * paso, y: g.size.height * 0.49)
                    .zIndex(sube ? 100 : Double(i))
                    .transition(.offset(y: 160).combined(with: .opacity))
                    .accessibilityElement(children: .ignore).accessibilityLabel(e.carta(c).titulo).accessibilityAddTraits(.isButton).accessibilityAction { elige(i) }
            }
        }
    }
    private struct Tira: Shape { let ancho: CGFloat; func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX, y: r.minY, width: ancho, height: r.height)) } }
    private func elige(_ i: Int) { encima = nil; withAnimation(.snappy) { _ = e.elige(i) } }
}
