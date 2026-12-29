import Baraja
import SwiftUI

/// A draft: packs, words to remember, and the deck they become.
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

/// The pack on the table. A word already met has lost its name.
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
                                Button { withAnimation(.spring(duration: 0.3, bounce: 0.15)) { s.abre(l) } } label: { Tarjeta(c: s.carta(l), taller: s.taller, ancho: w, oculta: s.toca(l), nueva: s.nueva(l)) }.buttonStyle(.plain)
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
        if s.d.tomas.isEmpty, s.taller.memoria.presentadas.count < 3 { return "Tap a card to meet its word. You’ll keep one, and pass the rest on." }
        return s.d.sobre.contains(where: s.toca) ? "Cards without a name: you’ve met them. Write the word to take one." : "You keep one, and pass the rest on."
    }
}

/// A small card: picture, cost, name.
struct Tarjeta: View {
    let c: Carta, taller: Taller, ancho: CGFloat
    var oculta = false, nueva = false
    static let alto: CGFloat = 0.95
    var body: some View {
        let tinta = Color(pigmento: "tinta")
        VStack(spacing: 0) {
            Cuadro(c: c, taller: taller).frame(width: ancho, height: ancho * (Self.alto - 0.2))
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
                .overlay(alignment: .topLeading) { if nueva { Text("nueva").font(Letra.titulo(ancho * 0.1)).foregroundStyle(tinta).padding(.horizontal, 5).background(Color(pigmento: "amarillo")).overlay { Rectangle().strokeBorder(tinta, lineWidth: 1.2) }.padding(4) } }
                .overlay(alignment: .bottomTrailing) { if let p = c.fuerza, let t = c.resistencia { Text("\(p)/\(t)").font(Letra.titulo(ancho * 0.13)).foregroundStyle(tinta).padding(.horizontal, 4).background(Color(pigmento: "amarillo")).overlay { Rectangle().strokeBorder(tinta, lineWidth: 1.4) } } }
            ZStack {
                Color(pigmento: "yeso")
                if oculta { Image(decorative: Pared.hueco("pardo", ancho * 0.62, ancho * 0.13, c.numero), scale: 2).resizable().frame(width: ancho * 0.62, height: ancho * 0.13) }
                else { Text(c.titulo).font(Letra.titulo(ancho * 0.135)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(tinta).padding(.leading, 3).padding(.trailing, ancho * 0.13) }
            }.frame(width: ancho, height: ancho * 0.2).overlay(alignment: .top) { Rectangle().fill(tinta).frame(height: 1.6) }
                .overlay(alignment: .trailing) { Rectangle().fill(Marco.rareza(c.rareza)).overlay(Rectangle().stroke(tinta, lineWidth: 1.2)).frame(width: ancho * 0.068, height: ancho * 0.068).rotationEffect(.degrees(45)).padding(.trailing, 5) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(tinta, lineWidth: 2.2) }
        .padding(3).background { RoundedRectangle(cornerRadius: 10).fill(Color(pigmento: Marco.color(c))) }
        .contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel(oculta ? "una palabra conocida" : c.titulo)
    }
}

/// One card, open: to read, to remember, to take.
private struct AbiertaView: View {
    let s: Sala, c: Carta, glosa: Bool
    @Binding var arrastre: CGFloat
    @State private var en = false
    @State private var escrito = ""
    @State private var agitada = true
    @State private var arrastrando = false
    @FocusState private var foco: Bool

    private var oculta: Bool {
        switch s.fase { case .mira: s.pide; case .escribe: true; case .repaso(let v): !v; default: false }
    }
    var body: some View {
        GeometryReader { g in
            let k = max(0.8, min(1.4, min(g.size.width / 393, g.size.height / 720)))
            ZStack {
                Color.clear.contentShape(Rectangle()).onTapGesture { if s.fase == .mira { withAnimation(.snappy) { s.vuelve() } } }
                VStack(spacing: 10 * k) {
                    let l = s.taller.guia.toca(s)
                    if case .escribe = s.fase { escribe(g.size, k) } else {
                        let z = min(1.25, (g.size.width - 30) / Marco.ancho, (g.size.height - (l == nil ? 205 : 235) * k) / Marco.alto)
                        CartaView(c, s.taller.pintura(c, grande: true), interactiva: true, agitada: agitada, oculta: oculta).scaleEffect(z).frame(width: Marco.ancho * z, height: Marco.alto * z)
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
    }

    /// The card's word and rule in English. A word to remember keeps its meaning until it is asked for.
    @ViewBuilder private func leyenda(_ k: CGFloat, breve: Bool) -> some View {
        VStack(spacing: 3 * k) {
            if case .llega(let g) = s.fase {
                Rotulo(es: g ? "Llega gastada" : "¡Es tuya!", en: g ? "It arrives worn, and costs one more until you’ve said it \(Ejemplar.paraRestaurar) times without a mistake." : "It’s yours, good as new.", glosa: true, letra: 21 * k)
                Text(c.palabra).font(Letra.titulo(27 * k)).foregroundStyle(Color(pigmento: "amarillo"))
            } else if oculta, !en { Button { withAnimation(.snappy) { en = true } } label: { Text("What does it mean?").font(Letra.cursiva(18 * k)).underline().frame(minHeight: 36 * k) }.buttonStyle(.plain).opacity(0.8) }
            else {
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
                boton("Vuelve", "Back", "piedra", k, 120) { s.vuelve() }.keyboardShortcut(.cancelAction)
                boton("La quiero", s.pide ? "I want it: write its word" : "I’ll take it", "rojo", k, 210) { s.quiero() }.keyboardShortcut(.defaultAction)
            case .llega: boton("Sigue", "Go on", "rojo", k, 210) { s.sigue() }.keyboardShortcut(.defaultAction)
            case .repaso(let vuelta):
                if vuelta {
                    boton("No la sabía", "I didn’t know it", "piedra", k, 165) { s.sabia(false) }
                    boton("La sabía", "I knew it", "verde", k, 165) { s.sabia(true) }.keyboardShortcut(.defaultAction)
                } else {
                    boton("Salta", "Skip", "piedra", k, 110) { s.salta() }
                    boton("¿Qué es?", "Think of its word, then turn it over", "azul", k, 230) { s.voltea() }.keyboardShortcut(.defaultAction)
                }
            default: EmptyView()
            }
        }
    }
    private func boton(_ es: String, _ ing: String, _ color: String, _ k: CGFloat, _ w: CGFloat, _ f: @escaping () -> Void) -> some View {
        Button { withAnimation(.spring(duration: 0.3, bounce: 0.15)) { f() } } label: { Rotulo(es: es, en: ing, glosa: glosa, letra: 20 * k).padding(.horizontal, 6).frame(width: w * k, height: 56 * k) }.buttonStyle(Tablilla(color: color))
    }

    /// Its word, typed: everything stands above the keyboard.
    @ViewBuilder private func escribe(_ t: CGSize, _ k: CGFloat) -> some View {
        let h = min(260 * k, max(90, t.height - 235 * k))
        Cuadro(c: c, taller: s.taller).frame(width: h * 4 / 3, height: h).clipShape(RoundedRectangle(cornerRadius: 8)).overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 3) }
        if en { Text(c.en).font(Letra.cursiva(20 * k)).frame(height: 28 * k) } else { Button { en = true } label: { Text("What does it mean?").font(Letra.cursiva(17 * k)).underline().frame(height: 28 * k) }.buttonStyle(.plain).opacity(0.8) }
        if let a = s.aviso { AvisoView(a: a, k: k).padding(.horizontal, 16) } else if let l = s.taller.guia.toca(s) { LeccionView(guia: s.taller.guia, leccion: l, k: k) } else { Rotulo(es: "¿Cómo se dice?", en: c.clase == "nombre" ? "Write the word with its article, accents and all" : "Write the word, accents and all", glosa: glosa, letra: 20 * k) }
        HStack(spacing: 8 * k) {
            TextField("", text: $escrito).textFieldStyle(.plain).font(Letra.titulo(24 * k)).foregroundStyle(Color(pigmento: "tinta")).autocorrectionDisabled().focused($foco).onSubmit(manda)
                .background(alignment: .leading) { if escrito.isEmpty { Text(c.clase == "nombre" ? "el… / la…" : "…").font(Letra.cursiva(22 * k)).foregroundStyle(Color(pigmento: "tinta").opacity(0.45)) } }
                .padding(.horizontal, 12 * k).frame(height: 52 * k).background { Muralla(color: "blanco").clipShape(RoundedRectangle(cornerRadius: 8)) }.overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.4) }
            #if os(iOS)
                .textInputAutocapitalization(.never)
            #endif
            Button(action: manda) { Text(escrito.isEmpty ? "No sé" : "¡Eso!").font(Letra.titulo(19 * k)).frame(width: 78 * k, height: 52 * k) }.buttonStyle(Tablilla(color: escrito.isEmpty ? "piedra" : "rojo"))
        }.padding(.horizontal, 16).frame(maxWidth: 560).onAppear { foco = true }
        Spacer(minLength: 0)
    }
    private func manda() { withAnimation(.snappy) { s.responde(escrito) }; foco = true }
}

/// The cards taken so far. Tap any card to read it.
private struct TomadasView: View {
    let s: Sala
    @State private var lee: Carta?
    @Environment(\.dismiss) private var cierra
    var body: some View {
        let cs = s.d.tomas.map { s.carta($0.lema) }, criaturas = cs.filter { $0.tipo == "Criatura" }.count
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
                CurvaView(cartas: cs).padding(.horizontal, 16).padding(.bottom, 12)
                Parrilla(s: s, orden: Array(s.d.tomas.indices), toca: { i in
                    let t = s.d.tomas[i], c = s.carta(t.lema)
                    withAnimation(.snappy) { lee = t.gastada ? c.desgastada : c }
                }).padding(.horizontal, 14).padding(.bottom, 24)
            }
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa).frame(minWidth: 360, minHeight: 480)
        .overlay { if let c = lee { LecturaView(c: c, taller: s.taller) { withAnimation(.snappy) { lee = nil } } } }
    }
}

