import Baraja
import SwiftUI

/// Painted wall for the parts of the table, each stretch made once.
@MainActor enum Pared {
    private static var hechas: [String: CGImage] = [:]
    static func imagen(_ c: String, _ w: Int = 480, _ h: Int = 300, semilla: Int = 3) -> CGImage {
        let k = "\(c)\(w)x\(h)-\(semilla)"
        if let i = hechas[k] { return i }
        let i = try! Muro.pinta(c, ancho: w, alto: h, semilla: semilla); hechas[k] = i; return i
    }
    /// Missing plaster, in a few shapes and in steps of width.
    static func hueco(_ c: String, _ ancho: CGFloat, _ alto: CGFloat, _ semilla: Int) -> CGImage {
        let w = max(28, Int(ancho / 8) * 8), h = max(14, Int(alto / 4) * 4), k = "h\(c)\(w)x\(h)-\(semilla % 5)"
        if let i = hechas[k] { return i }
        let i = Muro.desconchado(c, ancho: w, alto: h, semilla: semilla % 5 * 13); hechas[k] = i; return i
    }
}

/// A stretch of wall that fills whatever it is behind.
struct Muralla: View {
    let color: String; var semilla = 3
    var body: some View { Color.clear.overlay { Image(decorative: Pared.imagen(color, semilla: semilla), scale: 2).resizable().scaledToFill() }.clipped() }
}

/// A label in simple Spanish, with its English underneath when the player wants it.
struct Rotulo: View {
    let es: String, en: String, glosa: Bool; var letra: CGFloat = 17
    var body: some View {
        VStack(spacing: 0) {
            Text(es).font(Letra.titulo(letra))
            if glosa { Text(en).font(Letra.cursiva(letra * 0.68)).opacity(0.75) }
        }.multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
    }
}

/// A painted tile to press.
struct Tablilla: ButtonStyle {
    var color = "yeso", activa = false, letra: Color?
    func makeBody(configuration c: Configuration) -> some View {
        c.label.foregroundStyle(letra ?? Color(pigmento: ["yeso", "blanco", "amarillo", "piedra"].contains(color) ? "tinta" : "blanco"))
            .background { Muralla(color: color).clipShape(RoundedRectangle(cornerRadius: 8)) }
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.4) }
            .overlay { if activa { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(pigmento: "amarillo"), lineWidth: 2).padding(3) } }
            .scaleEffect(c.isPressed ? 0.95 : 1).brightness(c.isPressed ? -0.06 : 0).contentShape(Rectangle())
            .animation(.snappy(duration: 0.12), value: c.isPressed)
    }
}

