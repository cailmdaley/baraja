import Baraja
import SwiftUI

/// The picture of one card, painted and ready: each layer as the pieces that move.
public struct Pintura: Sendable {
    public var fondo: [Figurilla], figura: [Figurilla]
    /// Seconds a swing takes, out and back.
    public static let periodo = 2.4

    public init(_ arte: Arte, escala: CGFloat = 2, desgaste: Double = 0.3) throws {
        fondo = try arte.figurillas(.fondo, escala: escala, desgaste: desgaste); figura = try arte.figurillas(.figura, escala: escala, desgaste: desgaste)
    }
}

/// How strongly a card stirs: it eases in when someone starts to play with it, and settles three seconds after they stop.
struct Brio {
    static let reposo = 3.0, sube = 0.7, baja = 1.2
    private var desde = Date.distantPast, base: CGFloat = 0, hasta = Date.distantPast

    func fuerza(_ d: Date) -> CGFloat {
        func suave(_ x: Double) -> CGFloat { let x = CGFloat(min(1, max(0, x))); return x * x * (3 - 2 * x) }
        return (base + (1 - base) * suave(d.timeIntervalSince(desde) / Self.sube)) * (1 - suave(d.timeIntervalSince(hasta) / Self.baja))
    }
    mutating func empieza(_ d: Date = .now) {
        if d > hasta { base = fuerza(d); desde = d }
        hasta = .distantFuture
    }
    mutating func acaba(_ d: Date = .now) { hasta = d + Self.reposo - Self.baja }
}

extension Carta {
    /// How long a card stirs by itself when it opens, before it starts to settle. A verb makes its gesture twice.
    var saludo: Double { clase == "verbo" ? Pintura.periodo * 2 - Brio.reposo + Brio.baja : 0.1 }
}

/// One layer of a picture, its pieces wherever their swings have carried them.
private struct CapaView: View {
    let piezas: [Figurilla], fecha: Date, fuerza: CGFloat
    /// The width of the picture on the card, in points.
    static let ancho: CGFloat = 328
    var body: some View {
        // Each piece is a view that is only moved, so nothing is drawn again from one frame to the next.
        let k = Self.ancho / Arte.ancho, t = fecha.timeIntervalSinceReferenceDate / Pintura.periodo
        ZStack(alignment: .topLeading) {
            ForEach(piezas.indices, id: \.self) { i in
                let p = piezas[i], m = p.transforma(t, fuerza: fuerza)
                Image(decorative: p.imagen, scale: 1).resizable().frame(width: p.marco.width * k, height: p.marco.height * k)
                    .transformEffect(CGAffineTransform(translationX: p.marco.minX, y: p.marco.minY).concatenating(m).en(k))
            }
        }.frame(width: Self.ancho, height: Arte.alto * k, alignment: .topLeading)
    }
}

private extension CGAffineTransform {
    /// The same motion on a canvas `k` times as large.
    func en(_ k: CGFloat) -> CGAffineTransform { CGAffineTransform(a: a, b: b, c: c, d: d, tx: tx * k, ty: ty * k) }
}

public extension Color {
    init(pigmento s: String) { self.init(cgColor: Muro.color(s)) }
}

public enum Marco {
    public static let ancho: CGFloat = 360, alto: CGFloat = 520
    /// The dark brown the cards lie on.
    public static let mesa = Color(red: 0.105, green: 0.085, blue: 0.075)
    /// The wall is the color of the mana: whose part of the world the word comes from.
    public static func color(_ c: Carta) -> String {
        if c.tipo == "Gramática" { return "granate" }
        guard let m = c.colores.first else { return c.esLugar ? "ocre" : "piedra" }
        return pigmento(m)
    }
    public static func pigmento(_ m: Mana) -> String { ["blanco", "azul", "negro", "rojo", "verde"][m.rawValue] }
    static func rareza(_ r: Rareza) -> Color {
        switch r {
        case .comun: Color(pigmento: "tinta")
        case .infrecuente: Color(pigmento: "gris")
        case .rara: Color(pigmento: "amarillo")
        case .mitica: Color(pigmento: "rojo")
        }
    }
    @MainActor private static var muros: [String: CGImage] = [:]
    @MainActor static func muro(_ c: String) -> CGImage {
        if let m = muros[c] { return m }
        let m = try! Muro.pinta(c, ancho: Int(ancho), alto: Int(alto), semilla: 5); muros[c] = m; return m
    }
}

