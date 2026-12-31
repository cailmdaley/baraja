import Baraja
import SwiftUI

/// A match: choosing colors, the table, and how it ended.
public struct PartidaView: View {
    let taller: Taller, sal: (() -> Void)?
    /// It came with its match, so leaving that match leaves this too.
    private let directa: Bool
    @State private var e: Encuentro?
    public init(_ taller: Taller, encuentro: Encuentro? = nil, sal: (() -> Void)? = nil) { self.taller = taller; self.sal = sal; directa = encuentro != nil; _e = State(initialValue: encuentro) }
    private func acaba() { if directa, let sal { sal() } else { withAnimation { e = nil } } }
    /// A match was going on when the app closed.
    static func pendiente(_ t: Taller) -> Bool { t.diario.apunte?.dejada == false }

    public var body: some View {
        ZStack {
            Color(red: 0.105, green: 0.085, blue: 0.075).ignoresSafeArea()
            if let e {
                MesaView(e: e) { e.deja(); acaba() }.id(ObjectIdentifier(e))
                    .overlay { if let r = e.resultado { FinalView(e: e, r: r, otra: acaba).transition(.opacity) } }
            } else { InicioView(taller: taller, sal: sal) { n in withAnimation { e = n }; n.empieza() } }
        }
        .environment(\.colorScheme, .dark)
        .onAppear { if e == nil, Self.pendiente(taller) { e = Encuentro(retoma: taller) }; e?.empieza() }
    }
}

/// The table, from the rival's side down to the player's hand.
struct MesaView: View {
    let e: Encuentro, deja: () -> Void
    @State private var lee: Carta?
    @State private var mira: Habla?
    @State private var cronica = false
    @State private var tumbaDe: Int?

    var body: some View {
        GeometryReader { g in
            let s = g.size, apaisado = s.height < 520 && s.width > s.height, ancho = s.width > 1000
            Group {
                if apaisado { tumbada(s) } else if ancho {
                    HStack(spacing: 0) { mesa(CGSize(width: s.width - 310, height: s.height)); LateralView(e: e, lee: lee).frame(width: 310) }
                } else { mesa(s) }
            }
            .overlay { EfectosView(e: e.efectos) }.coordinateSpace(.named("mesa"))
        }
        // The keyboard covers the table instead of squeezing it; what is being written moves above it.
        .ignoresSafeArea(.keyboard)
        .environment(\.dedo, e.taller.guia.magic == nil ? Dedo() : e.taller.guia.dedo(e.taller.guia.toca(e), e))
        .overlay { if let c = lee { LecturaView(c: c, taller: e.taller) { withAnimation(.snappy) { lee = nil } } } }
        .sheet(isPresented: $cronica) { CronicaView(e: e) }
        .sheet(isPresented: Binding { tumbaDe != nil } set: { if !$0 { tumbaDe = nil } }) {
            TumbaView(e: e, jugador: tumbaDe ?? 0)
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: e.efectos.golpes)
        .onChange(of: e.habla?.id) { mira = nil }
    }

