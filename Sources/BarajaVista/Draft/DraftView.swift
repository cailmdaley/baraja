import Baraja
import SwiftUI

/// A draft: packs, multi-modal recall checks, and the deck they become.
public struct DraftView: View {
    let abre: () -> Sala, sal: () -> Void
    /// Made once, when the draft comes on screen.
    @State private var s: Sala?

    public init(_ taller: Taller, sal: @escaping () -> Void) { self.init(abre: { Sala(taller) }, sal: sal) }
    init(abre: @escaping () -> Sala, sal: @escaping () -> Void) { self.abre = abre; self.sal = sal }
    public var body: some View { if let s { MesaDraftView(taller: s.taller, s: s, sal: sal) } else { Marco.mesa.ignoresSafeArea().onAppear { s = abre() } } }
}

private struct MesaDraftView: View {
    let taller: Taller, s: Sala, sal: () -> Void
    @State private var e: Encuentro?
    @State private var tomadas = false
    @State private var arrastre: CGFloat = 0
    @AppStorage("glosa") private var glosa = true

    var body: some View {
        if let e { PartidaView(taller, encuentro: e) { s.relee(); withAnimation { self.e = nil } } } else {
            let soltando = min(1, max(0, arrastre / 240))
            GeometryReader { g in
                let k = max(0.8, min(1.5, min(g.size.width / 393, g.size.height / 720)))
                VStack(spacing: 0) {
                    barra(k)
                    if s.carta == nil { LeccionView(guia: taller.guia, leccion: taller.guia.toca(s), k: k) }
                    if s.fase == .mazo { MazoView(s: s, k: k, glosa: glosa) { n in let x = Encuentro(taller, draft: s.d, nivel: n); withAnimation { e = x } } } else { SobreView(s: s, k: k, glosa: glosa); pie(k) }
                }
                .blur(radius: s.carta == nil ? 0 : 10 * (1 - soltando * 0.7)).allowsHitTesting(s.carta == nil)
                .overlay { if s.carta != nil { Color(red: 0.05, green: 0.04, blue: 0.035).opacity(0.9 * (1 - soltando * 0.55)).ignoresSafeArea().onTapGesture { if s.fase == .mira { withAnimation(.snappy) { s.vuelve() } } } } }
            }
            .ignoresSafeArea(.keyboard)
            .overlay {
                if let c = s.carta {
                    AbiertaView(s: s, c: c, glosa: glosa, arrastre: $arrastre).id("\(c.lema)\(s.d.tomas.count)")
                        .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: arrastre > 0 ? .move(edge: .bottom).combined(with: .opacity) : .scale(scale: 0.92).combined(with: .opacity)))
                }
            }
            .onChange(of: s.carta?.lema) { _, nueva in if nueva != nil { arrastre = 0 } }
            .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa.ignoresSafeArea()).environment(\.colorScheme, .dark)
            .sheet(isPresented: $tomadas) { TomadasView(s: s) }
        }
    }

    private func barra(_ k: CGFloat) -> some View {
        HStack(spacing: 10 * k) {
            Button(action: sal) { Image(systemName: "chevron.left").font(.system(size: 16 * k, weight: .bold)).frame(width: 44 * k, height: 40 * k) }.buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Las cartas")
            Spacer(minLength: 0)
            if s.fase == .mazo { Rotulo(es: "Tu mazo", en: "Your deck", glosa: glosa, letra: 22 * k) } else {
                Rotulo(es: "Sobre \(min(3, s.d.ronda + 1)) · Carta \(s.d.vez)", en: "Pack \(min(3, s.d.ronda + 1)) of 3, pick \(s.d.vez) of \(Draft.porSobre)", glosa: glosa, letra: 22 * k)
            }
            Spacer(minLength: 0)
            Button { taller.sonido.toggle() } label: { Image(systemName: taller.sonido ? "speaker.wave.2.fill" : "speaker.slash.fill").font(.system(size: 15 * k, weight: .bold)).frame(width: 44 * k, height: 40 * k) }
                .buttonStyle(Tablilla(color: taller.sonido ? "azul" : "piedra")).accessibilityLabel("Sonido")
        }.padding(.horizontal, 12 * k).padding(.vertical, 6 * k)
        #if os(macOS)
        .padding(.top, 24)
        #endif
    }
    /// What has been taken, by color.
    private func pie(_ k: CGFloat) -> some View {
        Button { tomadas = true } label: {
            HStack(spacing: 11 * k) {
                ForEach(s.cuenta, id: \.mana) { x in
                    HStack(spacing: 4 * k) { if let m = x.mana { SimboloView(m, 23 * k) } else { MarcaView(.cosas, 23 * k) }; Text("\(x.n)").font(Letra.titulo(18 * k)).contentTransition(.numericText()) }.opacity(x.n == 0 ? 0.4 : 1)
                }
            }.frame(maxWidth: .infinity).frame(height: 48 * k)
        }.buttonStyle(.plain).disabled(s.d.tomas.isEmpty).accessibilityLabel("Tus cartas")
    }
}

