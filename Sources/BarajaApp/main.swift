import AVFoundation
import Baraja
import BarajaVista
import SwiftUI

@MainActor @Observable final class Mesa {
    var cartas: [Carta] = []
    var fallo: String?
    var quietas: [String: Pintura] = [:]
    var vivas: [String: Pintura] = [:]
    private var coleccion: Coleccion?
    private var pintando: Set<String> = []
    /// The moving cards most recently looked at; older ones are painted again when wanted.
    private var recientes: [String] = []
    private let voz = AVSpeechSynthesizer()

    init() {
        do { let c = try Coleccion(); coleccion = c; cartas = c.cartas } catch { fallo = "\(error)" }
        for c in cartas { pinta(c, viva: false) }
    }

    /// Paints a card in the background. The moving version is painted the first time it is wanted.
    func pinta(_ c: Carta, viva: Bool) {
        guard let col = coleccion, (viva ? vivas : quietas)[c.lema] == nil, pintando.insert("\(c.lema)\(viva)").inserted else { return }
        Task.detached(priority: viva ? .userInitiated : .utility) {
            do {
                let p = try Pintura(col.arte(c), viva: viva)
                await MainActor.run { if viva { self.guardaViva(c.lema, p) } else { self.quietas[c.lema] = p } }
            } catch { await MainActor.run { self.fallo = "\(error)" } }
        }
    }

    private func guardaViva(_ l: String, _ p: Pintura) {
        vivas[l] = p; recientes.append(l)
        if recientes.count > 4 { let v = recientes.removeFirst(); vivas[v] = nil; pintando.remove("\(v)true") }
    }

    func di(_ s: String) {
        voz.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: s)
        u.voice = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "es-ES" }.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "es-ES")
        u.rate = 0.42
        voz.speak(u)
    }
}

/// A card that leans toward the pointer.
struct CartaInclinada: View {
    let c: Carta, mesa: Mesa, escala: CGFloat, interactiva: Bool
    @State private var i = CGSize.zero
    @State private var encima = false

    var body: some View {
        CartaView(c, encima || interactiva ? mesa.vivas[c.lema] ?? mesa.quietas[c.lema] : mesa.quietas[c.lema], inclina: i, interactiva: interactiva)
            .scaleEffect(escala).frame(width: Marco.ancho * escala, height: Marco.alto * escala)
            .rotation3DEffect(.degrees(i.width * 11), axis: (0, 1, 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-i.height * 11), axis: (1, 0, 0), perspective: 0.5)
            .shadow(color: .black.opacity(0.55), radius: encima ? 18 : 7, x: -i.width * 14, y: 7 - i.height * 10)
            .scaleEffect(encima && !interactiva ? 1.05 : 1)
            .onContinuousHover { f in
                switch f {
                case .active(let p):
                    withAnimation(.interactiveSpring(duration: 0.18)) { encima = true; i = CGSize(width: p.x / (Marco.ancho * escala) * 2 - 1, height: p.y / (Marco.alto * escala) * 2 - 1) }
                    mesa.pinta(c, viva: true)
                case .ended: withAnimation(.spring(duration: 0.6, bounce: 0.35)) { encima = false; i = .zero }
                }
            }
            .onAppear { if interactiva { mesa.pinta(c, viva: true) } }
    }
}

struct Detalle: View {
    let c: Carta, mesa: Mesa
    var claro: Color { Color(pigmento: "blanco") }
    var body: some View {
        HStack(alignment: .center, spacing: 52) {
            CartaInclinada(c: c, mesa: mesa, escala: 1.28, interactiva: true)
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.titulo).font(.custom("Luminari", size: 46))
                    Text(c.en).font(.custom("HoeflerText-Italic", size: 23)).opacity(0.75)
                }
                if !c.formas.isEmpty {
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 7) {
                        ForEach(c.formas, id: \.self) { f in Button(f) { mesa.di(f.replacingOccurrences(of: "…", with: "")) }.buttonStyle(.plain).font(.custom("Hoefler Text", size: 20)) }
                    }
                }
                HStack(spacing: 10) {
                    boton("La palabra") { mesa.di(c.lema) }
                    boton("La regla") { mesa.di(c.regla.es) }
                    boton("El dicho") { mesa.di(c.sabor.es) }
                }
                if let x = c.sabor.contexto { Text(x).font(.custom("Hoefler Text", size: 16.5)).lineSpacing(3).opacity(0.88).fixedSize(horizontal: false, vertical: true) }
                Text("Word no. \(c.rango) in Spanish by frequency · \(c.rareza.rawValue)").font(.custom("Hoefler Text", size: 13)).opacity(0.55)
            }
            .foregroundStyle(claro).frame(width: 350, alignment: .leading)
        }
    }
    func boton(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Label(t, systemImage: "speaker.wave.2.fill").font(.custom("Hoefler Text", size: 14)).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(Color(pigmento: "rojo"))).overlay(Capsule().stroke(claro.opacity(0.5), lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

struct Album: View {
    let mesa: Mesa
    @State var abierta: Carta?
    let escala: CGFloat = 0.72

    var body: some View {
        ZStack {
            Color(red: 0.105, green: 0.085, blue: 0.075).ignoresSafeArea()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Marco.ancho * escala, maximum: Marco.ancho * escala + 40), spacing: 26)], spacing: 26) {
                    ForEach(mesa.cartas) { c in
                        CartaInclinada(c: c, mesa: mesa, escala: escala, interactiva: false).onTapGesture { abre(c) }
                    }
                }.padding(34)
            }
            .blur(radius: abierta == nil ? 0 : 14).allowsHitTesting(abierta == nil)
            if let c = abierta {
                Color.black.opacity(0.62).ignoresSafeArea().onTapGesture { abre(nil) }
                Detalle(c: c, mesa: mesa).id(c.lema).transition(.scale(scale: 0.92).combined(with: .opacity))
            }
            if let f = mesa.fallo { Text(f).padding().background(.red).foregroundStyle(.white) }
        }
        .frame(minWidth: 980, minHeight: 740)
        .focusable().focusEffectDisabled()
        .onKeyPress(.escape) { abre(nil); return .handled }
        .onKeyPress(.rightArrow) { mueve(1) }
        .onKeyPress(.leftArrow) { mueve(-1) }
        .onAppear { if let l = ProcessInfo.processInfo.environment["BARAJA_ABRE"] { abierta = mesa.cartas.first { $0.lema == l } } }
    }
    func abre(_ c: Carta?) { withAnimation(.spring(duration: 0.35, bounce: 0.2)) { abierta = c } }
    func mueve(_ d: Int) -> KeyPress.Result {
        guard let a = abierta, let k = mesa.cartas.firstIndex(of: a) else { return .ignored }
        abre(mesa.cartas[(k + d + mesa.cartas.count) % mesa.cartas.count]); return .handled
    }
}

struct BarajaApp: App {
    /// Made once: a Mesa starts painting as soon as it exists.
    static let mesa = Mesa()
    init() { NSApplication.shared.setActivationPolicy(.regular); NSApplication.shared.activate() }
    var body: some Scene { WindowGroup("Baraja") { Album(mesa: Self.mesa) }.defaultSize(width: 1260, height: 880).windowStyle(.hiddenTitleBar) }
}
BarajaApp.main()