    /// Upright: rival, sentence, player, hand.
    private func mesa(_ s: CGSize) -> some View {
        let k = max(0.8, min(1.7, min(s.width / 393, s.height / 750))), escribe = !e.ocupado && e.ejercicio?.escrito == true
        return VStack(spacing: 0) {
            if escribe, Self.teclado > 0 {
                lado(1, k).frame(height: max(60 * k, s.height - Self.teclado - 290 * k))
                FraseView(e: e, k: k, mira: $mira, lee: $lee).frame(height: 130 * k)
                abajo(k).frame(height: 160 * k).background { oscura }
                lado(0, k).frame(maxHeight: .infinity)
            } else {
            lado(1, k).frame(maxHeight: .infinity)
            LeccionView(guia: e.taller.guia, leccion: e.taller.guia.toca(e), k: k).frame(maxWidth: .infinity).background { Muralla(color: pared(1), semilla: 6).overlay(Color.black.opacity(0.4)) }
            if let q = e.pregunta {
                FraseView(e: e, k: k, mira: $mira, lee: $lee).frame(height: 130 * k)
                VStack(spacing: 0) { AcertijoView(e: e, q: q).frame(maxHeight: 430 * k); Group { if q.elegida != nil { acierto(q, k) } }.frame(height: 78 * k) }
                    .frame(height: min(s.height * 0.58, 500 * k)).background { Muralla(color: "noche").overlay(Color.black.opacity(0.3)).ignoresSafeArea() }
            } else {
                FraseView(e: e, k: k, mira: $mira, lee: $lee).frame(height: (e.p.pila.count > 1 ? 176 : 150) * k).onTapGesture { tocaFrase() }.zIndex(1)
                lado(0, k).frame(maxHeight: .infinity)
                ZStack { abajo(k) }.frame(height: 178 * k).background { oscura }
            }
            }
        }
    }
    /// What a phone's keyboard hides of the table, above the home bar. BARAJA_TECLADO tries it on the Mac.
    #if os(iOS)
    static let teclado: CGFloat = 310
    #else
    static let teclado = CGFloat(ProcessInfo.processInfo.environment["BARAJA_TECLADO"].flatMap(Double.init) ?? 0)
    #endif
    private var oscura: some View { Muralla(color: pared(0), semilla: 7).overlay(Color.black.opacity(0.62)).ignoresSafeArea() }

    /// On its side: the table on the left, the words on the right.
    private func tumbada(_ s: CGSize) -> some View {
        let k = max(0.72, s.height / 430), escribe = !e.ocupado && e.ejercicio?.escrito == true && Self.teclado > 0
        return HStack(spacing: 0) {
            VStack(spacing: 0) { lado(1, k).frame(maxHeight: .infinity); lado(0, k).frame(maxHeight: .infinity) }.frame(width: s.width * 0.5)
            VStack(spacing: 0) {
                if !escribe { LeccionView(guia: e.taller.guia, leccion: e.taller.guia.toca(e), k: k * 0.85) }
                FraseView(e: e, k: k * (escribe ? 0.7 : 0.92), mira: $mira, lee: $lee).frame(maxHeight: escribe ? 74 * k : .infinity).onTapGesture { tocaFrase() }
                if let q = e.pregunta { AcertijoView(e: e, q: q).frame(height: s.height * 0.5); if q.elegida != nil { acierto(q, k * 0.8) } } else { ZStack { abajo(k) }.frame(height: (escribe ? 120 : 176) * k); if escribe { Spacer(minLength: 0) } }
            }.background { oscura }
        }
    }
    private func pared(_ j: Int) -> String {
        guard let primero = (j == 0 ? e.apunte.mios : e.apunte.suyos).first else { return "tierra" }
        return ["ocre", "azul", "noche", "rojo", "verde"][primero.rawValue]
    }

    private func tocaFrase() {
        if mira != nil { withAnimation { mira = nil } }
        else if e.habla?.espera == true || e.habla?.de == 1 || (!e.p.pila.isEmpty && e.borrador == nil && e.ejercicio == nil) { withAnimation(.snappy) { e.glosaDeHabla.toggle() } }
        else { withAnimation(.snappy) { e.glosa.toggle() } }
    }

