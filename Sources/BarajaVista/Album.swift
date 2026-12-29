#if os(macOS)
import Baraja
import SwiftUI

/// A card that leans toward the pointer.
struct CartaInclinada: View {
    let c: Carta, taller: Taller, escala: CGFloat, interactiva: Bool
    @State private var i = CGSize.zero
    @State private var encima = false
    @State private var saluda = false

    var body: some View {
        CartaView(c, taller.pintura(c, grande: interactiva), inclina: i, interactiva: interactiva, agitada: encima || saluda)
            .scaleEffect(escala).frame(width: Marco.ancho * escala, height: Marco.alto * escala)
            .rotation3DEffect(.degrees(i.width * 11), axis: (0, 1, 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-i.height * 11), axis: (1, 0, 0), perspective: 0.5)
            .shadow(color: .black.opacity(0.55), radius: encima ? 18 : 7, x: -i.width * 14, y: 7 - i.height * 10)
            .scaleEffect(encima && !interactiva ? 1.05 : 1)
            .onContinuousHover { f in
                switch f {
                case .active(let p):
                    withAnimation(.interactiveSpring(duration: 0.18)) { encima = true; i = CGSize(width: p.x / (Marco.ancho * escala) * 2 - 1, height: p.y / (Marco.alto * escala) * 2 - 1) }
                case .ended: withAnimation(.spring(duration: 0.6, bounce: 0.35)) { encima = false; i = .zero }
                }
            }
            .task { if interactiva { saluda = true; try? await Task.sleep(for: .seconds(c.saludo)); saluda = false } }
    }
}

struct Detalle: View {
    let c: Carta, taller: Taller
    var claro: Color { Color(pigmento: "blanco") }
    var body: some View {
        HStack(alignment: .center, spacing: 52) {
            CartaInclinada(c: c, taller: taller, escala: 1.28, interactiva: true)
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.titulo).font(Letra.titulo(46))
                    Text(c.en).font(Letra.cursiva(23)).opacity(0.75)
                }
                if !c.formas.isEmpty {
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 7) {
                        ForEach(c.formas, id: \.self) { f in Button(f) { taller.di(f.replacingOccurrences(of: "…", with: "")) }.buttonStyle(.plain).font(Letra.texto(20)) }
                    }
                }
                HStack(spacing: 10) {
                    boton("La palabra") { taller.di(c.lema) }
                    boton("La regla") { taller.di(c.regla.es, .regla) }
                    if !c.sabor.es.isEmpty { boton("El dicho") { taller.di(c.sabor.es, .dicho) } }
                }
                if let x = c.sabor.contexto { Text(x).font(Letra.texto(16.5)).lineSpacing(3).opacity(0.88).fixedSize(horizontal: false, vertical: true) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.rango > 50000 ? "Not among the 50,000 most common words in Spanish" : "Word no. \(c.rango.formatted()) in Spanish by frequency")
                    if let m = taller.medidas[c.lema] { Text("Drawing it changes your chance of winning by \(m >= 0 ? "+" : "−")\(String(format: "%.1f", abs(m))) points, over thousands of simulated matches") }
                }.font(Letra.texto(13)).opacity(0.6)
            }
            .foregroundStyle(claro).frame(width: 350, alignment: .leading)
        }
    }
    func boton(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Label(t, systemImage: "speaker.wave.2.fill").font(Letra.texto(14)).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(Color(pigmento: "rojo"))).overlay(Capsule().stroke(claro.opacity(0.5), lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

/// Every card there is, on shelves.
public struct Album: View {
    let taller: Taller
    public init(_ taller: Taller) { self.taller = taller }
    @State var abierta: Carta?
    @State var filtro: Estante?
    @State var jugando = false
    @State var drafteando = false
    /// The question and the first match: shown once, and again from the ? button.
    @State var bienvenida = false
    let escala: CGFloat = 0.72

    public var body: some View {
        if bienvenida { BienvenidaView(taller) { drafteando = true } sal: { withAnimation { bienvenida = false } } } else if jugando { PartidaView(taller) { withAnimation { jugando = false } } } else if drafteando { DraftView(taller) { withAnimation { drafteando = false } } } else { estantería }
    }
    private var estantería: some View {
        ZStack {
            Marco.mesa.ignoresSafeArea()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Marco.ancho * escala, maximum: Marco.ancho * escala + 40), spacing: 26)], spacing: 26) {
                    ForEach(taller.cartas.filter { filtro == nil || Estante($0) == filtro }) { c in
                        CartaInclinada(c: c, taller: taller, escala: escala, interactiva: false).onTapGesture { abre(c) }
                    }
                }.padding(.horizontal, 34).padding(.bottom, 34).padding(.top, 84)
            }
            .overlay(alignment: .top) {
                HStack(spacing: 8) {
                    Button { withAnimation { drafteando = true } } label: { Text("Draft").font(Letra.titulo(18)).padding(.horizontal, 16).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "azul"))
                    Button { withAnimation { jugando = true } } label: { Text("Jugar").font(Letra.titulo(18)).padding(.horizontal, 16).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "rojo"))
                    Button { withAnimation { bienvenida = true } } label: { Text("?").font(Letra.titulo(18)).padding(.horizontal, 11).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Cómo se juega")
                    ForEach(Estante.allCases, id: \.self) { e in
                        Button { withAnimation(.snappy) { filtro = filtro == e ? nil : e } } label: {
                            HStack(spacing: 6) {
                                MarcaView(e, 20)
                                Text(e.nombre).font(Letra.titulo(15))
                            }
                            .padding(.horizontal, 12).padding(.vertical, 6).foregroundStyle(Color(pigmento: "blanco"))
                            .background(Capsule().fill(Color(pigmento: "granate").opacity(filtro == e ? 1 : 0.35)))
                        }.buttonStyle(.plain)
                    }
                }.padding(.top, 30).padding(.bottom, 12).frame(maxWidth: .infinity).background(Marco.mesa.opacity(0.93))
            }
            .blur(radius: abierta == nil ? 0 : 14).allowsHitTesting(abierta == nil)
            if let c = abierta {
                Color.black.opacity(0.62).ignoresSafeArea().onTapGesture { abre(nil) }
                Detalle(c: c, taller: taller).id(c.lema).transition(.scale(scale: 0.92).combined(with: .opacity))
            }
            if let f = taller.fallo { Text(f).padding().background(.red).foregroundStyle(.white) }
        }
        .frame(minWidth: 980, minHeight: 740)
        .focusable().focusEffectDisabled()
        .onKeyPress(.escape) { abre(nil); return .handled }
        .onKeyPress(.rightArrow) { mueve(1) }
        .onKeyPress(.leftArrow) { mueve(-1) }
        .onAppear { if PartidaView.pendiente(taller) { jugando = true } else if taller.guia.magic == nil { bienvenida = true }; if let l = ProcessInfo.processInfo.environment["BARAJA_ABRE"] { abierta = taller.cartas.first { $0.lema == l } } }
    }
    func abre(_ c: Carta?) { withAnimation(.spring(duration: 0.35, bounce: 0.2)) { abierta = c } }
    func mueve(_ d: Int) -> KeyPress.Result {
        guard let a = abierta, let k = taller.cartas.firstIndex(of: a) else { return .ignored }
        abre(taller.cartas[(k + d + taller.cartas.count) % taller.cartas.count]); return .handled
    }
}
#endif