/// Words in lines, centered, as on a painted scroll.
struct Renglones: Layout {
    var espacio: CGFloat = 8, entre: CGFloat = 4
    /// Each line: its views, its width, how far it reaches above and below the line the words sit on.
    private func lineas(_ ancho: CGFloat, _ s: Subviews) -> [(ids: [Int], w: CGFloat, sube: CGFloat, baja: CGFloat)] {
        var r: [(ids: [Int], w: CGFloat, sube: CGFloat, baja: CGFloat)] = []
        for (i, v) in s.enumerated() {
            let t = v.dimensions(in: .unspecified), b = t[VerticalAlignment.firstTextBaseline]
            if let u = r.last, u.w + espacio + t.width <= ancho { r[r.count - 1] = (u.ids + [i], u.w + espacio + t.width, max(u.sube, b), max(u.baja, t.height - b)) } else { r.append(([i], t.width, b, t.height - b)) }
        }
        return r
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize {
        let l = lineas(p.width ?? .infinity, s)
        return CGSize(width: l.map(\.w).max() ?? 0, height: l.map { $0.sube + $0.baja }.reduce(0, +) + entre * CGFloat(max(0, l.count - 1)))
    }
    func placeSubviews(in b: CGRect, proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
        let ls = lineas(b.width, s)
        var y = b.minY + max(0, (b.height - ls.map { $0.sube + $0.baja }.reduce(0, +) - entre * CGFloat(max(0, ls.count - 1))) / 2)
        for l in ls {
            var x = b.midX - l.w / 2
            for i in l.ids { let t = s[i].dimensions(in: .unspecified); s[i].place(at: CGPoint(x: x, y: y + l.sube - t[VerticalAlignment.firstTextBaseline]), proposal: .unspecified); x += t.width + espacio }
            y += l.sube + l.baja + entre
        }
    }
}

/// The picture of a card, cut to fill its frame.
struct Cuadro: View {
    let c: Carta, taller: Taller
    /// When its pieces began to swing; they come to rest by themselves.
    var gesto: Date?
    static let dura = 1.5
    var body: some View {
        let p = taller.pintura(c)
        TimelineView(.animation(paused: gesto == nil)) { t in
            Canvas { g, s in
                guard let p else { return }
                let k = gesto.map { min(1, max(0, t.date.timeIntervalSince($0) / Self.dura)) } ?? 0, fuerza = 1.7 * sin(.pi * k)
                let z = max(s.width / Arte.ancho, s.height / Arte.alto)
                g.translateBy(x: (s.width - Arte.ancho * z) / 2, y: (s.height - Arte.alto * z) / 2); g.scaleBy(x: z, y: z)
                for x in p.fondo + p.figura { var h = g; h.concatenate(x.transforma(k * 2, fuerza: fuerza)); h.draw(Image(decorative: x.imagen, scale: 1), in: x.marco) }
            }
        }.background(Color(pigmento: "yeso")).clipped()
    }
}

/// Something on the table: mostly its picture.
struct CosaView: View {
    let e: Encuentro, c: Cosa, lado: CGFloat
    var body: some View {
        let k = e.carta(c.carta), (p, t, r) = e.p.cuerpo(c), es = e.p.esCriatura(c), o = Objetivo.criatura(c.id)
        let viva = e.vivas.contains(o), elegida = e.borrador.map { $0.sujetos.contains(c.id) || $0.objeto == o } ?? (e.atacan.contains(c.id) || e.bloqueador == c.id || e.recoge == c.id || e.bloqueos.contains { $0.quien == c.id })
        let nombrada = (e.habla?.señala ?? e.p.pila.last.map { e.hablaEnPila($0).señala } ?? []).contains(c.id), letra = lado * 0.155
        VStack(spacing: 0) {
            Cuadro(c: k, taller: e.taller, gesto: e.efectos.gestos[c.id]).frame(width: lado, height: lado * 0.78)
                .overlay(alignment: .topLeading) { lleva }
                .overlay(alignment: .topTrailing) { VStack(alignment: .trailing, spacing: 2) { if c.vidas > 1 { sello("×\(c.vidas)") }; if es { dones(r) } } }
                .overlay(alignment: .bottomLeading) { encima(k) }
                .saturation(c.girada ? 0.45 : 1).brightness(c.girada ? -0.13 : 0)
            Text(k.titulo).font(Letra.titulo(letra)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color(pigmento: "tinta"))
                .padding(.leading, 4).padding(.trailing, es ? lado * 0.34 : 4).frame(width: lado, height: lado * 0.21, alignment: .leading)
                .background { Color(pigmento: c.girada ? "piedra" : "yeso") }
                .overlay(alignment: .top) { Rectangle().fill(Color(pigmento: "tinta")).frame(height: 1.6) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.4) }
        .padding(3).background { RoundedRectangle(cornerRadius: 10).fill(Color(pigmento: Marco.color(k))) }
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(red: 0.09, green: 0.065, blue: 0.055), lineWidth: 1.4) }
        .overlay { if c.sueño > 0 { Aturdida(lado: lado) } }
        .overlay(alignment: .bottomTrailing) {
            if es {
                (Text("\(p)").foregroundStyle(tono(p, k.fuerza ?? 0)) + Text("/") + Text("\(max(0, t - c.daño))").foregroundStyle(c.daño > 0 ? Color(pigmento: "rojo") : tono(t, k.resistencia ?? 0))).font(Letra.titulo(letra * 1.1)).foregroundStyle(Color(pigmento: "tinta"))
                    .padding(.horizontal, 5).background(RoundedRectangle(cornerRadius: 5).fill(Color(pigmento: "amarillo"))).overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.8)).offset(x: 4, y: 3)
            }
        }
        .overlay {
            if elegida { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(pigmento: "amarillo"), lineWidth: 4).padding(-4) }
            else if nombrada { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(pigmento: "blanco"), lineWidth: 3).padding(-3) }
            else if viva { Perlas(color: Color(pigmento: "amarillo"), r: 2, radio: 13).padding(-4) }
        }
        .overlay { Señal { $0.mesa.contains(o) } }
        .rotationEffect(.degrees(c.girada ? 12 : 0))
        .shadow(color: .black.opacity(0.45), radius: 5, y: 3)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("mesa")) } action: { e.efectos.marcos[o] = $0 }
        .offset(e.efectos.empuje[c.id] ?? (e.p.ataque.contains(c.id) || e.atacan.contains(c.id) ? CGSize(width: 0, height: c.de == 0 ? -7 : 7) : .zero))
        .zIndex(e.efectos.enElAire.contains(c.id) ? 10 : 0)
        .animation(.spring(duration: 0.3), value: e.atacan).animation(.spring(duration: 0.3), value: c.girada)
        .accessibilityElement(children: .ignore).accessibilityLabel(es ? "\(k.titulo) \(p)/\(t)" : k.titulo).accessibilityAddTraits(.isButton)
    }
    /// Green above what the card says, red below.
    private func tono(_ n: Int, _ base: Int) -> Color { n > base ? Color(red: 0.05, green: 0.36, blue: 0.16) : Color(pigmento: n < base ? "rojo" : "tinta") }
    /// What it can do now, its own or lent, as small signs.
    private func dones(_ r: Rasgos) -> some View {
        let signos: [(Rasgos, String)] = [(.vuela, "bird.fill"), (.primero, "bolt.fill"), (.rapido, "hare.fill"), (.vigila, "eye.fill"), (.alcanza, "scope"), (.arrolla, "chevron.forward.2"), (.bebe, "drop.fill"), (.envenena, "cross.vial.fill"), (.escurre, "water.waves"), (.miedo, "exclamationmark")]
        return Group {
            if c.inmortal {
                Image(systemName: "shield.fill").font(.system(size: lado * 0.1, weight: .bold)).foregroundStyle(Color(pigmento: "amarillo")).frame(width: lado * 0.18, height: lado * 0.18).background(Circle().fill(Color(pigmento: "tinta").opacity(0.88)))
            }
            ForEach(signos.filter { r.contains($0.0) }, id: \.1) { x in
                Image(systemName: x.1).font(.system(size: lado * 0.1, weight: .bold)).foregroundStyle(Color(pigmento: "yeso")).frame(width: lado * 0.18, height: lado * 0.18).background(Circle().fill(Color(pigmento: "tinta").opacity(0.82)))
            }
        }.padding(.trailing, 3).padding(.top, 2)
    }
    private func sello(_ s: String) -> some View { Text(s).font(Letra.titulo(lado * 0.14)).foregroundStyle(Color(pigmento: "blanco")).padding(.horizontal, 4).background(Color(pigmento: "tinta").opacity(0.8)) }
    /// What it carries, as small pictures.
    private var lleva: some View {
        HStack(spacing: 2) {
            ForEach(e.p.mesa.filter { $0.lleva == c.id }) { o in
                Cuadro(c: e.carta(o.carta), taller: e.taller).frame(width: lado * 0.3, height: lado * 0.3).clipShape(Circle()).overlay(Circle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.8))
            }
        }.padding(3)
    }
    /// The adjectives and ideas on it, as they are said of it.
    private func encima(_ k: Carta) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(c.encima.enumerated()), id: \.offset) { _, x in
                Text(Lengua.dicho(e.carta(x.carta), de: k)).font(Letra.titulo(lado * 0.125)).foregroundStyle(Color(pigmento: ["blanco", "amarillo"].contains(Marco.color(e.carta(x.carta))) ? "tinta" : "blanco"))
                    .padding(.horizontal, 5).background(Color(pigmento: Marco.color(e.carta(x.carta))).opacity(0.95)).overlay(Rectangle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1))
            }
            // Until the turn ends: on bare plaster.
            ForEach(e.porHoy(c), id: \.self) { x in
                Text(x).font(Letra.titulo(lado * 0.125)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color(pigmento: "granate"))
                    .padding(.horizontal, 5).background(Color(pigmento: "yeso")).overlay(Rectangle().strokeBorder(Color(pigmento: "granate"), lineWidth: 1))
            }
        }.padding(.bottom, 3)
    }
}

