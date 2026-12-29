import AVFoundation
import Baraja
import SwiftUI

/// The cards, painted as they are needed, and the Spanish voice. Made once and shared by every screen.
@MainActor @Observable public final class Taller {
    public internal(set) var cartas: [Carta] = []
    public internal(set) var fallo: String?
    public internal(set) var medidas: [String: Double] = [:]
    public internal(set) var quietas: [String: Pintura] = [:]
    public internal(set) var vivas: [String: Pintura] = [:]
    public private(set) var coleccion: Coleccion?
    private var pintando: Set<String> = []
    /// The moving cards most recently looked at; older ones are painted again when wanted.
    private var recientes: [String] = []
    private let voz = AVSpeechSynthesizer()
    /// What the player has said and how well he remembers it: the more forgotten a word, the more worn its picture.
    public let diario = Diario()
    public private(set) var memoria: Memoria
    /// No voice, for matches nobody is listening to. BARAJA_CALLADO=1 starts that way.
    public var callado = ProcessInfo.processInfo.environment["BARAJA_CALLADO"] == "1"

    public init(pinta todas: Bool = true) {
        memoria = Memoria(diario.respuestas)
        do { let c = try Coleccion(); coleccion = c; cartas = c.cartas.filter { $0.ficha != true }; medidas = c.medidas } catch { fallo = "\(error)" }
        if todas { for c in cartas { pinta(c, viva: false) } }
    }

    /// Paints a card in the background. The moving version is painted the first time it is wanted.
    public func pinta(_ c: Carta, viva: Bool) {
        guard let col = coleccion, (viva ? vivas : quietas)[c.lema] == nil, pintando.insert("\(c.lema)\(viva)").inserted else { return }
        let desgaste = memoria.desgaste(c.lema)
        Task.detached(priority: viva ? .userInitiated : .utility) {
            do {
                let p = try Pintura(col.arte(c), viva: viva, escala: viva ? 2 : 1.25, desgaste: desgaste)
                await MainActor.run { if viva { self.guardaViva(c.lema, p) } else { self.quietas[c.lema] = p } }
            } catch { await MainActor.run { self.fallo = "\(error)" } }
        }
    }

    private func guardaViva(_ l: String, _ p: Pintura) {
        vivas[l] = p; recientes.append(l)
        if recientes.count > 4 { let v = recientes.removeFirst(); vivas[v] = nil; pintando.remove("\(v)true") }
    }

    /// Writes an answer down, and restores or wears the picture of its word.
    public func anota(_ r: Respuesta) {
        diario.escribe(r, en: "formas.jsonl"); memoria.anota(r)
        guard r.intento == 1, let c = coleccion?.cartas.first(where: { $0.lema == r.carta }) else { return }
        vivas[c.lema] = nil; recientes.removeAll { $0 == c.lema }; pintando.remove("\(c.lema)true")
        let desgaste = memoria.desgaste(c.lema)
        Task.detached(priority: .utility) { [coleccion] in
            guard let p = try? Pintura(coleccion!.arte(c), viva: false, escala: 1.25, desgaste: desgaste) else { return }
            await MainActor.run { self.quietas[c.lema] = p }
        }
    }

    public func di(_ s: String) {
        guard !callado else { return }
        voz.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: s)
        u.voice = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "es-ES" }.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "es-ES")
        u.rate = 0.42
        voz.speak(u)
    }
}

/// A card that leans toward the pointer.
struct CartaInclinada: View {
    let c: Carta, taller: Taller, escala: CGFloat, interactiva: Bool
    @State private var i = CGSize.zero
    @State private var encima = false