/// The pack on the table. Words played in a previous match show plaster according to their recall stage.
private struct SobreView: View {
    let s: Sala, k: CGFloat, glosa: Bool
    var body: some View {
        VStack(spacing: 4 * k) {
            Rotulo(es: s.d.tomas.isEmpty ? "Toca una carta" : "Elige una carta", en: guia, glosa: glosa, letra: 16 * k).padding(.horizontal, 14)
            GeometryReader { g in
                let n = s.d.sobre.count, c = columnas(n, g.size), f = (n + c - 1) / c
                let w = lado(c, n, g.size)
                VStack(spacing: 8) {
                    ForEach(0..<f, id: \.self) { y in
                        HStack(spacing: 8) {
                            ForEach(s.d.sobre[y * c..<min(n, (y + 1) * c)], id: \.self) { l in
                                Button { withAnimation(.spring(duration: 0.3, bounce: 0.15)) { s.abre(l) } } label: {
                                    Tarjeta(c: s.carta(l), taller: s.taller, ancho: w, etapa: s.etapa(l), sonido: s.taller.sonido, nueva: s.nueva(l))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.id("\(s.d.ronda)-\(s.d.vez)").transition(.asymmetric(insertion: .move(edge: s.d.ronda % 2 == 0 ? .trailing : .leading), removal: .move(edge: s.d.ronda % 2 == 0 ? .leading : .trailing)).combined(with: .opacity))
        }
    }
    /// As many columns as make the cards largest.
    private func columnas(_ n: Int, _ t: CGSize) -> Int {
        (1...7).max { a, b in lado(a, n, t) < lado(b, n, t) }!
    }
    private func lado(_ c: Int, _ n: Int, _ t: CGSize) -> CGFloat { min(230, (t.width - 12) / CGFloat(c) - 14, ((t.height - 4) / CGFloat((n + c - 1) / c) - 14) / Tarjeta.alto) }
    private var guia: String {
        if s.d.tomas.isEmpty, s.taller.memoria.jugadas.isEmpty { return "Tap any card freely to read it. Words get tested only after you’ve played them in a match." }
        return s.d.sobre.contains(where: s.toca) ? "Plastered cards are words you’ve played: recognize, name, or inflect one to take it fresh." : "You keep one, and pass the rest on."
    }
}

/// A small card: picture, cost, name. Plaster reflects its current recall stage.
struct Tarjeta: View {
    let c: Carta, taller: Taller, ancho: CGFloat
    var etapa: Etapa? = nil, sonido = true, nueva = false
    static let alto: CGFloat = 0.95
    var body: some View {
        let tinta = Color(pigmento: "tinta")
        let ocultaCuadro = etapa == .reconoce
        let ocultaTitulo = etapa == .palabra || (etapa == .reconoce && sonido)
        VStack(spacing: 0) {
            ZStack {
                if ocultaCuadro {
                    Color(pigmento: "yeso")
                    Image(decorative: Pared.hueco("pardo", ancho * 0.84, ancho * 0.54, c.numero), scale: 2).resizable().frame(width: ancho * 0.84, height: ancho * 0.54).opacity(0.85)
                    if sonido {
                        Image(systemName: "speaker.wave.2.fill").font(.system(size: ancho * 0.19, weight: .bold))
                            .foregroundStyle(Color(pigmento: "blanco"))
                            .frame(width: ancho * 0.36, height: ancho * 0.36)
                            .background(Circle().fill(Color(pigmento: "rojo")).overlay(Circle().strokeBorder(tinta, lineWidth: 1.8)))
                    }
                } else {
                    Cuadro(c: c, taller: taller)
                }
            }
            .frame(width: ancho, height: ancho * (Self.alto - 0.2))
            .overlay(alignment: .topTrailing) {
                VStack(alignment: .trailing, spacing: 2) {
                    CosteView(c.coste, ancho * 0.15)
                    if c.rapida == true {
                        Image(systemName: "sparkle").font(.system(size: ancho * 0.085, weight: .bold)).foregroundStyle(Color(pigmento: "amarillo"))
                            .frame(width: ancho * 0.145, height: ancho * 0.145).background(Circle().fill(tinta.opacity(0.9)))
                            .overlay(Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: 1.1))
                    }
                }.padding(3)
            }
            .overlay(alignment: .topLeading) {
                if nueva {
                    Text("nueva").font(Letra.titulo(ancho * 0.1)).foregroundStyle(tinta).padding(.horizontal, 5).background(Color(pigmento: "amarillo")).overlay { Rectangle().strokeBorder(tinta, lineWidth: 1.2) }.padding(4)
                } else if etapa == .forma {
                    Text("forma").font(Letra.titulo(ancho * 0.095)).foregroundStyle(Color(pigmento: "blanco")).padding(.horizontal, 5).background(Color(pigmento: "rojo")).overlay { Rectangle().strokeBorder(tinta, lineWidth: 1.2) }.padding(4)
                }
            }
            .overlay(alignment: .bottomTrailing) { if let p = c.fuerza, let t = c.resistencia { Text("\(p)/\(t)").font(Letra.titulo(ancho * 0.13)).foregroundStyle(tinta).padding(.horizontal, 4).background(Color(pigmento: "amarillo")).overlay { Rectangle().strokeBorder(tinta, lineWidth: 1.4) } } }
            ZStack {
                Color(pigmento: "yeso")
                if ocultaTitulo { Image(decorative: Pared.hueco("pardo", ancho * 0.62, ancho * 0.13, c.numero), scale: 2).resizable().frame(width: ancho * 0.62, height: ancho * 0.13) }
                else { Text(c.titulo).font(Letra.titulo(ancho * 0.135)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(tinta).padding(.leading, 3).padding(.trailing, ancho * 0.13) }
            }.frame(width: ancho, height: ancho * 0.2).overlay(alignment: .top) { Rectangle().fill(tinta).frame(height: 1.6) }
                .overlay(alignment: .trailing) { Rectangle().fill(Marco.rareza(c.rareza)).overlay(Rectangle().stroke(tinta, lineWidth: 1.2)).frame(width: ancho * 0.068, height: ancho * 0.068).rotationEffect(.degrees(45)).padding(.trailing, 5) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(tinta, lineWidth: 2.2) }
        .padding(3).background { RoundedRectangle(cornerRadius: 10).fill(Color(pigmento: Marco.color(c))) }
        .contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel(ocultaTitulo ? "una palabra conocida" : c.titulo)
    }
}

/// One card, open: to read, to recognize, to remember, to inflect, to take.
private struct AbiertaView: View {
    let s: Sala, c: Carta, glosa: Bool
    @Binding var arrastre: CGFloat
    @State private var en = false
    @State private var escrito = ""
    @State private var agitada = true
    @State private var arrastrando = false
    @State private var dictador = Dictador()
    @FocusState private var foco: Bool

    private var oculta: Bool {
        switch s.fase {
        case .mira: s.etapaActual == .palabra || (s.etapaActual == .reconoce && s.taller.sonido)
        case .escribe(_, let forma): forma == nil
        case .repaso(let v, let m): !v && (m == .imagen || m == .audio)
        default: false
        }
    }
    private var sinCuadro: Bool {
        switch s.fase {
        case .mira: s.etapaActual == .reconoce
        case .repaso(let v, let m): !v && (m == .audio || m == .espanol)
        default: false
        }
    }
    private var escuchaEnCarta: (() -> Void)? {
        switch s.fase {
        case .mira where s.etapaActual == .reconoce && s.taller.sonido: return { s.taller.di(c.palabra) }
        case .repaso(false, .audio): return { s.taller.di(c.palabra) }
        default: return nil
        }
    }

    var body: some View {
        GeometryReader { g in
            let k = max(0.8, min(1.4, min(g.size.width / 393, g.size.height / 720)))
            ZStack {
                Color.clear.contentShape(Rectangle()).onTapGesture { if s.fase == .mira { withAnimation(.snappy) { s.vuelve() } } }
                VStack(spacing: 10 * k) {
                    let l = s.taller.guia.toca(s)
                    if case .reconoce(_, let escuchar) = s.fase {
                        reconoce(g.size, k, escuchar: escuchar)
                    } else if case .escribe(_, let forma) = s.fase {
                        escribe(g.size, k, forma: forma)
                    } else {
                        let z = min(1.25, (g.size.width - 30) / Marco.ancho, (g.size.height - (l == nil ? 205 : 235) * k) / Marco.alto)
                        CartaView(c, s.taller.pintura(c, grande: true), interactiva: true, agitada: agitada, oculta: oculta, sinCuadro: sinCuadro, sonido: escuchaEnCarta)
                            .scaleEffect(z).frame(width: Marco.ancho * z, height: Marco.alto * z)
                        leyenda(k, breve: l != nil)
                        LeccionView(guia: s.taller.guia, leccion: l, k: k)
                        Spacer(minLength: 0); botones(k)
                    }
                }
                .padding(.vertical, 10 * k).frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(1 - min(0.1, arrastre / 1500))
                .offset(y: arrastre)
            }
            .simultaneousGesture(DragGesture(minimumDistance: 14)
                .onChanged { v in
                    guard s.fase == .mira else { return }
                    if !arrastrando {
                        guard v.translation.height > 0, v.translation.height > abs(v.translation.width) else { return }
                        arrastrando = true
                    }
                    arrastre = max(0, v.translation.height)
                }
                .onEnded { v in
                    guard arrastrando else { return }
                    arrastrando = false
                    if v.translation.height > 85 || v.predictedEndTranslation.height > 170 {
                        withAnimation(.spring(duration: 0.28, bounce: 0.1)) { s.vuelve() }
                    } else {
                        withAnimation(.spring(duration: 0.3, bounce: 0.2)) { arrastre = 0 }
                    }
                }
            )
        }
        #if os(macOS)
        .padding(.top, 24)
        #endif
        .foregroundStyle(Color(pigmento: "blanco"))
        .task { try? await Task.sleep(for: .seconds(c.saludo)); agitada = false }
        .onDisappear { dictador.para() }
    }

    /// The card's word and rule in English. Hidden cards keep their meaning until answered or asked for.
    @ViewBuilder private func leyenda(_ k: CGFloat, breve: Bool) -> some View {
        VStack(spacing: 3 * k) {
            if case .llega(let g) = s.fase {
                Rotulo(es: g ? "Llega gastada" : "¡Es tuya!", en: g ? "It arrives worn, and costs one more until you’ve said it \(Ejemplar.paraRestaurar) times without a mistake." : "It’s yours, good as new.", glosa: true, letra: 21 * k)
                let resp = s.ultimaRespuesta ?? c.palabra
                Text(resp).font(Letra.titulo(27 * k)).foregroundStyle(Color(pigmento: "amarillo"))
                Text(resp == c.palabra ? c.en : "\(c.palabra) · \(c.en)").font(Letra.cursiva(17 * k)).opacity(0.85)
            } else if case .repaso(false, let modo) = s.fase {
                switch modo {
                case .audio: Text("Listen — what does it mean?").font(Letra.cursiva(18 * k)).opacity(0.85)
                case .espanol: Text("What does this word mean?").font(Letra.cursiva(18 * k)).opacity(0.85)
                case .imagen: Text("What is this word in Spanish?").font(Letra.cursiva(18 * k)).opacity(0.85)
                }
            } else if sinCuadro {
                Text(s.taller.sonido ? "Listen — tap the card’s text for English rules." : "Read the Spanish word — tap the rules for English.")
                    .font(Letra.cursiva(16 * k)).opacity(0.8)
            } else if oculta, !en {
                Button { withAnimation(.snappy) { en = true } } label: { Text("What does it mean?").font(Letra.cursiva(18 * k)).underline().frame(minHeight: 36 * k) }.buttonStyle(.plain).opacity(0.8)
            } else {
                HStack(spacing: 8 * k) {
                    if !oculta { Button { s.taller.di(c.palabra) } label: { HStack(spacing: 6) { Text(c.palabra).font(Letra.titulo(22 * k)); Image(systemName: "speaker.wave.2.fill").font(.system(size: 13 * k)).opacity(0.7) } }.buttonStyle(.plain).foregroundStyle(Color(pigmento: "amarillo")) }
                    Text(c.en).font(Letra.cursiva(20 * k))
                }
                if glosa, !breve { Text(c.regla.en.replacingOccurrences(of: "\n", with: " ")).font(Letra.texto(14.5 * k)).opacity(0.85).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.8) }
            }
        }.padding(.horizontal, 20).multilineTextAlignment(.center)
    }

    @ViewBuilder private func botones(_ k: CGFloat) -> some View {
        HStack(spacing: 10 * k) {
            switch s.fase {
            case .mira:
                let sub: String = switch s.etapaActual {
                case nil: "I’ll take it"
                case .reconoce: s.taller.sonido ? "I want it: listen & pick" : "I want it: match the word"
                case .palabra: "I want it: write its word"
                case .forma: "I want it: write a form"
                }
                boton("Vuelve", "Back", "piedra", k, 120) { s.vuelve() }.keyboardShortcut(.cancelAction)
                boton("La quiero", sub, "rojo", k, 210) { s.quiero() }.keyboardShortcut(.defaultAction)
            case .llega: boton("Sigue", "Go on", "rojo", k, 210) { s.sigue() }.keyboardShortcut(.defaultAction)
            case .repaso(let vuelta, _):
                if vuelta {
                    boton("No la sabía", "I didn’t know it", "piedra", k, 165) { s.sabia(false) }
                    boton("La sabía", "I knew it", "verde", k, 165) { s.sabia(true) }.keyboardShortcut(.defaultAction)
                } else {
                    boton("Salta", "Skip", "piedra", k, 110) { s.salta() }
                    boton("¿Qué es?", "Think, then turn it over", "azul", k, 230) { s.voltea() }.keyboardShortcut(.defaultAction)
                }
            default: EmptyView()
            }
        }
    }
    private func boton(_ es: String, _ ing: String, _ color: String, _ k: CGFloat, _ w: CGFloat, _ f: @escaping () -> Void) -> some View {
        Button { withAnimation(.spring(duration: 0.3, bounce: 0.15)) { f() } } label: { Rotulo(es: es, en: ing, glosa: glosa, letra: 20 * k).padding(.horizontal, 6).frame(width: w * k, height: 56 * k) }.buttonStyle(Tablilla(color: color))
    }

    /// Stage 1: recognize a played word by ear (when sound is on) or by reading its Spanish name.
    @ViewBuilder private func reconoce(_ t: CGSize, _ k: CGFloat, escuchar: Bool) -> some View {
        Spacer(minLength: 4 * k)
        if escuchar {
            Button { s.taller.di(c.palabra) } label: {
                HStack(spacing: 12 * k) {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 24 * k, weight: .bold))
                    Rotulo(es: "Escuchar", en: "Listen and pick the card", glosa: true, letra: 22 * k)
                }.padding(.horizontal, 22 * k).frame(height: 62 * k)
            }.buttonStyle(Tablilla(color: "rojo"))
            Button { withAnimation(.snappy) { s.muestraPalabraEnReconoce() } } label: {
                Text("Can’t hear? Show the Spanish word").font(Letra.cursiva(15 * k)).underline().padding(.vertical, 4)
            }.buttonStyle(.plain).opacity(0.75)
        } else {
            VStack(spacing: 4 * k) {
                Button { s.taller.di(c.palabra) } label: {
                    HStack(spacing: 8 * k) {
                        Text(c.palabra).font(Letra.titulo(34 * k)).foregroundStyle(Color(pigmento: "amarillo"))
                        if s.taller.sonido { Image(systemName: "speaker.wave.2.fill").font(.system(size: 16 * k)).opacity(0.75) }
                    }
                }.buttonStyle(.plain)
                Text("Pick the matching card").font(Letra.cursiva(16 * k)).opacity(0.8)
            }
        }
        if let a = s.aviso { AvisoView(a: a, k: k).padding(.horizontal, 16) }
        else if let l = s.taller.guia.toca(s) { LeccionView(guia: s.taller.guia, leccion: l, k: k) }

        let ancho = min(195 * k, (t.width - 42) / 2)
        let altoArte = min(ancho * 0.72, max(76, (t.height - 295 * k) / 2 - 42 * k))
        let tinta = Color(pigmento: "tinta")
        VStack(spacing: 12 * k) {
            ForEach(0..<2, id: \.self) { fila in
                HStack(spacing: 12 * k) {
                    ForEach(0..<2, id: \.self) { col in
                        let idx = fila * 2 + col
                        if idx < s.opcionesReconoce.count {
                            let opt = s.opcionesReconoce[idx]
                            let fuera = s.descartadas.contains(opt.lema)
                            Button { withAnimation(.spring(duration: 0.25, bounce: 0.12)) { s.eligeReconoce(opt) } } label: {
                                VStack(spacing: 0) {
                                    Cuadro(c: opt, taller: s.taller).frame(width: ancho - 6, height: altoArte)
                                    Text(opt.en).font(Letra.titulo(15.5 * k)).foregroundStyle(tinta)
                                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
                                        .padding(.horizontal, 6).frame(width: ancho - 6, height: 40 * k)
                                        .background(Color(pigmento: "yeso"))
                                        .overlay(alignment: .top) { Rectangle().fill(tinta).frame(height: 1.8) }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(tinta, lineWidth: 2.4) }
                                .padding(3).background { RoundedRectangle(cornerRadius: 11).fill(Color(pigmento: Marco.color(opt))) }
                                .opacity(fuera ? 0.26 : 1)
                                .overlay { if fuera { Image(systemName: "xmark").font(.system(size: 32 * k, weight: .bold)).foregroundStyle(Color(pigmento: "rojo")) } }
                            }.buttonStyle(.plain).disabled(fuera)
                        }
                    }
                }
            }
        }.padding(.horizontal, 14)
        Spacer(minLength: 4 * k)
    }

    /// Stage 2 (word production) or Stage 3 (living grammar in context): everything stands above the keyboard.
    @ViewBuilder private func escribe(_ t: CGSize, _ k: CGFloat, forma: EjercicioForma?) -> some View {
        let h = min((forma == nil ? 250 : 175) * k, max(82, t.height - (forma == nil ? 240 : 300) * k))
        Cuadro(c: c, taller: s.taller).frame(width: h * 4 / 3, height: h).clipShape(RoundedRectangle(cornerRadius: 8)).overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 3) }
        if let forma {
            VStack(spacing: 3 * k) {
                Text(forma.es).font(Letra.titulo(27 * k)).foregroundStyle(Color(pigmento: "amarillo"))
                Text(forma.en).font(Letra.cursiva(17 * k)).opacity(0.85)
            }.padding(.horizontal, 16).multilineTextAlignment(.center)
        } else {
            if en { Text(c.en).font(Letra.cursiva(20 * k)).frame(height: 28 * k) } else { Button { en = true } label: { Text("What does it mean?").font(Letra.cursiva(17 * k)).underline().frame(height: 28 * k) }.buttonStyle(.plain).opacity(0.8) }
        }
        if let a = s.aviso { AvisoView(a: a, k: k).padding(.horizontal, 16) }
        else if let l = s.taller.guia.toca(s) { LeccionView(guia: s.taller.guia, leccion: l, k: k) }
        else if forma == nil { Rotulo(es: "¿Cómo se dice?", en: c.clase == "nombre" ? "Write the word with its article, accents and all" : "Write the word, accents and all", glosa: glosa, letra: 20 * k) }
        HStack(spacing: 8 * k) {
            TextField("", text: $escrito).textFieldStyle(.plain).font(Letra.titulo(23 * k)).foregroundStyle(Color(pigmento: "tinta")).autocorrectionDisabled().focused($foco).onSubmit(manda)
                .background(alignment: .leading) { if escrito.isEmpty { Text(forma?.pistaCampo ?? (c.clase == "nombre" ? "el… / la…" : "…")).font(Letra.cursiva(20 * k)).foregroundStyle(Color(pigmento: "tinta").opacity(0.45)) } }
                .padding(.horizontal, 12 * k).frame(height: 52 * k).background { Muralla(color: "blanco").clipShape(RoundedRectangle(cornerRadius: 8)) }.overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.4) }
            #if os(iOS)
                .textInputAutocapitalization(.never)
            #endif
            if dictador.disponible {
                Button {
                    s.taller.calla()
                    dictador.alterna(contexto: s.d.vocabulario.map { s.carta($0).palabra }) { escrito = $0 }
                } label: {
                    Image(systemName: dictador.escuchando ? "stop.fill" : "mic.fill")
                        .font(.system(size: 18 * k, weight: .bold))
                        .frame(width: 48 * k, height: 52 * k)
                }
                .buttonStyle(Tablilla(color: dictador.escuchando ? "rojo" : "azul"))
                .accessibilityLabel(dictador.escuchando ? "Stop listening" : "Speak in Spanish")
            }
            Button(action: manda) { Text(escrito.isEmpty ? "No sé" : "¡Eso!").font(Letra.titulo(19 * k)).frame(width: 78 * k, height: 52 * k) }.buttonStyle(Tablilla(color: escrito.isEmpty ? "piedra" : "rojo"))
        }.padding(.horizontal, 16).frame(maxWidth: 560).onAppear { foco = true }
        if let m = dictador.aviso {
            Text(m).font(Letra.cursiva(13.5 * k)).opacity(0.8).padding(.horizontal, 16).multilineTextAlignment(.center)
        }
        Spacer(minLength: 0)
    }
    private func manda() { dictador.para(); withAnimation(.snappy) { s.responde(escrito) }; foco = true }
}