    /// One player's half: bar, creatures, and the sentences that wait.
    private func lado(_ j: Int, _ k: CGFloat) -> some View {
        let cosas = e.p.mesa.filter { $0.de == j && $0.lleva == nil }.sorted { (e.p.esCriatura($0) ? 0 : 1, $0.id) < (e.p.esCriatura($1) ? 0 : 1, $1.id) }
        let barra = HStack(spacing: 8 * k) {
            JugadorView(e: e, j: j, k: k) { tumbaDe = j }
            // The rival's places fit beside his life; the player's bar has the controls.
            if j == 1 { lugares(1, k).frame(maxWidth: .infinity); menu(k) } else {
                Spacer(minLength: 0)
                if e.controlTotal {
                    Button { withAnimation(.snappy) { e.ponControlTotal(false) } } label: {
                        Text("Control").font(Letra.titulo(12 * k)).padding(.horizontal, 8 * k).frame(height: 30 * k)
                    }.buttonStyle(Tablilla(color: "amarillo", activa: true)).fixedSize()
                }
                dejaPasarBoton(k)
                boton(k)
            }
        }.padding(.horizontal, 12 * k).padding(.vertical, 5 * k)
        return VStack(spacing: 0) {
            #if os(macOS)
            // Room for the window's buttons.
            if j == 1 { barra.padding(.top, 20) }
            #else
            if j == 1 { barra }
            #endif
            if j == 1 { carteles(1, k) }
            GeometryReader { g in
                let l = tamaño(cosas.map { e.p.esCriatura($0) ? 1 : 0.7 }, g.size, 128 * k)
                Renglones(espacio: 7, entre: 9) {
                    ForEach(cosas) { c in
                        CosaView(e: e, c: c, lado: e.p.esCriatura(c) ? l : l * 0.7)
                            .onTapGesture { toca(c) }.accessibilityAction { toca(c) }
                            .onLongPressGesture(minimumDuration: 0.3) { lee = e.carta(c.carta) }
                            .transition(.asymmetric(insertion: .scale(scale: 0.3).combined(with: .opacity).combined(with: .offset(y: j == 0 ? 90 : -90)), removal: .identity))
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.zIndex(2)
            if j == 0 { lugares(0, k); carteles(0, k); barra }
        }
        .background { Muralla(color: pared(j), semilla: j * 4 + 2).overlay(Color.black.opacity(0.4)).ignoresSafeArea() }
        .contentShape(Rectangle()).onTapGesture { if e.habla?.espera == true { e.sigue() } }
        .zIndex(e.efectos.enElAire.contains { id in e.p.indice(id).map { e.p.mesa[$0].de == j } ?? false } ? 3 : 0)
    }
    @ViewBuilder private func lugares(_ j: Int, _ k: CGFloat) -> some View {
        if !e.p.jugadores[j].lugares.isEmpty { LugaresView(e: e, j: j, k: k) { lee = $0 } }
    }
    /// Chooses what can be chosen now; anything else is read.
    private func toca(_ c: Cosa) { if e.habla?.espera == true { e.sigue() } else if !withAnimation(.snappy, { e.toca(c.id) }) { lee = e.carta(c.carta) } }
    /// As large as things of these relative widths can be in the room there is.
    private func tamaño(_ anchos: [CGFloat], _ s: CGSize, _ tope: CGFloat) -> CGFloat {
        let total = anchos.reduce(0, +)
        return anchos.isEmpty ? tope : (1...4).map { f in
            let n = CGFloat((anchos.count + f - 1) / f), fila = f == 1 ? total : max(n, total / CGFloat(f))
            return min((s.width - 12 - n * 13) / fila, (s.height - 8) / CGFloat(f) - 15)
        }.max().map { max(34, min(tope, $0)) }!
    }

    /// Sentences that wait or repeat, on strips of plaster.
    @ViewBuilder private func carteles(_ j: Int, _ k: CGFloat) -> some View {
        let q = e.p.trampas.filter { $0.de == j }.map { ($0, true) } + e.p.repetidas.filter { $0.de == j }.map { ($0, false) }
        if !q.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(q.enumerated()), id: \.offset) { i, x in
                        let (d, espera) = x, tapada = espera && j == 1, ps = Lengua.piezas(d, e.p)
                        CartelView(piezas: ps, tapada: tapada, k: k, semilla: i).onTapGesture {
                            e.glosaDeHabla = false
                            withAnimation(.snappy) { mira = Habla(id: -1 - i, de: j, piezas: ps, es: Lengua.une(ps), en: Lengua.english(d, e.p, tapada: tapada), tapada: tapada) }
                        }
                    }
                }.padding(.horizontal, 12)
            }.frame(height: 26 * k).padding(.vertical, 2)
        }
    }

    private func menu(_ k: CGFloat) -> some View {
        Menu {
            Button("Crónica", systemImage: "text.book.closed") { cronica = true }
            Toggle("English", isOn: Binding { e.glosa } set: { e.glosa = $0 })
            Toggle("De memoria", isOn: Binding { e.deMemoria } set: { e.deMemoria = $0 })
            Toggle("Control total", isOn: Binding { e.controlTotal } set: { e.ponControlTotal($0) })
            Divider()
            Button("Dejar la partida", systemImage: "door.left.hand.open", action: deja)
        } label: { Image(systemName: "ellipsis").font(.system(size: 17 * k, weight: .bold)).foregroundStyle(Color(pigmento: "blanco")).frame(width: 40 * k, height: 40 * k).contentShape(Rectangle()) }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
    /// Arena's "Pass turn" toggle: lets all remaining priority stops pass for this turn.
    @ViewBuilder private func dejaPasarBoton(_ k: CGFloat) -> some View {
        if e.ejercicio == nil, e.borrador == nil, e.p.activo == 1, e.modo == .prioridad || e.dejaPasar {
            Button { withAnimation(.snappy) { if e.dejaPasar { e.dejaPasar = false } else { e.dejaPasarTurno() } } } label: {
                Image(systemName: "forward.end.fill").font(.system(size: 15 * k, weight: .bold)).frame(width: 42 * k, height: 42 * k)
            }
            .buttonStyle(Tablilla(color: e.dejaPasar ? "amarillo" : "piedra", activa: e.dejaPasar))
            .accessibilityLabel("Dejar pasar este turno").fixedSize()
        }
    }
    /// The one button that is always in the same place: what happens if nothing more is said.
    @ViewBuilder private func boton(_ k: CGFloat) -> some View {
        let (es, en, color): (String, String, String) = switch e.modo {
        case .escucha: ("Sigue", "Go on", "rojo")
        case .bloquear: ("No bloqueo", "I don’t block", "piedra")
        case .prioridad:
            if !e.p.pila.isEmpty { ("Vale", "Resolve", "piedra") }
            else {
                switch e.pasoPrioridad {
                case .ataque: ("A bloquear", "To blocks", "piedra")
                case .bloqueo: ("Nada", "To damage", "piedra")
                case .final: e.p.activo == 1 ? ("Mi turno", "My turn", "rojo") : ("Fin", "End turn", "piedra")
                default: ("Vale", "Pass", "piedra")
                }
            }
        case .principal: ("Fin del turno", "End turn", e.jugables.isEmpty && e.puedenAtacar.isEmpty ? "rojo" : "piedra")
        default: ("", "", "")
        }
        if !es.isEmpty, e.ejercicio == nil, e.borrador == nil {
            Button { withAnimation(.snappy) { if e.modo == .escucha { e.sigue() } else { e.pasa() } } } label: { Rotulo(es: es, en: en, glosa: e.glosa, letra: 16 * k).padding(.horizontal, 12 * k).frame(minWidth: 96 * k, minHeight: 42 * k, maxHeight: 42 * k) }
                .buttonStyle(Tablilla(color: color)).keyboardShortcut(.space, modifiers: []).fixedSize().overlay(alignment: .bottomTrailing) { Señal(k: k) { $0.boton } }
        }
    }
    @ViewBuilder private func abajo(_ k: CGFloat) -> some View {
        if !e.ocupado, e.borrador != nil || e.ejercicio != nil || e.recoge != nil { AtrilView(e: e, k: k).transition(.move(edge: .bottom).combined(with: .opacity)) } else {
            ManoView(e: e, lee: $lee).overlay(alignment: .top) { if let a = e.aviso { AvisoView(a: a, k: k).padding(.top, 4).onTapGesture { withAnimation { e.aviso = nil } } } }
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
    private func acierto(_ q: Pregunta, _ k: CGFloat) -> some View {
        let bien = q.bien, (es, en): (String, String) = switch q.que {
        case .dónde: bien ? ("¡Eso es! Es tuya.", "That’s it. It’s yours.") : ("No era esa, pero es tuya.", "Not that one, but you keep it.")
        case .qué: bien ? ("¡Eso es! La descarta.", "That’s it. They discard it.") : ("No era esa. No la descarta.", "Not that one. They keep it.")
        case .quién: bien ? ("¡Eso es! Queda girada.", "That’s it. Tapped and stunned.") : ("No era esa.", "Not that one. Nothing happens.")
        }
        return Button { e.sigue() } label: { Rotulo(es: es, en: en, glosa: e.glosa, letra: 19 * k).padding(.horizontal, 20 * k).frame(height: 54 * k) }
            .buttonStyle(Tablilla(color: bien ? "verde" : "piedra")).padding(10 * k)
    }
}

/// The guide's hand, where it is pointing here.
struct Señal: View {
    var k: CGFloat = 1
    let aqui: (Dedo) -> Bool
    @Environment(\.dedo) private var dedo
    var body: some View { if aqui(dedo) { DedoView(letra: 30 * k).offset(x: 8 * k, y: 14 * k) } }
}

/// A waiting sentence, small. On the rival's, the plaster has taken the names.
struct CartelView: View {
    let piezas: [Pieza], tapada: Bool, k: CGFloat, semilla: Int
    var body: some View {
        HStack(spacing: 4 * k) {
            ForEach(Array(trozos.enumerated()), id: \.offset) { i, t in
                if let t { Text(t).font(Letra.titulo(14 * k)) } else { Image(decorative: Pared.hueco("tierra", 52, 18, i + semilla), scale: 2).resizable().frame(width: 52 * k, height: 18 * k) }
            }
        }
        .foregroundStyle(Color(pigmento: "tinta")).padding(.horizontal, 8 * k).frame(height: 24 * k)
        .background { Muralla(color: "yeso") }.overlay { Rectangle().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.6) }
    }
    private var trozos: [String?] {
        var r: [String?] = []
        for x in piezas {
            if tapada, x.señala { if r.isEmpty || r.last! != nil { r.append(nil) } } else if x.texto == ",", let u = r.last, let t = u { r[r.count - 1] = t + "," } else { r.append(r.isEmpty ? x.texto.prefix(1).uppercased() + x.texto.dropFirst() : x.texto) }
        }
        return r
    }
}

/// A card read at full size. Its texts turn into English when tapped; swipe down or tap outside to close.
struct LecturaView: View {
    let c: Carta, taller: Taller, cierra: () -> Void
    @State private var arrastre: CGFloat = 0
    @State private var arrastrando = false
    var body: some View {
        let soltando = min(1, max(0, arrastre / 240))
        GeometryReader { g in
            let s = min(1.35, (g.size.width - 28) / Marco.ancho, (g.size.height - 90) / Marco.alto)
            ZStack {
                Color.black.opacity(0.66 * (1 - soltando * 0.6)).ignoresSafeArea().onTapGesture(perform: cierra)
                VStack(spacing: 12) {
                    #if os(iOS)
                    CartaEnMano(c: c, taller: taller, inclinacion: nil).scaleEffect(s / 0.97).frame(width: Marco.ancho * s, height: Marco.alto * s)
                    #else
                    CartaInclinada(c: c, taller: taller, escala: s, interactiva: true)
                    #endif
                    Button { taller.di(c.lema) } label: { Label(c.en, systemImage: "speaker.wave.2.fill").font(Letra.cursiva(20)).foregroundStyle(Color(pigmento: "blanco")) }.buttonStyle(.plain)
                }
                .scaleEffect(1 - min(0.1, arrastre / 1500))
                .offset(y: arrastre)
            }
            .frame(width: g.size.width, height: g.size.height)
            .simultaneousGesture(DragGesture(minimumDistance: 14)
                .onChanged { v in
                    if !arrastrando {
                        guard v.translation.height > 0, v.translation.height > abs(v.translation.width) else { return }
                        arrastrando = true
                    }
                    arrastre = max(0, v.translation.height)
                }
                .onEnded { v in
                    guard arrastrando else { return }
                    arrastrando = false
                    if v.translation.height > 85 || v.predictedEndTranslation.height > 170 { cierra() }
                    else { withAnimation(.spring(duration: 0.3, bounce: 0.2)) { arrastre = 0 } }
                }
            )
        }.transition(.opacity)
    }
}

/// Cards in a player's graveyard, newest on top. Tap any card to read it in full.
struct TumbaView: View {
    let e: Encuentro
    @State private var jugador: Int
    @State private var lee: Carta?
    @Environment(\.dismiss) private var cierra
    init(e: Encuentro, jugador: Int) { self.e = e; _jugador = State(initialValue: jugador) }

    var body: some View {
        let mias = Array(e.p.jugadores[0].tumba.reversed())
        let suyas = Array(e.p.jugadores[1].tumba.reversed())
        let lista = jugador == 0 ? mias : suyas
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Cementerio").font(Letra.titulo(24))
                Spacer()
                Button("Cierra") { cierra() }.font(Letra.titulo(16)).buttonStyle(.plain)
            }.padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 8)
            HStack(spacing: 8) {
                ForEach([(0, "Tuyo · \(mias.count)"), (1, "Rival · \(suyas.count)")], id: \.0) { j, titulo in
                    Button { withAnimation(.snappy) { jugador = j } } label: {
                        Text(titulo).font(Letra.titulo(15)).frame(maxWidth: .infinity).padding(.vertical, 7)
                            .foregroundStyle(Color(pigmento: jugador == j ? "tinta" : "blanco"))
                            .background(Capsule().fill(Color(pigmento: jugador == j ? "amarillo" : "piedra").opacity(jugador == j ? 1 : 0.28)))
                    }.buttonStyle(.plain)
                }
            }.padding(.horizontal, 16).padding(.bottom, 12)
            if lista.isEmpty {
                Spacer()
                Text("No cards in this graveyard yet.").font(Letra.cursiva(17)).opacity(0.65)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 102, maximum: 144), spacing: 8)], spacing: 8) {
                        ForEach(Array(lista.enumerated()), id: \.offset) { _, idx in
                            let c = e.carta(idx)
                            GeometryReader { cg in Tarjeta(c: c, taller: e.taller, ancho: cg.size.width - 6) }
                                .aspectRatio(1 / Tarjeta.alto, contentMode: .fit)
                                .contentShape(Rectangle())
                                .onTapGesture { withAnimation(.snappy) { lee = c } }
                        }
                    }.padding(.horizontal, 14).padding(.bottom, 24)
                }
            }
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa).frame(minWidth: 360, minHeight: 460)
        .overlay { if let c = lee { LecturaView(c: c, taller: e.taller) { withAnimation(.snappy) { lee = nil } } } }
    }
}

