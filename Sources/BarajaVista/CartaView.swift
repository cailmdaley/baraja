import Baraja
import SwiftUI

/// The picture of one card, painted and ready: each layer as a loop of frames (one if nothing moves).
public struct Pintura: Sendable {
    public var fondo: [CGImage], figura: [CGImage]
    public static let fotogramas = 12, periodo = 2.4

    public init(_ arte: Arte, viva: Bool, escala: CGFloat = 2, desgaste: Double = 0.3) throws {
        func bucle(_ capa: Arte.Capa) throws -> [CGImage] {
            let n = viva && arte.seMueve(capa) ? Self.fotogramas : 1
            return try (0..<n).map { try arte.pinta(capa, escala: escala, t: Double($0) / Double(n), desgaste: desgaste) }
        }
        fondo = try bucle(.fondo); figura = try bucle(.figura)
    }
    func cuadro(_ capa: [CGImage], _ fecha: Date) -> CGImage {
        capa[Int(fecha.timeIntervalSinceReferenceDate / Self.periodo * Double(capa.count)) % capa.count]
    }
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
public struct CartaView: View {
    let c: Carta, p: Pintura?, inclina: CGSize, interactiva: Bool
    @State private var regla = false
    @State private var sabor = false

    public init(_ c: Carta, _ p: Pintura?, inclina: CGSize = .zero, interactiva: Bool = false) { self.c = c; self.p = p; self.inclina = inclina; self.interactiva = interactiva }

    var tinta: Color { Color(pigmento: "tinta") }

    public var body: some View {
        VStack(spacing: 7) {
            HStack(alignment: .center) {
                Text(c.titulo).font(Letra.titulo(27)).foregroundStyle(tinta).lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                if let d = c.da, c.esLugar { SimboloView(d == "*" ? nil : Mana(d.first!), 27) } else { CosteView(c.coste, 26) }
            }
            .padding(.leading, 13).padding(.trailing, 7).frame(height: 40).background(cinta)

            cuadro.frame(width: 328, height: 246)
                .clipShape(RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).stroke(tinta, lineWidth: 3))

            HStack {
                Text(c.subtipo.map { "\(c.tipo) · \($0)" } ?? c.tipo).font(Letra.titulo(15)).foregroundStyle(tinta)
                Spacer()
                Rectangle().fill(Marco.rareza(c.rareza)).overlay(Rectangle().stroke(tinta, lineWidth: 1.6)).frame(width: 11, height: 11).rotationEffect(.degrees(45))
            }
            .padding(.horizontal, 13).frame(height: 27).background(cinta)

            VStack(spacing: 8) {
                Spacer(minLength: 0)
                texto(c.regla, regla, Letra.texto(19)).onTapGesture { if interactiva { withAnimation(.snappy) { regla.toggle() } } }
                if !c.sabor.es.isEmpty { Rectangle().fill(tinta.opacity(0.3)).frame(width: 90, height: 1) }
                texto(c.sabor, sabor, Letra.cursiva(17)).onTapGesture { if interactiva { withAnimation(.snappy) { sabor.toggle() } } }
                if let f = c.sabor.fuente { Text(f).font(Letra.texto(12)).foregroundStyle(tinta.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, c.fuerza == nil ? 0 : 30) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).padding(.bottom, c.fuerza == nil ? 0 : 6).frame(width: 328).frame(maxHeight: .infinity)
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

    private func texto(_ t: Texto, _ en: Bool, _ f: Font) -> some View {
        Text(en ? t.en : t.es).font(f).foregroundStyle(en ? Color(pigmento: "granate") : tinta).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).contentShape(Rectangle()).id(en).transition(.opacity)
    }

    /// The scene, its figures standing a little in front of the wall.
    @ViewBuilder private var cuadro: some View {
        if let p {
            TimelineView(.animation(minimumInterval: Pintura.periodo / Double(Pintura.fotogramas), paused: p.figura.count + p.fondo.count == 2)) { t in
                ZStack {
                    Image(decorative: p.cuadro(p.fondo, t.date), scale: 1).resizable().scaleEffect(1.07).offset(x: -inclina.width * 6, y: -inclina.height * 6)
                    Image(decorative: p.cuadro(p.figura, t.date), scale: 1).resizable().scaleEffect(1.01)
                        .shadow(color: .black.opacity(0.35), radius: 2, x: 2 - inclina.width * 4, y: 3 - inclina.height * 4).offset(x: inclina.width * 7, y: inclina.height * 7)
                }
            }
        } else { Color(pigmento: "yeso") }
    }

    private var brillo: some View {
        LinearGradient(colors: [.clear, .white.opacity(0.28), .clear], startPoint: UnitPoint(x: inclina.width - 0.1, y: inclina.height - 0.1), endPoint: UnitPoint(x: inclina.width + 0.9, y: inclina.height + 0.9))
            .blendMode(.softLight).opacity(min(1, hypot(inclina.width, inclina.height) * 2))
    }
}