/// Icy stun-counter marker on a creature that won't untap on its controller's next untap step.
struct Aturdida: View {
    let lado: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10).strokeBorder(Color(pigmento: "celeste").opacity(0.9), lineWidth: 2.6)
            Image(systemName: "snowflake").font(.system(size: lado * 0.13, weight: .bold)).foregroundStyle(Color(pigmento: "blanco"))
                .frame(width: lado * 0.23, height: lado * 0.23)
                .background(Circle().fill(Color(pigmento: "azul")).overlay(Circle().strokeBorder(Color(pigmento: "celeste"), lineWidth: 1.5)))
                .offset(x: -lado * 0.05, y: -lado * 0.05)
        }.allowsHitTesting(false)
    }
}

/// The places of one player, behind the creatures: the same word stacked, the spent ones turned on their side.
/// Those that would pay for the sentence being made are lit.
struct LugaresView: View {
    let e: Encuentro, j: Int, k: CGFloat, lee: (Carta) -> Void
    private var alto: CGFloat { 42 * k }
    private var ancho: CGFloat { alto * 0.76 }
    /// Where each place goes: its middle, from the left, in a row `cabe` wide at most.
    private func sitios(_ l: [Lugar], _ cabe: CGFloat) -> [CGFloat] {
        let orden = l.indices.sorted { (e.carta(l[$0].carta).da ?? "", l[$0].carta, l[$0].girado ? 1 : 0, $0) < (e.carta(l[$1].carta).da ?? "", l[$1].carta, l[$1].girado ? 1 : 0, $1) }
        var x = [CGFloat](repeating: 0, count: l.count), fin: CGFloat = 0, antes: Int?
        for i in orden {
            let w = l[i].girado ? alto : ancho, junto = antes.map { l[$0].carta == l[i].carta && l[$0].girado == l[i].girado } ?? false
            let izq = antes == nil ? 0 : junto ? fin - w + 11 * k : fin + 5 * k
            x[i] = izq + w / 2; fin = izq + w; antes = i
        }
        let z = min(1, (cabe - alto) / max(1, fin - alto))
        return x.map { ($0 - fin / 2) * z + cabe / 2 }
    }
    var body: some View {
        let l = e.p.jugadores[j].lugares, paga = j == 0 && !e.ocupado ? e.coste.map { e.p.pagarían(0, $0) } ?? [] : []
        GeometryReader { g in
            let x = sitios(l, g.size.width)
            ForEach(Array(l.enumerated()), id: \.offset) { i, s in
                let c = e.carta(s.carta)
                Cuadro(c: c, taller: e.taller).frame(width: ancho, height: alto)
                    .overlay(alignment: .topLeading) { SimboloView(c.da == "*" ? nil : c.da.flatMap { Mana($0.first!) }, 14 * k).padding(2 * k) }
                    .saturation(s.girado ? 0.4 : 1).brightness(s.girado ? -0.16 : 0)
                    .clipShape(RoundedRectangle(cornerRadius: 4 * k))
                    .overlay { RoundedRectangle(cornerRadius: 4 * k).strokeBorder(Color(pigmento: paga.contains(i) ? "amarillo" : "tinta"), lineWidth: paga.contains(i) ? 3 : 1.8) }
                    .rotationEffect(.degrees(s.girado ? 90 : 0)).shadow(color: .black.opacity(0.4), radius: 2, x: -1, y: 1)
                    .contentShape(Rectangle())
                    .onTapGesture { if e.habla?.espera == true { e.sigue() } else { lee(c) } }
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(c.titulo)\(s.girado ? ", girado" : "")").accessibilityAddTraits(.isButton)
                    .position(x: x[i], y: g.size.height / 2).zIndex(x[i])
                    .transition(.scale(scale: 0.4).combined(with: .opacity).combined(with: .offset(y: j == 0 ? 70 : -70)))
            }
        }
        .frame(height: alto + 4 * k).padding(.horizontal, j == 0 ? 12 * k : 0)
        .animation(.spring(duration: 0.35), value: l.map(\.girado)).animation(.easeOut(duration: 0.15), value: paga)
    }
}