    var body: some View {
        CartaView(c, encima || interactiva ? taller.vivas[c.lema] ?? taller.quietas[c.lema] : taller.quietas[c.lema], inclina: i, interactiva: interactiva)
            .scaleEffect(escala).frame(width: Marco.ancho * escala, height: Marco.alto * escala)
            .rotation3DEffect(.degrees(i.width * 11), axis: (0, 1, 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-i.height * 11), axis: (1, 0, 0), perspective: 0.5)
            .shadow(color: .black.opacity(0.55), radius: encima ? 18 : 7, x: -i.width * 14, y: 7 - i.height * 10)
            .scaleEffect(encima && !interactiva ? 1.05 : 1)
            .onContinuousHover { f in
                switch f {
                case .active(let p):
                    withAnimation(.interactiveSpring(duration: 0.18)) { encima = true; i = CGSize(width: p.x / (Marco.ancho * escala) * 2 - 1, height: p.y / (Marco.alto * escala) * 2 - 1) }
                    taller.pinta(c, viva: true)
                case .ended: withAnimation(.spring(duration: 0.6, bounce: 0.35)) { encima = false; i = .zero }
                }
            }
            .onAppear { if interactiva { taller.pinta(c, viva: true) } }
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
                    boton("La regla") { taller.di(c.regla.es) }
                    boton("El dicho") { taller.di(c.sabor.es) }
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
    @State var filtro: String?
    @State var jugando = false
    let escala: CGFloat = 0.72

    /// The album's shelves: the five colors, things, places, grammar.
    static let estantes: [(String, String)] = Mana.allCases.map { ($0.nombre, $0.mundo) } + [("cosas", "las cosas"), ("lugares", "los lugares"), ("gramática", "la gramática")]
    func estante(_ c: Carta) -> String { c.tipo == "Gramática" ? "gramática" : c.esLugar ? "lugares" : c.colores.first?.nombre ?? "cosas" }

    public var body: some View {
        if jugando { PartidaView(taller) { withAnimation { jugando = false } } } else { estantería }
    }
    private var estantería: some View {
        ZStack {
            Color(red: 0.105, green: 0.085, blue: 0.075).ignoresSafeArea()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Marco.ancho * escala, maximum: Marco.ancho * escala + 40), spacing: 26)], spacing: 26) {
                    ForEach(taller.cartas.filter { filtro == nil || estante($0) == filtro }) { c in
                        CartaInclinada(c: c, taller: taller, escala: escala, interactiva: false).onTapGesture { abre(c) }
                    }
                }.padding(.horizontal, 34).padding(.bottom, 34).padding(.top, 84)
            }
            .overlay(alignment: .top) {
                HStack(spacing: 8) {
                    Button { withAnimation { jugando = true } } label: { Text("Jugar").font(Letra.titulo(18)).padding(.horizontal, 16).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "rojo"))
                    ForEach(Self.estantes, id: \.0) { e in
                        Button { withAnimation(.snappy) { filtro = filtro == e.0 ? nil : e.0 } } label: {
                            HStack(spacing: 6) {
                                if let m = Mana.allCases.first(where: { $0.nombre == e.0 }) { SimboloView(m, 20) }
                                Text(e.1).font(Letra.titulo(15))
                            }
                            .padding(.horizontal, 12).padding(.vertical, 6).foregroundStyle(Color(pigmento: "blanco"))
                            .background(Capsule().fill(Color(pigmento: "granate").opacity(filtro == e.0 ? 1 : 0.35)))
                        }.buttonStyle(.plain)
                    }
                }.padding(.top, 30).padding(.bottom, 12).frame(maxWidth: .infinity).background(Color(red: 0.105, green: 0.085, blue: 0.075).opacity(0.93))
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
        .onAppear { if let l = ProcessInfo.processInfo.environment["BARAJA_ABRE"] { abierta = taller.cartas.first { $0.lema == l } } }
    }
    func abre(_ c: Carta?) { withAnimation(.spring(duration: 0.35, bounce: 0.2)) { abierta = c } }
    func mueve(_ d: Int) -> KeyPress.Result {
        guard let a = abierta, let k = taller.cartas.firstIndex(of: a) else { return .ignored }
        abre(taller.cartas[(k + d + taller.cartas.count) % taller.cartas.count]); return .handled
    }
}

