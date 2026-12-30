#if os(iOS)
import Baraja
import CoreMotion
import SwiftUI

/// Every card there is, on shelves, for a phone held in one hand: everything to press is at the bottom.
public struct Album: View {
    enum SubColeccion: String, CaseIterable { case tengo = "Tengo", faltan = "Faltan", gastadas = "Gastadas" }

    let taller: Taller
    @State private var abierta: Carta?
    @State private var jugando = false
    @State private var drafteando = false
    @State private var mazos = false
    @State private var datos = false
    @State private var soloColeccion = false
    @State private var sub = SubColeccion.tengo
    /// The question and the first match: shown once, and again from the ? button.
    @State private var bienvenida = false
    @State private var luegoDraft = false
    @State private var estante = Estante.blanco
    @AppStorage("cartasPorFila") private var porFila = 2
    @Namespace private var sitio

    private let estantes: [(estante: Estante, cartas: [Carta])]

    public init(_ taller: Taller) {
        self.taller = taller
        let g = Dictionary(grouping: taller.cartas, by: Estante.init)
        estantes = Estante.allCases.map { ($0, g[$0] ?? []) }
    }

    public var body: some View {
        let _ = taller.versionDiario
        let colStats = taller.estadisticas().coleccion
        let inv = colStats.porCarta
        let unicas = colStats.unicas
        let totalCopias = colStats.copias
        let totalGastadas = colStats.gastadas

        let visibles: [(estante: Estante, cartas: [Carta])] = estantes.compactMap { e in
            guard soloColeccion else { return e }
            if e.estante == .lugares { return nil }
            let filtradas = e.cartas.filter { c in
                let p = inv[c.lema] ?? Estadisticas.Posesion()
                switch sub {
                case .tengo: return p.total > 0
                case .faltan: return p.total == 0
                case .gastadas: return p.gastadas > 0
                }
            }
            return filtradas.isEmpty ? nil : (e.estante, filtradas)
        }

        ScrollViewReader { lector in
            ScrollView {
                if soloColeccion {
                    VStack(spacing: 8) {
                        HStack {
                            Text("\(unicas) / \(colStats.draftables) palabras · \(totalCopias) cartas" + (totalGastadas > 0 ? " · \(totalGastadas) gast." : ""))
                                .font(Letra.titulo(16)).foregroundStyle(Color(pigmento: "blanco"))
                            Spacer()
                        }
                        HStack(spacing: 6) {
                            ForEach(SubColeccion.allCases, id: \.self) { s in
                                Button { withAnimation(.snappy) { sub = s } } label: {
                                    Text(s.rawValue).font(Letra.titulo(13.5)).frame(maxWidth: .infinity).padding(.vertical, 6)
                                        .foregroundStyle(Color(pigmento: sub == s ? "tinta" : "blanco"))
                                        .background(Capsule().fill(Color(pigmento: sub == s ? "amarillo" : "piedra").opacity(sub == s ? 1 : 0.28)))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 14).padding(.top, 8)
                }
                if soloColeccion && visibles.isEmpty {
                    VStack(spacing: 14) {
                        Text(sub == .gastadas ? "No worn copies right now." : sub == .faltan ? "You own every draftable card in the set!" : "Your collection is empty — finish a draft to keep every card you pick.")
                            .font(Letra.cursiva(18)).foregroundStyle(Color(pigmento: "blanco")).opacity(0.85).multilineTextAlignment(.center)
                        if sub == .tengo {
                            Button { drafteando = true } label: { Text("Al draft").font(Letra.titulo(20)).frame(width: 200, height: 48) }.buttonStyle(Tablilla(color: "azul"))
                        }
                    }.padding(.horizontal, 24).padding(.top, 64)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: porFila), spacing: 14) {
                        ForEach(visibles, id: \.estante) { e in
                            Section {
                                ForEach(e.cartas) { c in
                                    let p = inv[c.lema] ?? Estadisticas.Posesion(), tot = p.total
                                    Button { abierta = c } label: {
                                        VStack(spacing: 5) {
                                            Estampa(c: c, taller: taller)
                                                .opacity(soloColeccion && sub == .faltan ? 0.52 : 1)
                                            if tot > 0 {
                                                Text(p.gastadas > 0 ? "×\(tot) · \(p.gastadas)*" : "×\(tot)")
                                                    .font(Letra.titulo(12))
                                                    .foregroundStyle(Color(pigmento: p.gastadas > 0 ? "tinta" : "blanco"))
                                                    .padding(.horizontal, 8).padding(.vertical, 1.5)
                                                    .background(Capsule().fill(Color(pigmento: p.gastadas > 0 ? "amarillo" : "piedra").opacity(p.gastadas > 0 ? 1 : 0.35)))
                                            }
                                        }
                                    }
                                    .buttonStyle(Pulsada()).matchedTransitionSource(id: c.lema, in: sitio) { $0.clipShape(.rect(cornerRadius: 9)) }
                                }
                            } header: { letrero(e.estante, e.cartas.count).id(e.estante) }
                        }
                    }
                    .scrollTargetLayout().padding(.horizontal, 14).padding(.bottom, 24)
                }
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Button { withAnimation(.snappy) { soloColeccion = false } } label: {
                            Text("Todas").font(Letra.titulo(14.5)).padding(.horizontal, 12).padding(.vertical, 7)
                                .foregroundStyle(Color(pigmento: !soloColeccion ? "tinta" : "blanco"))
                                .background(Capsule().fill(Color(pigmento: !soloColeccion ? "amarillo" : "piedra").opacity(!soloColeccion ? 1 : 0.25)))
                        }.buttonStyle(.plain)
                        Button { withAnimation(.snappy) { soloColeccion = true } } label: {
                            Text("Colección" + (unicas > 0 ? " (\(unicas))" : "")).font(Letra.titulo(14.5)).padding(.horizontal, 12).padding(.vertical, 7)
                                .foregroundStyle(Color(pigmento: soloColeccion ? "tinta" : "blanco"))
                                .background(Capsule().fill(Color(pigmento: soloColeccion ? "amarillo" : "piedra").opacity(soloColeccion ? 1 : 0.25)))
                        }.buttonStyle(.plain)
                    }
                    Spacer()
                    Button { datos = true } label: {
                        Label("Datos", systemImage: "chart.bar.fill").font(Letra.titulo(14.5)).padding(.horizontal, 12).frame(height: 34)
                    }.buttonStyle(Tablilla(color: "piedra"))
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Marco.mesa.opacity(0.94).ignoresSafeArea(edges: .top))
            }
            .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.4) { v in
                // The shelf in the middle of the screen: the last ones are too short to reach the top.
                if !v.isEmpty, let c = taller.cartas.first(where: { $0.lema == v[v.count / 2] }) { estante = Estante(c) }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 6) {
                HStack(spacing: 7) {
                    Button { drafteando = true } label: { Text("Draft").font(Letra.titulo(20)).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(Tablilla(color: "azul"))
                    Button { mazos = true } label: { Text("Mazos").font(Letra.titulo(20)).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(Tablilla(color: "verde"))
                    Button { jugando = true } label: { Text("Jugar").font(Letra.titulo(20)).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(Tablilla(color: "rojo"))
                    Button { bienvenida = true } label: { Text("?").font(Letra.titulo(20)).frame(width: 48, height: 50) }.buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Cómo se juega")
                }.padding(.horizontal, 8)
                HStack(spacing: 0) {
                    ForEach(Estante.allCases, id: \.self) { e in
                        Button { withAnimation(.snappy) { lector.scrollTo(e, anchor: .top) } } label: {
                            MarcaView(e, 31).scaleEffect(estante == e ? 1.22 : 1).opacity(estante == e ? 1 : 0.7).frame(maxWidth: .infinity, minHeight: 50).contentShape(.rect)
                        }.accessibilityLabel(e.nombre)
                    }
                }.buttonStyle(.plain)
                }.padding(.horizontal, 8).padding(.top, 6).background(alignment: .top) { Orilla() }.animation(.snappy, value: estante)
            }
        }
        .background(Marco.mesa)
        .simultaneousGesture(MagnifyGesture().onEnded { g in withAnimation(.snappy) { porFila = g.magnification > 1 ? 2 : 3 } })
        .fullScreenCover(item: $abierta) { c in Fichas(cartas: visibles.flatMap(\.cartas), taller: taller, lema: c.lema, sitio: sitio) }
        .fullScreenCover(isPresented: $bienvenida, onDismiss: { if luegoDraft { luegoDraft = false; drafteando = true } }) { BienvenidaView(taller) { luegoDraft = true } sal: { bienvenida = false } }
        .fullScreenCover(isPresented: $drafteando) { DraftView(taller) { drafteando = false } }
        .fullScreenCover(isPresented: $mazos, onDismiss: { if luegoDraft { luegoDraft = false; drafteando = true } }) { MazosView(taller, irAlDraft: { luegoDraft = true }) { mazos = false } }
        .fullScreenCover(isPresented: $datos) { EstadisticasView(taller) { datos = false } }
        .fullScreenCover(isPresented: $jugando) { PartidaView(taller) { jugando = false } }
        .overlay { if let f = taller.fallo { Text(f).padding().background(.red).foregroundStyle(.white) } }
        .preferredColorScheme(.dark)
        .onAppear { if PartidaView.pendiente(taller) { jugando = true } else if taller.guia.magic == nil { bienvenida = true }; if let l = ProcessInfo.processInfo.environment["BARAJA_ABRE"] { abierta = taller.cartas.first { $0.lema == l } } }
    }