/// The cards taken so far, stacked by duplicate in mana-cost columns. Tap any stack to read it.
private struct TomadasView: View {
    let s: Sala
    @State private var lee: Carta?
    @Environment(\.dismiss) private var cierra
    var body: some View {
        let cs = s.d.tomas.map { s.carta($0.lema) }, criaturas = cs.filter { $0.tipo == "Criatura" }.count
        let pilas = Sala.pilas(indices: Array(s.d.tomas.indices), en: s)
        GeometryReader { g in
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Tus cartas · \(cs.count)").font(Letra.titulo(24))
                        Text("\(criaturas) creatures · \(cs.count - criaturas) other spells").font(Letra.cursiva(14)).opacity(0.75)
                    }
                    Spacer()
                    Button("Cierra") { cierra() }.font(Letra.titulo(16)).buttonStyle(.plain)
                }.padding(16)
                ScrollView {
                    ColumnasMazo(
                        pilas: pilas,
                        taller: s.taller,
                        anchoDisponible: min(920, g.size.width - 20),
                        alTocar: { pila in withAnimation(.snappy) { lee = pila.carta } },
                        alLeer: { c in withAnimation(.snappy) { lee = c } }
                    )
                    .padding(.horizontal, 10)
                    .padding(.bottom, 24)
                }
            }
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa).frame(minWidth: 360, minHeight: 480)
        .overlay { if let c = lee { LecturaView(c: c, taller: s.taller) { withAnimation(.snappy) { lee = nil } } } }
    }
}