/// A dotted border, like the pearl bands between the scenes of a fresco.
struct Perlas: View {
    var color = Color(pigmento: "blanco"), r: CGFloat = 1.6, radio: CGFloat = 8
    var body: some View {
        RoundedRectangle(cornerRadius: radio).stroke(color, style: StrokeStyle(lineWidth: r * 2, lineCap: .round, dash: [0.01, r * 4.2]))
    }
}

/// One card at its natural size, 360 × 520. Clicking the rule or the flavor text turns it into English.
/// `oculta` rubs out its word, to be remembered. `sinCuadro` covers its picture in plaster (Stage 1 listening/reading).
/// A worn copy has lost part of its writing. The figures stir while `agitada`, and for three seconds after.
public struct CartaView: View {
    let c: Carta, p: Pintura?, inclina: CGSize, interactiva: Bool, agitada: Bool, oculta: Bool, sinCuadro: Bool
    let sonido: (() -> Void)?
    @State private var regla = false
    @State private var sabor = false
    @State private var brio = Brio()
    @State private var quieta = true

    public init(_ c: Carta, _ p: Pintura?, inclina: CGSize = .zero, interactiva: Bool = false, agitada: Bool = false, oculta: Bool = false, sinCuadro: Bool = false, sonido: (() -> Void)? = nil) {
        self.oculta = oculta; self.sinCuadro = sinCuadro; self.sonido = sonido; self.c = c; self.p = p; self.inclina = inclina; self.interactiva = interactiva; self.agitada = agitada
    }

    var tinta: Color { Color(pigmento: "tinta") }