    private func letrero(_ e: Estante, _ n: Int) -> some View {
        HStack(spacing: 10) {
            MarcaView(e, 26)
            Text(e.nombre).font(Letra.titulo(24)).fixedSize()
            Line().stroke(style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [0.01, 7])).frame(height: 3).opacity(0.45)
            Text("\(n)").font(Letra.texto(16)).opacity(0.6)
        }.foregroundStyle(Color(pigmento: "blanco")).padding(.top, 22).padding(.bottom, 2)
    }
}

private struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// The table's near edge, under the buttons: the cards slide beneath it.
private struct Orilla: View {
    var body: some View {
        Marco.mesa.ignoresSafeArea().overlay(alignment: .top) { LinearGradient(colors: [Marco.mesa.opacity(0), Marco.mesa], startPoint: .top, endPoint: .bottom).frame(height: 26).offset(y: -26).allowsHitTesting(false) }
    }
}

private struct Pulsada: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.96 : 1).animation(.snappy(duration: 0.18), value: c.isPressed) }
}

/// One small card on a shelf.
private struct Estampa: View {
    let c: Carta, taller: Taller
    @State private var imagen: CGImage?
    var body: some View {
        GeometryReader { g in
            let r = g.size.width * 17 / Marco.ancho
            ZStack {
                if let imagen { Image(decorative: imagen, scale: 1).resizable().interpolation(.high) } else { Color(pigmento: Marco.color(c)).opacity(0.35) }
            }
            .clipShape(.rect(cornerRadius: r))
            .background(RoundedRectangle(cornerRadius: r).fill(.black).shadow(color: .black.opacity(0.6), radius: 5, y: 4))
        }
        .aspectRatio(Marco.ancho / Marco.alto, contentMode: .fit)
        .accessibilityLabel(c.titulo)
        .task(id: c.lema) { imagen = await taller.estampa(c) }
    }
}