/// A compact mana curve bar chart (1, 2, 3, 4, 5+ mana value).
struct CurvaView: View {
    let cartas: [Carta]
    var body: some View {
        let cubos = (1...5).map { mv in cartas.filter { mv == 5 ? $0.coste.total >= 5 : $0.coste.total == mv }.count }
        let pico = max(1, cubos.max() ?? 1)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(0..<5, id: \.self) { i in
                VStack(spacing: 2) {
                    Text(cubos[i] > 0 ? "\(cubos[i])" : "").font(Letra.titulo(12)).opacity(0.85)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(pigmento: cubos[i] > 0 ? "amarillo" : "piedra").opacity(cubos[i] > 0 ? 0.9 : 0.25))
                        .frame(height: max(3, CGFloat(cubos[i]) / CGFloat(pico) * 34))
                    Text(i == 4 ? "5+" : "\(i + 1)").font(Letra.texto(11)).opacity(0.7)
                }.frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.24)))
    }
}

/// After the last pack: Arena-style mana-cost columns with stacked duplicates, and a match with it.
private struct MazoView: View {
    let s: Sala, k: CGFloat, glosa: Bool, juega: (Rival.Nivel) -> Void
    @State private var nivel = Rival.Nivel.maestro
    @State private var lee: Carta?
    @State private var guardado = false
    var body: some View {
        let dentro = s.d.mazo.sorted(), fuera = s.d.tomas.indices.filter { !s.d.mazo.contains($0) }, rotas = s.d.tomas.filter(\.gastada).count
        let enMazo = dentro.map { s.carta(s.d.tomas[$0].lema) }, criaturas = enMazo.filter { $0.tipo == "Criatura" }.count
        let pilasDentro = Sala.pilas(indices: dentro, en: s)
        let pilasFuera = Sala.pilas(indices: Array(fuera), en: s)
        let tierras = repartoTierras()

        GeometryReader { g in
            let ancho = min(920, g.size.width - 16)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 12 * k) {
                        if s.pedidas > 0 {
                            Text("\(s.sabidas) of \(s.pedidas) words at the first try" + (rotas > 0 ? " · \(rotas) worn" : ""))
                                .font(Letra.cursiva(15.5 * k)).opacity(0.85)
                        }
                        VStack(spacing: 4 * k) {
                            HStack(spacing: 8 * k) {
                                Text("En el mazo · \(dentro.count)").font(Letra.titulo(20 * k))
                                Spacer(minLength: 4)
                                if !tierras.isEmpty {
                                    HStack(spacing: 6 * k) {
                                        ForEach(tierras, id: \.mana) { x in
                                            HStack(spacing: 2.5) { SimboloView(x.mana, 17 * k); Text("\(x.n)").font(Letra.titulo(14 * k)) }
                                        }
                                    }
                                }
                            }
                            Text("\(criaturas) creatures · \(dentro.count - criaturas) spells · \(40 - dentro.count) lands · tap to swap, hold to read")
                                .font(Letra.cursiva(13 * k)).opacity(0.78).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: ancho)

                        ColumnasMazo(
                            pilas: pilasDentro,
                            taller: s.taller,
                            anchoDisponible: ancho,
                            alTocar: { pila in
                                if let i = dentro.last(where: { s.d.tomas[$0].clave == pila.id }) { s.cambia(i) }
                            },
                            alLeer: { c in withAnimation(.snappy) { lee = c } }
                        )

                        VStack(spacing: 4 * k) {
                            HStack {
                                Text("Fuera · \(fuera.count)").font(Letra.titulo(19 * k))
                                Spacer()
                                Text("Sideboard · tap to add").font(Letra.cursiva(13 * k)).opacity(0.72)
                            }
                        }
                        .frame(maxWidth: ancho).padding(.top, 6)

                        ColumnasMazo(
                            pilas: pilasFuera,
                            taller: s.taller,
                            anchoDisponible: ancho,
                            alTocar: { pila in
                                if let i = fuera.first(where: { s.d.tomas[$0].clave == pila.id }) { s.cambia(i) }
                            },
                            alLeer: { c in withAnimation(.snappy) { lee = c } },
                            tenue: true
                        )

                        HStack(spacing: 10 * k) {
                            Button {
                                if s.taller.guardaDraftComoMazo(s.d) != nil { withAnimation(.snappy) { guardado = true } }
                            } label: {
                                Rotulo(es: guardado ? "Guardado" : "Guardar mazo", en: guardado ? "Saved to your decks" : "Keep in your decks", glosa: glosa, letra: 16 * k).padding(.horizontal, 12).frame(height: 50 * k)
                            }.buttonStyle(Tablilla(color: guardado ? "verde" : "piedra")).disabled(guardado || !s.vale)
                            Button { withAnimation { s.otro(); guardado = false } } label: {
                                Rotulo(es: "Otro draft", en: "Draft again. These cards stay yours.", glosa: glosa, letra: 16 * k).padding(.horizontal, 12).frame(height: 50 * k)
                            }.buttonStyle(Tablilla(color: "azul"))
                        }.padding(.top, 8)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 8).frame(maxWidth: .infinity)
                }
                VStack(spacing: 7 * k) {
                    SelectorNivelView(nivel: $nivel, taller: s.taller, glosa: glosa, k: k)
                        .padding(.horizontal, 10 * k)
                    Button { juega(nivel) } label: {
                        Rotulo(es: "¡A jugar!", en: s.vale ? "Against one of the other seven" : "A deck takes 22 to 25 cards", glosa: glosa || !s.vale, letra: 21 * k)
                            .frame(width: 260 * k, height: 54 * k)
                    }.buttonStyle(Tablilla(color: s.vale ? "rojo" : "piedra")).disabled(!s.vale)
                }.padding(.vertical, 8 * k).frame(maxWidth: .infinity).background(Marco.mesa)
            }
        }
        .overlay { if let c = lee { LecturaView(c: c, taller: s.taller) { withAnimation(.snappy) { lee = nil } } } }
        .onAppear { nivel = s.taller.nivelRival }
    }

    /// Automatic land split by mana color for the current drafted deck.
    private func repartoTierras() -> [(mana: Mana, n: Int)] {
        let mio = s.d.mio(s.cat)
        var cuenta = [Int](repeating: 0, count: 5)
        for k in mio.cartas {
            guard let i = s.cat.indice[k], s.cat[i].tipo == .Lugar, let d = s.cat[i].da, d < 5 else { continue }
            cuenta[d] += 1
        }
        return Mana.allCases.compactMap { m in cuenta[m.rawValue] > 0 ? (m, cuenta[m.rawValue]) : nil }
    }
}

private extension Sala {
    /// Groups drafted picks by card key (`lema` vs `lema*`) into stacked piles for Arena-style mana columns.
    static func pilas(indices: [Int], en s: Sala) -> [PilaCarta] {
        var cuenta: [String: (carta: Carta, n: Int, gastada: Bool)] = [:]
        for i in indices {
            let t = s.d.tomas[i], c = s.carta(t.lema)
            let mostrada = t.gastada ? c.desgastada : c
            if var cur = cuenta[t.clave] {
                cur.n += 1; cuenta[t.clave] = cur
            } else {
                cuenta[t.clave] = (mostrada, 1, t.gastada)
            }
        }
        return cuenta.map { clave, v in
            PilaCarta(id: clave, carta: v.carta, cantidad: v.n, gastadas: v.gastada ? v.n : 0)
        }
    }
}
