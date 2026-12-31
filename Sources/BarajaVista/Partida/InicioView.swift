import Baraja
import SwiftUI

/// Shared 4-tier difficulty selector that fits cleanly on iPhone and Mac and remembers the player's choice.
struct SelectorNivelView: View {
    @Binding var nivel: Rival.Nivel
    let taller: Taller
    var glosa: Bool = true
    var k: CGFloat = 1
    var body: some View {
        HStack(spacing: 6 * k) {
            ForEach(Rival.Nivel.allCases, id: \.self) { n in
                Button {
                    withAnimation(.snappy) { nivel = n; taller.nivelRival = n }
                } label: {
                    Rotulo(es: n.nombre, en: n.en, glosa: glosa, letra: 13.5 * k)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: 40 * k)
                }
                .buttonStyle(Tablilla(color: n == nivel ? "rojo" : "piedra", activa: n == nivel))
            }
        }
        .frame(maxWidth: 460 * k)
    }
}

/// Before a match: two colors, and how hard a rival.
struct InicioView: View {
    let taller: Taller, sal: (() -> Void)?, empieza: (Encuentro) -> Void
    @State private var mios: [Mana]
    @State private var nivel: Rival.Nivel
    @State private var guardada: Bool
    init(taller: Taller, sal: (() -> Void)?, empieza: @escaping (Encuentro) -> Void) {
        self.taller = taller; self.sal = sal; self.empieza = empieza
        let r = taller.diario.partidas
        _mios = State(initialValue: r.last?.mios ?? [])
        _nivel = State(initialValue: taller.nivelRival); _guardada = State(initialValue: taller.diario.apunte != nil)
    }
    /// The level of the last match, or the next one after winning two in a row at it.
    static func sugiere(_ r: [Resultado]) -> Rival.Nivel {
        guard let u = r.last else { return .fácil }
        let dos = r.suffix(2); return dos.count == 2 && dos.allSatisfy { $0.gana && $0.nivel == u.nivel } ? Rival.Nivel(rawValue: u.nivel.rawValue + 1) ?? .maestro : u.nivel
    }
    var body: some View {
        let validos = taller.mazosGuardados.filter { m in m.vale && m.claves(coleccion: taller.coleccionJugador).count == m.cartas.count }
        let cat = taller.catalogo
        GeometryReader { g in
            let k = min(1.35, max(0.72, min(g.size.width / 393, g.size.height / 700)))
            ScrollView {
                VStack(spacing: 22 * k) {
                    VStack(spacing: 2) {
                        Text("Una partida").font(Letra.titulo(44 * k))
                        SelectorNivelView(nivel: $nivel, taller: taller, glosa: true, k: k)
                            .padding(.horizontal, 12 * k).padding(.top, 8 * k)
                    }
                    if guardada {
                        Button { if let e = Encuentro(retoma: taller) { empieza(e) } else { guardada = false } } label: { Rotulo(es: "Sigue la de antes", en: "Go on with the last match", glosa: true, letra: 18 * k).frame(width: 260 * k, height: 52 * k) }.buttonStyle(Tablilla(color: "verde"))
                    }
                    if !validos.isEmpty, let cat {
                        VStack(spacing: 8 * k) {
                            Rotulo(es: "Tus mazos", en: "Play a deck built from your collection", glosa: true, letra: 19 * k)
                            ForEach(validos) { m in
                                let cs = m.coloresActuales(cat)
                                let gastadas = m.cuantasGastadas(coleccion: taller.coleccionJugador)
                                Button { empieza(Encuentro(taller, mazo: m, nivel: nivel)) } label: {
                                    HStack(spacing: 10 * k) {
                                        if cs.isEmpty { MarcaView(.cosas, 26 * k) }
                                        else { HStack(spacing: -4 * k) { ForEach(cs, id: \.self) { SimboloView($0, 26 * k) } } }
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(m.nombre).font(Letra.titulo(19 * k)).lineLimit(1)
                                            Text("\(m.cartas.count) cartas · \(m.lugares) lugares" + (gastadas > 0 ? " · \(gastadas) gast." : "")).font(Letra.cursiva(12.5 * k)).opacity(0.8)
                                        }
                                        Spacer()
                                        Image(systemName: "play.fill").font(.system(size: 14 * k, weight: .bold))
                                    }.padding(.horizontal, 14 * k).frame(height: 54 * k)
                                }.buttonStyle(Tablilla(color: "azul"))
                            }
                        }.frame(maxWidth: 360 * k)
                    }
                    VStack(spacing: 10 * k) {
                        VStack(spacing: 2) {
                            Text(validos.isEmpty ? "Elige dos colores" : "Partida rápida").font(Letra.titulo(20 * k))
                            Text("Choose two colors. A random deck is made of their words.").font(Letra.cursiva(14.5 * k)).opacity(0.7)
                        }
                        VStack(spacing: 9 * k) { ForEach(Mana.allCases, id: \.self) { m in color(m, k) } }
                        Button { empieza(Encuentro(taller, mios: mios, nivel: nivel)) } label: { Text("¡A jugar!").font(Letra.titulo(26 * k)).frame(width: 240 * k, height: 58 * k) }
                            .buttonStyle(Tablilla(color: mios.count == 2 ? "rojo" : "piedra")).disabled(mios.count != 2).opacity(mios.count == 2 ? 1 : 0.5).padding(.top, 4 * k)
                    }.frame(maxWidth: 360 * k)
                    if let sal { Button(action: sal) { Text("Las cartas").font(Letra.titulo(17 * k)).padding(8) }.buttonStyle(.plain).opacity(0.8) }
                }.foregroundStyle(Color(pigmento: "blanco")).padding(.vertical, 26 * k).frame(maxWidth: .infinity, minHeight: g.size.height)
            }.scrollBounceBehavior(.basedOnSize)
        }
    }
    private func color(_ m: Mana, _ k: CGFloat) -> some View {
        let si = mios.contains(m)
        return Button { withAnimation(.snappy) { if let i = mios.firstIndex(of: m) { mios.remove(at: i) } else { mios = (mios + [m]).suffix(2) } } } label: {
            HStack(spacing: 14 * k) {
                SimboloView(m, 40 * k)
                VStack(alignment: .leading, spacing: 0) { Text(m.mundo).font(Letra.titulo(22 * k)); Text(["the village: people, faith, naps", "the sea: fish, sleep, questions", "the night: thieves, devils, death", "fire: soldiers, bulls, parties", "the countryside: beasts, teeth, rain"][m.rawValue]).font(Letra.cursiva(14 * k)).opacity(0.8) }
                Spacer()
            }.padding(.horizontal, 14 * k).frame(height: 58 * k)
        }.buttonStyle(Tablilla(color: Marco.pigmento(m), activa: si)).opacity(si || mios.count < 2 ? 1 : 0.6)
    }
}