/// Everything said so far.
struct CronicaView: View {
    let e: Encuentro
    @Environment(\.dismiss) private var cierra
    var body: some View {
        VStack(spacing: 0) {
            HStack { Text("Crónica").font(Letra.titulo(26)); Spacer(); Button("Cierra") { cierra() }.font(Letra.titulo(16)).buttonStyle(.plain) }.padding(18)
            ScrollView { LineasView(e: e, lineas: e.cronica).padding(.horizontal, 18).padding(.bottom, 24) }.defaultScrollAnchor(.bottom)
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Color(red: 0.105, green: 0.085, blue: 0.075)).frame(minWidth: 360, minHeight: 480)
    }
}
struct LineasView: View {
    let e: Encuentro, lineas: [Linea]
    @State private var en: Set<Int> = []
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(lineas) { l in
                VStack(alignment: .leading, spacing: 0) {
                    Text(l.es).font(Letra.titulo(16.5)).foregroundStyle(Color(pigmento: l.de == 1 ? "rosa" : "yeso"))
                    if en.contains(l.id) { Text(l.en).font(Letra.cursiva(14)).opacity(0.75) }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).onTapGesture { withAnimation(.snappy) { if en.remove(l.id) == nil { en.insert(l.id) } } }
            }
        }
    }
}
/// Beside a wide table: the card last spoken of, and what has been said.
struct LateralView: View {
    let e: Encuentro, lee: Carta?
    var body: some View {
        VStack(spacing: 14) {
            if let c = carta { CartaView(c, e.taller.pintura(c), interactiva: true).scaleEffect(0.75).frame(width: Marco.ancho * 0.75, height: Marco.alto * 0.75).id(c.lema) }
            ScrollView { LineasView(e: e, lineas: e.cronica) }.defaultScrollAnchor(.bottom)
        }.padding(20).foregroundStyle(Color(pigmento: "blanco")).background(Color(red: 0.105, green: 0.085, blue: 0.075))
    }
    private var carta: Carta? {
        if let b = e.borrador { return e.carta(b.carta) }
        if let i = e.habla?.señala.compactMap(e.p.indice).first { return e.carta(e.p.mesa[i].carta) }
        return (e.p.mesa.last?.carta).map(e.carta)
    }
}