/// The open cards, side by side: swipe to the next, pull down to put it back.
private struct Fichas: View {
    let cartas: [Carta], taller: Taller
    @State var lema: String?
    let sitio: Namespace.ID
    @State private var inclinacion = Inclinacion()
    @Environment(\.dismiss) private var cierra

    init(cartas: [Carta], taller: Taller, lema: String, sitio: Namespace.ID) { self.cartas = cartas; self.taller = taller; _lema = State(initialValue: lema); self.sitio = sitio }

    private var carta: Carta? { cartas.first { $0.lema == lema } }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(cartas) { c in Ficha(c: c, taller: taller, inclinacion: c.lema == lema ? inclinacion : nil).containerRelativeFrame(.horizontal) }
            }.scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging).scrollPosition(id: $lema).scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 8) {
                Button { cierra() } label: { Image(systemName: "chevron.down").font(.system(size: 17, weight: .bold)).frame(width: 46, height: 46).background(Circle().fill(Color(pigmento: "tierra"))) }.accessibilityLabel("cerrar")
                if let c = carta {
                    boton("La palabra", c.lema, .palabra); boton("La regla", c.regla.es, .regla)
                    if !c.sabor.es.isEmpty { boton("El dicho", c.sabor.es, .dicho) }
                }
            }.buttonStyle(Pulsada()).foregroundStyle(Color(pigmento: "blanco")).padding(.horizontal, 14).padding(.top, 8).background(alignment: .top) { Orilla() }
        }
        .background(Marco.mesa)
        .sensoryFeedback(.selection, trigger: lema)
        .onAppear { inclinacion.empieza() }.onDisappear { inclinacion.para() }
        .navigationTransition(.zoom(sourceID: lema ?? "", in: sitio))
        .preferredColorScheme(.dark)
    }

    private func boton(_ t: String, _ dice: String, _ quien: Papel) -> some View {
        Button { taller.di(dice, quien) } label: {
            Text(t).font(Letra.titulo(16)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(Color(pigmento: "rojo"))).overlay(Capsule().strokeBorder(Color(pigmento: "blanco").opacity(0.4), lineWidth: 1))
        }.accessibilityHint("lo dice en voz alta")
    }
}

