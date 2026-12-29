import Baraja
import SwiftUI

/// A match: choosing colors, the table, and how it ended.
public struct PartidaView: View {
    let taller: Taller, sal: (() -> Void)?
    @State private var e: Encuentro?
    public init(_ taller: Taller, encuentro: Encuentro? = nil, sal: (() -> Void)? = nil) { self.taller = taller; self.sal = sal; _e = State(initialValue: encuentro) }

    public var body: some View {
        ZStack {
            Color(red: 0.105, green: 0.085, blue: 0.075).ignoresSafeArea()
            if let e {
                MesaView(e: e) { e.deja(); withAnimation { self.e = nil } }.id(ObjectIdentifier(e))
                    .overlay { if let r = e.resultado { FinalView(e: e, r: r, otra: { withAnimation { self.e = nil } }).transition(.opacity) } }
            } else { InicioView(taller: taller, sal: sal) { n in withAnimation { e = n }; n.empieza() } }
        }
        .environment(\.colorScheme, .dark)
        .onAppear { if let e { e.empieza() } }
    }
}

/// The table, from the rival's side down to the player's hand.
struct MesaView: View {
    let e: Encuentro, deja: () -> Void
    @State private var lee: Carta?
    @State private var mira: Habla?
    @State private var cronica = false

    var body: some View {
        GeometryReader { g in
            let s = g.size, apaisado = s.height < 520, ancho = s.width > 1000
            Group {
                if apaisado { tumbada(s) } else if ancho {
                    HStack(spacing: 0) { mesa(CGSize(width: s.width - 310, height: s.height)); LateralView(e: e, lee: lee).frame(width: 310) }
                } else { mesa(s) }
            }
            .overlay { EfectosView(e: e.efectos).ignoresSafeArea(.keyboard) }.coordinateSpace(.named("mesa"))
        }
        .overlay { if let c = lee { LecturaView(c: c, taller: e.taller) { withAnimation(.snappy) { lee = nil } } } }
        .sheet(isPresented: $cronica) { CronicaView(e: e) }
        .sensoryFeedback(.impact(weight: .heavy), trigger: e.efectos.golpes)
        .onChange(of: e.habla?.id) { mira = nil }
    }

    /// Upright: rival, sentence, player, hand.
    private func mesa(_ s: CGSize) -> some View {
        let k = max(0.8, min(1.7, min(s.width / 393, s.height / 750))), escribe = e.ejercicio?.escrito == true
        return VStack(spacing: 0) {
            lado(1, k).frame(maxHeight: .infinity)
            if let q = e.pregunta {
                FraseView(e: e, k: k, mira: $mira).frame(height: 130 * k)
                DondeView(e: e, q: q).frame(height: min(s.height * 0.46, 420 * k)).background { Muralla(color: "noche").overlay(Color.black.opacity(0.3)) }
                if q.elegida != nil { acierto(q, k) }
            } else {
                FraseView(e: e, k: k, mira: $mira).frame(height: (escribe ? 150 : 172) * k).onTapGesture { tocaFrase() }.zIndex(1)
                lado(0, k).frame(maxHeight: .infinity)
                abajo(k).frame(height: 188 * k)
            }
        }
        .background(alignment: .bottom) { Muralla(color: pared(0), semilla: 7).overlay(Color.black.opacity(0.62)).frame(height: 188 * k + 60).ignoresSafeArea() }
    }
    /// On its side: the table on the left, the words on the right.
    private func tumbada(_ s: CGSize) -> some View {
        let k = max(0.72, s.height / 430)
        return HStack(spacing: 0) {
            VStack(spacing: 0) { lado(1, k).frame(maxHeight: .infinity); lado(0, k).frame(maxHeight: .infinity) }.frame(width: s.width * 0.5)
            VStack(spacing: 0) {
                FraseView(e: e, k: k * 0.92, mira: $mira).onTapGesture { tocaFrase() }
                if let q = e.pregunta { DondeView(e: e, q: q).frame(height: s.height * 0.62) } else { abajo(k).frame(height: 176 * k) }
            }.background { Muralla(color: pared(0), semilla: 7).overlay(Color.black.opacity(0.62)).ignoresSafeArea() }
        }
    }
    private func pared(_ j: Int) -> String { ["ocre", "azul", "noche", "rojo", "verde"][(j == 0 ? e.apunte.mios : e.apunte.suyos)[0].rawValue] }

    private func tocaFrase() {
        if mira != nil { withAnimation { mira = nil } } else if e.habla?.espera == true || e.habla?.de == 1 { withAnimation(.snappy) { e.glosaDeHabla.toggle() } } else { withAnimation(.snappy) { e.glosa.toggle() } }
    }