/// A compact mana curve bar chart (1, 2, 3, 4, 5+ mana value).
private struct CurvaView: View {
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

/// Cards taken, by color and cost.
private struct Parrilla: View {
    let s: Sala, orden: [Int], toca: (Int) -> Void
    var lee: ((Carta) -> Void)?
    var body: some View {
        let o = orden.sorted { a, b in let x = s.carta(s.d.tomas[a].lema), y = s.carta(s.d.tomas[b].lema); return (x.colores.first?.rawValue ?? 9, x.coste.total, x.lema, a) < (y.colores.first?.rawValue ?? 9, y.coste.total, y.lema, b) }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 150), spacing: 8)], spacing: 8) {
            ForEach(o, id: \.self) { i in
                let t = s.d.tomas[i], c = s.carta(t.lema), mostrada = t.gastada ? c.desgastada : c
                GeometryReader { g in Tarjeta(c: mostrada, taller: s.taller, ancho: g.size.width - 6) }
                    .aspectRatio(1 / Tarjeta.alto, contentMode: .fit)
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.snappy) { toca(i) } }
                    .onLongPressGesture(minimumDuration: 0.3) { lee?(mostrada) }
            }
        }
    }
}

/// After the last pack: which cards go in the deck, and a match with it.
private struct MazoView: View {
    let s: Sala, k: CGFloat, glosa: Bool, juega: (Rival.Nivel) -> Void
    @State private var nivel = Rival.Nivel.fácil
    @State private var lee: Carta?
    var body: some View {
        let dentro = s.d.mazo.sorted(), fuera = s.d.tomas.indices.filter { !s.d.mazo.contains($0) }, rotas = s.d.tomas.filter(\.gastada).count
        let enMazo = dentro.map { s.carta(s.d.tomas[$0].lema) }, criaturas = enMazo.filter { $0.tipo == "Criatura" }.count
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12 * k) {
                    if s.pedidas > 0 { Text("\(s.sabidas) of \(s.pedidas) words at the first try" + (rotas > 0 ? " · \(rotas) worn" : "")).font(Letra.cursiva(16 * k)).opacity(0.85) }
                    Rotulo(es: "En el mazo · \(dentro.count)", en: "\(criaturas) creatures · \(dentro.count - criaturas) spells · \(40 - dentro.count) lands · tap to swap, hold to read", glosa: true, letra: 20 * k)
                    CurvaView(cartas: enMazo)
                    Parrilla(s: s, orden: dentro, toca: s.cambia) { c in withAnimation(.snappy) { lee = c } }
                    Rotulo(es: "Fuera · \(fuera.count)", en: "Sideboard. Tap a card to put it in.", glosa: glosa, letra: 20 * k).padding(.top, 8)
                    Parrilla(s: s, orden: Array(fuera), toca: s.cambia) { c in withAnimation(.snappy) { lee = c } }.opacity(0.65)
                    Button { withAnimation { s.otro() } } label: { Rotulo(es: "Otro draft", en: "Draft again. These cards stay yours.", glosa: glosa, letra: 18 * k).padding(.horizontal, 14).frame(height: 54 * k) }.buttonStyle(Tablilla(color: "azul")).padding(.top, 10)
                }.padding(.horizontal, 14).padding(.vertical, 8)
            }
            VStack(spacing: 7 * k) {
                HStack(spacing: 8 * k) {
                    ForEach(Rival.Nivel.allCases, id: \.self) { n in Button { withAnimation(.snappy) { nivel = n } } label: { Rotulo(es: n.nombre, en: ["easy", "fair", "hard"][n.rawValue], glosa: glosa, letra: 15 * k).frame(width: 96 * k, height: 40 * k) }.buttonStyle(Tablilla(color: n == nivel ? "rojo" : "piedra", activa: n == nivel)) }
                }
                Button { juega(nivel) } label: { Rotulo(es: "¡A jugar!", en: s.vale ? "Against one of the other seven" : "A deck takes 22 to 25 cards", glosa: glosa || !s.vale, letra: 22 * k).frame(width: 260 * k, height: 56 * k) }.buttonStyle(Tablilla(color: s.vale ? "rojo" : "piedra")).disabled(!s.vale)
            }.padding(.vertical, 8 * k).frame(maxWidth: .infinity).background(Marco.mesa)
        }
        .overlay { if let c = lee { LecturaView(c: c, taller: s.taller) { withAnimation(.snappy) { lee = nil } } } }
        .onAppear { nivel = InicioView.sugiere(s.taller.diario.partidas) }
    }
}