/// One open card with what there is to know about its word.
private struct Ficha: View {
    let c: Carta, taller: Taller
    /// Only the card in the middle leans; the ones waiting at the sides lie flat.
    let inclinacion: Inclinacion?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CartaEnMano(c: c, taller: taller, inclinacion: inclinacion).frame(maxWidth: .infinity)
                Text(c.en).font(Letra.cursiva(25)).frame(maxWidth: .infinity)
                if !c.formas.isEmpty {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                        ForEach(c.formas, id: \.self) { f in
                            Button { taller.di(f.replacingOccurrences(of: "…", with: "")) } label: {
                                Text(f).font(Letra.texto(19)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 42).padding(.horizontal, 6)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(pigmento: "blanco").opacity(0.07)))
                            }.buttonStyle(Pulsada())
                        }
                    }
                }
                if let x = c.sabor.contexto { Text(x).font(Letra.texto(18)).lineSpacing(4).opacity(0.9) }
                if let cs = taller.estadisticas().porLema[c.lema] {
                    VStack(alignment: .leading, spacing: 4) {
                        if cs.posesion.total > 0 {
                            let worn = cs.posesion.gastadas > 0 ? " · \(cs.posesion.gastadas) worn (\(cs.posesion.usosMax)/\(Ejemplar.paraRestaurar) casts)" : ""
                            Text("In your collection: ×\(cs.posesion.total)\(worn)").foregroundStyle(Color(pigmento: "amarillo"))
                        } else {
                            Text("Not yet in your collection — draft to collect it").opacity(0.65)
                        }
                        if cs.gp > 0 || cs.vistas > 0 {
                            let partes = [
                                cs.gihWR.map { "GIH \(EstadisticasView.pct($0)) (\(cs.gih))" },
                                cs.alsa.map { "ALSA \(EstadisticasView.dec($0))" },
                                cs.ata.map { "ATA \(EstadisticasView.dec($0))" },
                                cs.gp > 0 ? "GP \(cs.gp)" : nil,
                            ].compactMap { $0 }
                            Text("Your record: " + partes.joined(separator: " · "))
                        }
                        if cs.jugada {
                            let etapa: String = switch cs.progresoMemoria {
                            case 0: "Stage 1 (listen/read)"
                            case 1: "Stage 2 (word)"
                            case 2: c.tieneForma ? "Stage 3 (grammar)" : "Stage 2 passed (invariant)"
                            default: "Stage 3 passed"
                            }
                            Text("Spanish recall: \(etapa)" + (cs.recuerda.map { " · \(EstadisticasView.pct($0))" } ?? ""))
                        }
                    }.font(Letra.texto(14.5)).opacity(0.88)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.rango > 50000 ? "Not among the 50,000 most common words in Spanish" : "Word no. \(c.rango.formatted()) in Spanish by frequency")
                    if let m = taller.medidas[c.lema] { Text("Drawing it changes your chance of winning by \(m >= 0 ? "+" : "−")\(String(format: "%.1f", abs(m))) points, over thousands of simulated matches") }
                }.font(Letra.texto(14)).opacity(0.6)
            }
            .foregroundStyle(Color(pigmento: "blanco")).padding(.horizontal, 22).padding(.top, 6).padding(.bottom, 26)
        }.scrollIndicators(.hidden)
    }
}