    /// One player's half: bar, creatures, and the sentences that wait.
    private func lado(_ j: Int, _ k: CGFloat) -> some View {
        let cosas = e.p.mesa.filter { $0.de == j && $0.lleva == nil }.sorted { (e.p.esCriatura($0) ? 0 : 1, $0.id) < (e.p.esCriatura($1) ? 0 : 1, $1.id) }
        let barra = HStack(spacing: 8 * k) {
            JugadorView(e: e, j: j, k: k).contentShape(Rectangle()).onTapGesture { if j == 1 { e.tocaRival() } }
            Spacer(minLength: 0)
            if j == 1 { menu(k) } else { boton(k) }
        }.padding(.horizontal, 12 * k).padding(.vertical, 5 * k)
        return VStack(spacing: 0) {
            if j == 1 { barra }
            if j == 1 { carteles(1, k) }
            GeometryReader { g in
                let l = tamaño(cosas.count, g.size, 128 * k)
                Renglones(espacio: 12, entre: 12) {
                    ForEach(cosas) { c in
                        CosaView(e: e, c: c, lado: l)
                            .onTapGesture { if e.habla?.espera == true { e.sigue() } else if !withAnimation(.snappy, { e.toca(c.id) }) { lee = e.carta(c.carta) } }
                            .onLongPressGesture(minimumDuration: 0.3) { lee = e.carta(c.carta) }
                            .transition(.asymmetric(insertion: .scale(scale: 0.3).combined(with: .opacity).combined(with: .offset(y: j == 0 ? 90 : -90)), removal: .identity))
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.zIndex(2)
            if j == 0 { carteles(0, k); barra }
        }
        .background { Muralla(color: pared(j), semilla: j * 4 + 2).overlay(Color.black.opacity(0.4)).ignoresSafeArea() }
        .contentShape(Rectangle()).onTapGesture { if e.habla?.espera == true { e.sigue() } }
        .zIndex(e.efectos.empuje.keys.contains { id in e.p.indice(id).map { e.p.mesa[$0].de == j } ?? false } ? 3 : 0)
    }
    /// As large as `n` things can be in the room there is.
    private func tamaño(_ n: Int, _ s: CGSize, _ tope: CGFloat) -> CGFloat {
        guard n > 0 else { return tope }
        return (1...4).map { f in
            let col = CGFloat((n + f - 1) / f)
            return min((s.width - 16) / col - 19, ((s.height - 12) / CGFloat(f) - 18) / 0.99)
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
            Divider()
            Button("Dejar la partida", systemImage: "door.left.hand.open", action: deja)
        } label: { Image(systemName: "ellipsis").font(.system(size: 17 * k, weight: .bold)).foregroundStyle(Color(pigmento: "blanco")).frame(width: 40 * k, height: 40 * k).contentShape(Rectangle()) }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
    /// The one button that is always in the same place: what happens if nothing more is said.
    @ViewBuilder private func boton(_ k: CGFloat) -> some View {
        let (es, en, color): (String, String, String) = switch e.modo {
        case .escucha: ("Sigue", "Go on", "rojo")
        case .bloquear: ("No bloqueo", "I don’t block", "piedra")
        case .truco: ("Nada", "Nothing", "piedra")
        case .responder: ("Vale", "Fine", "piedra")
        case .principal: ("Fin del turno", "End turn", e.jugables.isEmpty && e.puedenAtacar.isEmpty ? "rojo" : "piedra")
        default: ("", "", "")
        }
        if !es.isEmpty, e.ejercicio == nil, e.borrador == nil {
            Button { withAnimation(.snappy) { if e.modo == .escucha { e.sigue() } else { e.pasa() } } } label: { Rotulo(es: es, en: en, glosa: e.glosa, letra: 16 * k).padding(.horizontal, 12 * k).frame(minWidth: 96 * k, minHeight: 42 * k, maxHeight: 42 * k) }
                .buttonStyle(Tablilla(color: color)).keyboardShortcut(.space, modifiers: []).fixedSize()
        }
    }
    @ViewBuilder private func abajo(_ k: CGFloat) -> some View {
        if e.borrador != nil || e.ejercicio != nil || e.recoge != nil { if !e.ocupado { AtrilView(e: e, k: k).transition(.move(edge: .bottom).combined(with: .opacity)) } else { Color.clear } } else {
            ManoView(e: e, lee: $lee).overlay(alignment: .top) { if let a = e.aviso { AvisoView(a: a, k: k).padding(.top, 4).onTapGesture { withAnimation { e.aviso = nil } } } }
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
    private func acierto(_ q: Pregunta, _ k: CGFloat) -> some View {
        let bien = q.elegida == q.donde.buena
        return Button { e.sigue() } label: { Rotulo(es: bien ? "¡Eso es! Es tuya." : "No era esa. Pero esta es tuya.", en: bien ? "That’s it. It’s yours." : "Not that one, but you keep it.", glosa: e.glosa, letra: 19 * k).padding(.horizontal, 20 * k).frame(height: 54 * k) }
            .buttonStyle(Tablilla(color: bien ? "verde" : "piedra")).padding(10 * k)
    }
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

/// A card read at full size. Its texts turn into English when tapped.
struct LecturaView: View {
    let c: Carta, taller: Taller, cierra: () -> Void
    var body: some View {
        GeometryReader { g in
            let s = min(1.35, (g.size.width - 28) / Marco.ancho, (g.size.height - 90) / Marco.alto)
            ZStack {
                Color.black.opacity(0.66).ignoresSafeArea().onTapGesture(perform: cierra)
                VStack(spacing: 12) {
                    CartaInclinada(c: c, taller: taller, escala: s, interactiva: true)
                    Button { taller.di(c.lema) } label: { Label(c.en, systemImage: "speaker.wave.2.fill").font(Letra.cursiva(20)).foregroundStyle(Color(pigmento: "blanco")) }.buttonStyle(.plain)
                }
            }.frame(width: g.size.width, height: g.size.height)
        }.transition(.opacity)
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
            if let c = carta { CartaView(c, e.taller.quietas[c.lema], interactiva: true).scaleEffect(0.75).frame(width: Marco.ancho * 0.75, height: Marco.alto * 0.75).id(c.lema) }
            ScrollView { LineasView(e: e, lineas: e.cronica) }.defaultScrollAnchor(.bottom)
        }.padding(20).foregroundStyle(Color(pigmento: "blanco")).background(Color(red: 0.105, green: 0.085, blue: 0.075))
    }
    private var carta: Carta? {
        if let b = e.borrador { return e.carta(b.carta) }
        if let i = e.habla?.señala.compactMap(e.p.indice).first { return e.carta(e.p.mesa[i].carta) }
        return (e.p.mesa.last?.carta).map(e.carta)
    }
}