/// After it: who won and how, and the sentences worth another look.
struct FinalView: View {
    let e: Encuentro, r: Resultado, otra: () -> Void
    var body: some View {
        ZStack {
            Muralla(color: r.gana ? "ocre" : "noche").overlay(Color.black.opacity(0.5)).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    Text(r.gana ? "¡Ganas!" : "Pierdes").font(Letra.titulo(60)); Text(r.como).font(Letra.titulo(21))
                    if let l = e.cronica.last(where: { $0.de == (r.gana ? 0 : 1) }) { Text("«\(l.es)»").font(Letra.cursiva(19)).opacity(0.85) }
                    Text("Turno \(r.turnos) · \(max(0, r.vida)) a \(max(0, r.vidaRival))").font(Letra.texto(16)).opacity(0.7)
                    if !e.dificiles.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Rotulo(es: "Otra vez, despacio", en: "The sentences that gave you trouble", glosa: true, letra: 20).frame(maxWidth: .infinity)
                            ForEach(e.dificiles) { d in
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(alignment: .firstTextBaseline) { Text(d.frase).font(Letra.titulo(20)); Spacer(); Image(systemName: "speaker.wave.2.fill").font(.system(size: 12)).opacity(0.6) }
                                    Text(d.en).font(Letra.cursiva(15)).opacity(0.75)
                                    if !d.dijo.isEmpty { Text("Dijiste: \(d.dijo.map { $0.trimmingCharacters(in: .punctuationCharacters) }.joined(separator: ", "))").font(Letra.texto(14)).foregroundStyle(Color(pigmento: "rojo")) }
                                }.contentShape(Rectangle()).onTapGesture { e.taller.di(d.frase, .jugador) }
                                if d.id != e.dificiles.last?.id { Rectangle().fill(Color(pigmento: "tinta").opacity(0.25)).frame(height: 1) }
                            }
                        }
                        .multilineTextAlignment(.leading).foregroundStyle(Color(pigmento: "tinta")).padding(16).background { Muralla(color: "yeso").clipShape(RoundedRectangle(cornerRadius: 10)) }.overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.4) }.frame(maxWidth: 520)
                    }
                    Button(action: otra) { Rotulo(es: "Otra partida", en: "Another match", glosa: e.glosa, letra: 24).frame(width: 240, height: 60) }.buttonStyle(Tablilla(color: "rojo")).padding(.top, 8)
                }.foregroundStyle(Color(pigmento: "blanco")).multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity)
            }.defaultScrollAnchor(.center, for: .alignment).scrollBounceBehavior(.basedOnSize)
        }
    }
}