/// The card, leaning as the phone does, or under the finger that holds it.
struct CartaEnMano: View {
    let c: Carta, taller: Taller, inclinacion: Inclinacion?
    @State private var dedo: CGSize?
    @State private var saluda = false
    private let escala: CGFloat = 0.97

    var body: some View {
        // The phone's own lean is felt more gently than a finger's.
        let lean = inclinacion?.i ?? .zero, i = dedo ?? CGSize(width: lean.width * 0.65, height: lean.height * 0.65)
        CartaView(c, taller.pintura(c, grande: true), inclina: i, interactiva: true, agitada: saluda || dedo != nil || hypot(lean.width, lean.height) > 0.4)
            .scaleEffect(escala).frame(width: Marco.ancho * escala, height: Marco.alto * escala)
            .rotation3DEffect(.degrees(i.width * 11), axis: (0, 1, 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-i.height * 11), axis: (1, 0, 0), perspective: 0.5)
            .shadow(color: .black.opacity(0.55), radius: dedo == nil ? 10 : 18, x: -i.width * 14, y: 7 - i.height * 10)
            .scaleEffect(dedo == nil ? 1 : 1.03)
            .task(id: inclinacion == nil) { if inclinacion != nil { saluda = true; try? await Task.sleep(for: .seconds(c.saludo)); saluda = false } }
            .gesture(Sostiene { p in
                if let p { withAnimation(.interactiveSpring(duration: 0.18)) { dedo = CGSize(width: p.x * 2 - 1, height: p.y * 2 - 1) } } else { withAnimation(.spring(duration: 0.6, bounce: 0.35)) { dedo = nil } }
            })
    }
}

/// A finger that rests on the card for a moment and then moves it about. Until then the touch belongs to the scrolling.
/// Reports where the finger is, from 0 to 1 across the card, and `nil` when it lifts.
private struct Sostiene: UIGestureRecognizerRepresentable {
    let mueve: (CGPoint?) -> Void
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let g = UILongPressGestureRecognizer(); g.minimumPressDuration = 0.18; return g
    }
    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) {
        guard g.state == .began || g.state == .changed else { return mueve(nil) }
        let p = context.converter.localLocation
        mueve(CGPoint(x: min(1, max(0, p.x / Marco.ancho)), y: min(1, max(0, p.y / Marco.alto))))
    }
}

/// How far the phone has just turned, as a lean from −1 to 1 each way. It settles back to flat by itself, so any way of holding the phone is the resting one.
@MainActor @Observable final class Inclinacion {
    private(set) var i = CGSize.zero
    @ObservationIgnored private let sensor = CMMotionManager()

    func empieza() {
        guard sensor.isDeviceMotionAvailable else { return }
        sensor.deviceMotionUpdateInterval = 1 / 60
        sensor.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let r = m?.rotationRate else { return }
            MainActor.assumeIsolated { self?.gira(r.x, r.y) }
        }
    }
    func para() { sensor.stopDeviceMotionUpdates(); i = .zero }

    /// Turning rates in radians per second, sixty times a second. A third of a radian is a full lean, and half of a lean is gone after a second.
    private func gira(_ x: Double, _ y: Double) {
        func f(_ v: CGFloat, _ r: Double) -> CGFloat { max(-1, min(1, v * 0.9885 + r / 60 * 3)) }
        let n = CGSize(width: f(i.width, y), height: f(i.height, x))
        if abs(n.width - i.width) + abs(n.height - i.height) > 0.0008 { i = n }
    }
}
#endif