    public var body: some View {
        VStack(spacing: 7) {
            HStack(alignment: .center) {
                if oculta { Image(decorative: Pared.hueco("yeso", 180, 28, 2), scale: 2).resizable().frame(width: 180, height: 28) } else { Text(c.titulo).font(Letra.titulo(27)).foregroundStyle(tinta).lineLimit(1).minimumScaleFactor(0.6) }
                Spacer()
                if let d = c.da, c.esLugar { SimboloView(d == "*" ? nil : Mana(d.first!), 27) } else { CosteView(c.coste, 26) }
            }
            .padding(.leading, 13).padding(.trailing, 7).frame(height: 40).background(cinta)

            cuadro.frame(width: 328, height: 246)
                .clipShape(RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).stroke(tinta, lineWidth: 3))

            HStack {
                Text(c.lineaTipo).font(Letra.titulo(15)).foregroundStyle(tinta).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Rectangle().fill(Marco.rareza(c.rareza)).overlay(Rectangle().stroke(tinta, lineWidth: 1.6)).frame(width: 11, height: 11).rotationEffect(.degrees(45))
            }
            .padding(.horizontal, 13).frame(height: 27).background(cinta)

            let escondida = oculta || sinCuadro
            let rTexto = regla ? c.regla.en : c.regla.es
            let peso = rTexto.count + (escondida ? 0 : c.sabor.es.count + (c.sabor.fuente == nil ? 0 : 25))
            let saltos = rTexto.filter { $0 == "\n" }.count + (escondida ? 0 : c.sabor.es.filter { $0 == "/" }.count)
            let tamRegla: CGFloat = (peso > 180 || saltos >= 3) ? 14.2 : (peso > 125 || saltos >= 2) ? 16 : 18.5
            let tamSabor: CGFloat = (peso > 180 || saltos >= 3) ? 13 : (peso > 125 || saltos >= 2) ? 14.5 : 16.5
            let espacio: CGFloat = (peso > 180 || saltos >= 3) ? 3.5 : (peso > 125 || saltos >= 2) ? 4.5 : 7
            VStack(spacing: espacio) {
                Spacer(minLength: 0)
                textoRegla(regla, tamRegla).onTapGesture { if interactiva { withAnimation(.snappy) { regla.toggle() } } }
                if !escondida {
                if !c.sabor.es.isEmpty { Rectangle().fill(tinta.opacity(0.3)).frame(width: 90, height: 1) }
                textoSabor(sabor, tamSabor).onTapGesture { if interactiva { withAnimation(.snappy) { sabor.toggle() } } }
                if let f = c.sabor.fuente { Text(f).font(Letra.texto(11.5)).foregroundStyle(tinta.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, c.fuerza == nil ? 0 : 32) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 13).padding(.vertical, 3).padding(.bottom, c.fuerza == nil ? 2 : 7).frame(width: 328).frame(maxHeight: .infinity)
            .background(cinta)
            .overlay(alignment: .bottomTrailing) {
                if let f = c.fuerza, let r = c.resistencia {
                    Text("\(f)/\(r)").font(Letra.titulo(21)).foregroundStyle(tinta).padding(.horizontal, 11).padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color(pigmento: "amarillo"))).overlay(RoundedRectangle(cornerRadius: 6).stroke(tinta, lineWidth: 2.4)).offset(x: 6, y: 7)
                }
            }
            HStack { Text("ROM · \(String(format: "%03d", c.numero)) · \(c.esLugar || c.ficha == true ? c.tipo.lowercased() : c.rareza.nombre)"); Spacer() }
                .font(Letra.texto(10)).foregroundStyle(Color(pigmento: ["blanco", "piedra"].contains(Marco.color(c)) ? "tinta" : "blanco").opacity(0.9)).padding(.horizontal, 6).frame(height: 9)
        }
        .padding(.horizontal, 16).padding(.top, 15).padding(.bottom, 10)
        .frame(width: Marco.ancho, height: Marco.alto)
        .background { Image(decorative: Marco.muro(Marco.color(c)), scale: 2).resizable() }
        .overlay(Perlas(color: Color(pigmento: Marco.color(c) == "blanco" ? "ocre" : "blanco"), radio: 12).padding(7).allowsHitTesting(false))
        .overlay(brillo.allowsHitTesting(false))
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color(red: 0.09, green: 0.065, blue: 0.055), lineWidth: 5))
    }

    private var cinta: some View {
        RoundedRectangle(cornerRadius: 5).fill(ImagePaint(image: Image(decorative: Marco.muro("yeso"), scale: 2))).overlay(RoundedRectangle(cornerRadius: 5).stroke(tinta, lineWidth: 2.4))
    }

    /// Renders rules text with Magic-style italicized reminder text in parentheses and paragraph breaks.
    private func textoRegla(_ en: Bool, _ tam: CGFloat) -> some View {
        let bruto = en ? c.regla.en : (oculta || sinCuadro ? c.reglaTapada : c.regla.es)
        let color = en ? Color(pigmento: "granate") : tinta
        let parrafos = bruto.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        return VStack(spacing: max(2.5, tam * 0.22)) {
            ForEach(Array(parrafos.enumerated()), id: \.offset) { _, p in
                Text(formateaRegla(p, tam: tam, color: color, gastar: !en && c.gastada == true))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .contentShape(Rectangle()).id(en).transition(.opacity)
    }
    private func formateaRegla(_ s: String, tam: CGFloat, color: Color, gastar: Bool) -> AttributedString {
        var out = AttributedString(), nota = false, idx = 0, buf = ""
        func vuelca() {
            guard !buf.isEmpty else { return }
            let f = nota ? Letra.cursiva(tam * 0.92) : Letra.texto(tam)
            let base = nota ? color.opacity(0.8) : color
            if gastar {
                var i = buf.startIndex
                while i < buf.endIndex {
                    let esEsp = buf[i].isWhitespace
                    var j = buf.index(after: i)
                    while j < buf.endIndex && buf[j].isWhitespace == esEsp { j = buf.index(after: j) }
                    var seg = AttributedString(buf[i..<j]); seg.font = f
                    if !esEsp { seg.foregroundColor = idx % 3 == 1 ? tinta.opacity(0.13) : base; idx += 1 }
                    else { seg.foregroundColor = base }
                    out += seg; i = j
                }
            } else {
                var seg = AttributedString(buf); seg.font = f; seg.foregroundColor = base
                out += seg
            }
            buf = ""
        }
        for ch in s {
            if ch == "(", !nota { vuelca(); nota = true; buf.append(ch) }
            else if ch == ")", nota { buf.append(ch); vuelca(); nota = false }
            else { buf.append(ch) }
        }
        vuelca(); return out
    }
    private func textoSabor(_ en: Bool, _ tam: CGFloat) -> some View {
        let s = en ? c.sabor.en : c.sabor.es
        let attr: AttributedString = {
            guard !en, c.gastada == true else { return AttributedString(s) }
            return s.split(separator: " ").enumerated().reduce(into: AttributedString()) { r, x in
                var w = AttributedString((x.offset > 0 ? " " : "") + x.element)
                if x.offset % 3 == 1 { w.foregroundColor = tinta.opacity(0.13) }
                r += w
            }
        }()
        return Text(attr).font(Letra.cursiva(tam)).foregroundStyle(en ? Color(pigmento: "granate") : tinta).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).contentShape(Rectangle()).id(en).transition(.opacity)
    }

    /// The scene, its figures standing a little in front of the wall — or bare fresco plaster when hidden for Stage 1.
    @ViewBuilder private var cuadro: some View {
        if sinCuadro {
            ZStack {
                Image(decorative: Marco.muro("yeso"), scale: 2).resizable().scaledToFill()
                Image(decorative: Pared.hueco("pardo", 260, 170, c.numero), scale: 2).resizable().frame(width: 260, height: 170).opacity(0.85)
                if let sonido {
                    Button(action: sonido) {
                        VStack(spacing: 8) {
                            Image(systemName: "speaker.wave.2.fill").font(.system(size: 38, weight: .bold))
                                .foregroundStyle(Color(pigmento: "blanco"))
                                .frame(width: 84, height: 84)
                                .background(Circle().fill(Color(pigmento: "rojo")).overlay(Circle().strokeBorder(tinta, lineWidth: 3)))
                                .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                            Text("Escuchar").font(Letra.titulo(18)).foregroundStyle(tinta)
                                .padding(.horizontal, 12).padding(.vertical, 3)
                                .background(Capsule().fill(Color(pigmento: "yeso").opacity(0.92)).overlay(Capsule().strokeBorder(tinta, lineWidth: 1.5)))
                        }
                    }.buttonStyle(.plain)
                }
            }
        } else if let p {
            TimelineView(.animation(paused: quieta)) { t in
                let f = brio.fuerza(t.date)
                ZStack {
                    CapaView(piezas: p.fondo, fecha: t.date, fuerza: f).scaleEffect(1.07).offset(x: -inclina.width * 6, y: -inclina.height * 6)
                    CapaView(piezas: p.figura, fecha: t.date, fuerza: f).scaleEffect(1.01)
                        .shadow(color: .black.opacity(0.35), radius: 2, x: 2 - inclina.width * 4, y: 3 - inclina.height * 4).offset(x: inclina.width * 7, y: inclina.height * 7)
                }
            }
            .task(id: agitada) {
                if agitada { brio.empieza(); quieta = false } else if !quieta {
                    brio.acaba()
                    try? await Task.sleep(for: .seconds(Brio.reposo + 0.1))
                    if !Task.isCancelled { quieta = true }
                }
            }
        } else { Color(pigmento: "yeso") }
    }

    private var brillo: some View {
        LinearGradient(colors: [.clear, .white.opacity(0.28), .clear], startPoint: UnitPoint(x: inclina.width - 0.1, y: inclina.height - 0.1), endPoint: UnitPoint(x: inclina.width + 0.9, y: inclina.height + 0.9))
            .blendMode(.softLight).opacity(min(1, hypot(inclina.width, inclina.height) * 2))
    }
}