/// A player: life, deck, tappable graveyard, emblems, and ink.
struct JugadorView: View {
    let e: Encuentro, j: Int, k: CGFloat
    var tocaTumba: (() -> Void)? = nil
    var body: some View {
        let g = e.p.jugadores[j]
        HStack(spacing: 7 * k) {
            ZStack {
                Circle().fill(Color(pigmento: "amarillo")); Circle().fill(Color(pigmento: "rojo")).padding(4 * k); Circle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.2)
                Text("\(g.vida)").font(Letra.titulo(20 * k)).foregroundStyle(Color(pigmento: "blanco")).contentTransition(.numericText())
            }
            .frame(width: 42 * k, height: 42 * k)
            .overlay { if e.vivas.contains(.jugador(j)) { Perlas(color: Color(pigmento: "amarillo"), r: 2, radio: 30 * k).padding(-5) } else if e.borrador?.objeto == .jugador(j) { Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: 4).padding(-5) } }
            .overlay { Señal { $0.mesa.contains(.jugador(j)) } }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("mesa")) } action: { e.efectos.marcos[.jugador(j)] = $0 }
            .contentShape(Circle()).onTapGesture { if j == 1 { e.tocaRival() } }
            HStack(spacing: 5 * k) {
                if j == 1 { cuenta(g.mano.count, "rectangle.portrait.on.rectangle.portrait.fill") }
                cuenta(g.mazo.count, "square.stack.3d.up.fill")
                Button { tocaTumba?() } label: {
                    HStack(spacing: 2.5 * k) {
                        Lapida().fill(Color(pigmento: "blanco").opacity(g.tumba.isEmpty ? 0.45 : 0.9)).frame(width: 9.5 * k, height: 11 * k)
                        Text("\(g.tumba.count)").font(Letra.titulo(13 * k)).contentTransition(.numericText())
                    }
                    .foregroundStyle(Color(pigmento: "blanco").opacity(g.tumba.isEmpty ? 0.45 : 0.92))
                    .padding(.horizontal, 5 * k).padding(.vertical, 3 * k)
                    .background(RoundedRectangle(cornerRadius: 5 * k).fill(Color.black.opacity(g.tumba.isEmpty ? 0.14 : 0.34)))
                    .overlay(RoundedRectangle(cornerRadius: 5 * k).strokeBorder(Color(pigmento: "blanco").opacity(g.tumba.isEmpty ? 0.12 : 0.28), lineWidth: 1))
                }.buttonStyle(.plain).disabled(g.tumba.isEmpty).accessibilityLabel(j == 0 ? "Tu cementerio, \(g.tumba.count) cartas" : "Cementerio rival, \(g.tumba.count) cartas")
                if e.p.siesta == j { medalla("siesta") }
                ForEach(0..<g.tinta, id: \.self) { _ in Gota().fill(Color(pigmento: "celeste")).overlay(Gota().stroke(Color(pigmento: "tinta"), lineWidth: 1.5)).frame(width: 12 * k, height: 17 * k) }
            }
        }
    }
    private func cuenta(_ n: Int, _ s: String) -> some View { HStack(spacing: 2) { Image(systemName: s).font(.system(size: 9.5 * k)); Text("\(n)").font(Letra.titulo(13 * k)) }.foregroundStyle(Color(pigmento: "blanco").opacity(0.85)) }
    private func medalla(_ l: String) -> some View {
        Cuadro(c: e.carta(e.cat.indice[l]!), taller: e.taller).frame(width: 24 * k, height: 18 * k).clipShape(RoundedRectangle(cornerRadius: 3)).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.2))
    }
}
/// A tiny tombstone arch for the graveyard pile.
struct Lapida: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let rad = r.width / 2
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + rad))
            p.addArc(center: CGPoint(x: r.midX, y: r.minY + rad), radius: rad, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.closeSubpath()
        }
    }
}
/// A drop of ink.
struct Gota: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.maxY), control1: CGPoint(x: r.maxX + r.width * 0.35, y: r.midY + r.height * 0.1), control2: CGPoint(x: r.maxX, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.minY), control1: CGPoint(x: r.minX, y: r.maxY), control2: CGPoint(x: r.minX - r.width * 0.35, y: r.midY + r.height * 0.1))
        }
    }
}
