import Baraja
import SwiftUI

/// The middle of the table: a band of plaster with the sentence on it, written as it is made,
/// or an argument of stacked sentences waiting to come true from the last word back.
struct FraseView: View {
    let e: Encuentro, k: CGFloat
    /// A waiting sentence being read again.
    @Binding var mira: Habla?
    @Binding var lee: Carta?

    private var mostrandoPila: Bool { mira == nil && e.habla == nil && e.pregunta == nil && !e.p.pila.isEmpty && (e.ejercicio == nil && e.borrador == nil || e.falta == .queDicha) }
    private var rival: Bool {
        if let h = mira ?? e.habla { return h.de == 1 }
        if e.pregunta != nil { return true }
        if mostrandoPila { return e.p.pila.count == 1 ? e.p.pila[0].de == 1 : true }
        return false
    }
    private var colorFondo: String {
        if mostrandoPila && e.p.pila.count > 1 { return "noche" }
        return rival ? "granate" : "yeso"
    }
    var body: some View {
        // What was here before leaves at once, so two sentences are never on the wall together.
        ZStack { VStack(spacing: 5 * k) { contenido }.id(clave) }.transaction(value: clave) { $0.animation = nil }
        .padding(.horizontal, 16 * k).padding(.vertical, (mostrandoPila && e.p.pila.count > 1 ? 15 : 8) * k).frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color(pigmento: rival ? "blanco" : "tinta"))
        .background { Muralla(color: colorFondo, semilla: 9) }
        .overlay(alignment: .top) { filete }.overlay(alignment: .bottom) { filete }
        .animation(.easeInOut(duration: 0.25), value: colorFondo)
        .contentShape(Rectangle())
    }
    /// What the band is about: when it changes, everything on it does.
    private var clave: String {
        if let h = mira ?? e.habla { return "h\(h.id)" }
        if e.pregunta != nil { return "pregunta" }
        if e.falta == .queDicha { return "pila-no-\(e.p.pila.map(\.id))" }
        if e.ejercicio != nil { return "ejercicio-\(e.p.pila.count)" }
        if e.borrador != nil { return "borrador-\(e.p.pila.count)" }
        if !e.p.pila.isEmpty { return "pila-\(e.p.pila.map(\.id))" }
        return "\(e.modo) \(String(describing: e.pasoPrioridad)) \(e.recoge ?? 0) \(e.bloqueador ?? 0)"
    }
    /// The black and white line and the pearls between two scenes.
    private var filete: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color(pigmento: "tinta")).frame(height: 2); Rectangle().fill(Color(pigmento: "blanco")).frame(height: 1.6)
            Line().stroke(Color(pigmento: "blanco"), style: StrokeStyle(lineWidth: 3.4, lineCap: .round, dash: [0.01, 7])).frame(height: 8).background(Color(pigmento: "rojo"))
            Rectangle().fill(Color(pigmento: "blanco")).frame(height: 1.6); Rectangle().fill(Color(pigmento: "tinta")).frame(height: 2)
        }
    }
    struct Line: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX + 4, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } } }

    @ViewBuilder private var contenido: some View {
        if let q = e.pregunta {
            VStack(spacing: 3 * k) {
                Text(q.frase).font(Letra.titulo(15 * k)).foregroundStyle(Color(pigmento: "amarillo"))
                ForEach(q.acertijo.pistas, id: \.self) { x in PistaView(x: x, k: k) { e.taller.di(x.es, .rival) } }
            }
        } else if let h = mira ?? e.habla {
            Escrita(piezas: h.piezas, k: k, clara: h.de == 1, tapada: h.tapada).id(h.id)
            HStack(spacing: 8 * k) {
                if h.tono != .dice { Text(h.tono == .salta ? "¡Ahora!" : "Otra vez").font(Letra.titulo(15 * k)).foregroundStyle(Color(pigmento: h.de == 1 ? "amarillo" : "rojo")) }
                if let ci = h.carta, !h.tapada { chipCarta(ci, clara: h.de == 1, grande: true) }
                if h.espera || h.de == 1 || mira != nil {
                    Text(e.glosaDeHabla ? h.en : "¿?").font(e.glosaDeHabla ? Letra.cursiva(18 * k) : Letra.titulo(14 * k)).padding(.horizontal, 9 * k).padding(.vertical, 2 * k)
                        .overlay { if !e.glosaDeHabla { Capsule().strokeBorder(lineWidth: 1.4).opacity(0.6) } }.opacity(e.glosaDeHabla ? 1 : 0.8).multilineTextAlignment(.center)
                }
            }
        } else if e.falta == .queDicha {
            pilaArgumento(eligiendo: true)
        } else if let x = e.ejercicio {
            if let top = e.p.pila.last { contestoA(e.hablaEnPila(top)) }
            if x.escrito {
                Text(x.en).font(Letra.cursiva(23 * k)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if let d = x.dictado, !d.bien { Dictada(d: d, k: k) }
            } else {
                Escrita(piezas: x.piezas, k: k, ejercicio: x)
                if e.glosa { Text(x.en).font(Letra.cursiva(14.5 * k)).opacity(0.6).multilineTextAlignment(.center) }
            }
        } else if let q = e.enBorrador {
            if let top = e.p.pila.last { contestoA(e.hablaEnPila(top)) }
            Escrita(piezas: q, k: k, abierta: true)
        } else if !e.p.pila.isEmpty {
            if e.p.pila.count == 1 {
                let h = e.hablaEnPila(e.p.pila[0])
                Escrita(piezas: h.piezas, k: k, clara: h.de == 1, tapada: h.tapada).id(h.id)
                HStack(spacing: 8 * k) {
                    if h.tono == .salta { Text("¡Ahora!").font(Letra.titulo(14 * k)).foregroundStyle(Color(pigmento: h.de == 1 ? "amarillo" : "rojo")) }
                    if let ci = h.carta, !h.tapada { chipCarta(ci, clara: h.de == 1, grande: false) }
                    Text(e.glosaDeHabla ? h.en : "¿?").font(e.glosaDeHabla ? Letra.cursiva(16 * k) : Letra.titulo(13 * k)).padding(.horizontal, 8 * k).padding(.vertical, 1.5 * k)
                        .overlay { if !e.glosaDeHabla { Capsule().strokeBorder(lineWidth: 1.4).opacity(0.6) } }.opacity(e.glosaDeHabla ? 1 : 0.8)
                    if e.modo == .prioridad {
                        Text(e.glosa ? "¿Respondes? · In response?" : "¿Respondes?").font(Letra.cursiva(14 * k)).opacity(0.78)
                    }
                }
            } else {
                pilaArgumento(eligiendo: false)
            }
        } else if e.recoge != nil {
            Rotulo(es: "¿Quién la coge?", en: "Who picks it up?", glosa: e.glosa, letra: 26 * k)
        } else {
            switch e.modo {
            case .principal: Rotulo(es: e.p.haAtacado ? "¿Algo más?" : "¿Qué dices?", en: "Tap a card to say something" + (e.puedenAtacar.isEmpty ? "" : ", or creatures to attack"), glosa: e.glosa, letra: 28 * k)
            case .bloquear: Rotulo(es: e.bloqueador == nil ? "¿Quién bloquea?" : "¿A quién?", en: e.bloqueador == nil ? "Tap a creature of yours to stop an attacker" : "Tap the attacker it stops", glosa: e.glosa, letra: 28 * k)
            case .prioridad:
                switch e.pasoPrioridad {
                case .ataque: Rotulo(es: "Antes de bloquear", en: "Before blocks — play a quick card, or go on", glosa: e.glosa, letra: 26 * k)
                case .bloqueo: Rotulo(es: "¿Algo rápido?", en: "Before damage — play a quick card, or let combat happen", glosa: e.glosa, letra: 26 * k)
                case .final:
                    let mio = e.p.activo == 0
                    Rotulo(es: mio ? "Fin de tu turno" : "Fin del turno rival", en: mio ? "End of your turn — quick card or end" : "End of your rival’s turn — quick card before your turn", glosa: e.glosa, letra: 25 * k)
                default: Rotulo(es: "¿Algo rápido?", en: "Play a quick card, or pass", glosa: e.glosa, letra: 26 * k)
                }
            default: Rotulo(es: e.p.activo == 1 ? "Le toca a tu rival" : "", en: "Your rival’s turn", glosa: e.glosa && e.p.activo == 1, letra: 20 * k).opacity(0.5)
            }
        }
    }

    /// Tappable card chip beside a spoken spell so the player can inspect it immediately.
    private func chipCarta(_ ci: Int, clara: Bool, grande: Bool) -> some View {
        let c = e.carta(ci)
        return Button { withAnimation(.snappy) { lee = c } } label: {
            HStack(spacing: 4 * k) {
                Cuadro(c: c, taller: e.taller)
                    .frame(width: (grande ? 20 : 18) * k, height: (grande ? 15 : 14) * k)
                    .clipShape(RoundedRectangle(cornerRadius: 2.5))
                    .overlay(RoundedRectangle(cornerRadius: 2.5).strokeBorder(Color(pigmento: "tinta"), lineWidth: 1))
                Text(c.titulo).font(Letra.titulo((grande ? 13 : 12.5) * k))
            }
            .padding(.horizontal, 7 * k).padding(.vertical, (grande ? 2 : 1.5) * k)
            .background(Capsule().fill(clara ? Color.black.opacity(0.28) : Color(pigmento: "tinta").opacity(0.10)))
            .overlay(Capsule().strokeBorder(clara ? Color(pigmento: "amarillo").opacity(0.75) : Color(pigmento: "tinta").opacity(0.45), lineWidth: 1.1))
        }.buttonStyle(.plain)
    }

    /// A one-line reminder of the sentence being answered while the player drafts a reply.
    private func contestoA(_ h: Habla) -> some View {
        let es = h.tapada ? Encuentro.tapada(h.piezas) : h.es
        return HStack(spacing: 5 * k) {
            Image(systemName: "arrow.turn.down.right").font(.system(size: 11 * k, weight: .bold))
            Text(es).font(Letra.cursiva(14 * k)).lineLimit(1).truncationMode(.tail)
        }
        .foregroundStyle(Color(pigmento: h.de == 1 ? "blanco" : "tinta"))
        .padding(.horizontal, 10 * k).padding(.vertical, 2.5 * k)
        .background(Capsule().fill(Color(pigmento: h.de == 1 ? "granate" : "piedra").opacity(0.9)))
        .overlay(Capsule().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.2))
    }

    /// The whole stack as an argument: oldest at the top, newest (resolves first) highlighted at the bottom.
    private func pilaArgumento(eligiendo: Bool) -> some View {
        let pila = e.p.pila
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 4 * k) {
                ForEach(Array(pila.enumerated()), id: \.element.id) { idx, d in
                    let h = e.hablaEnPila(d), esTop = idx == pila.count - 1
                    let viva = eligiendo && e.dichasVivas.contains(d.id)
                    let texto = (idx > 0 ? "— " : "") + (h.tapada ? Encuentro.tapada(h.piezas) : h.es)
                    HStack(spacing: 6 * k) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(texto).font(Letra.titulo((esTop ? 19 : 15) * k)).lineLimit(2).minimumScaleFactor(0.75)
                            if e.glosaDeHabla { Text(h.en).font(Letra.cursiva(12.5 * k)).opacity(0.82).lineLimit(1) }
                        }
                        Spacer(minLength: 4)
                        if esTop && !eligiendo {
                            Text(e.glosa ? "1.º · first" : "1.º").font(Letra.titulo(11.5 * k))
                                .foregroundStyle(Color(pigmento: "tinta"))
                                .padding(.horizontal, 6 * k).padding(.vertical, 2 * k)
                                .background(Capsule().fill(Color(pigmento: "amarillo")))
                        }
                    }
                    .foregroundStyle(Color(pigmento: h.de == 1 ? "blanco" : "tinta"))
                    .padding(.horizontal, 10 * k).padding(.vertical, (esTop ? 4.5 : 3) * k)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { Muralla(color: h.de == 1 ? "granate" : "yeso", semilla: idx + 2).clipShape(RoundedRectangle(cornerRadius: 7)) }
                    .overlay {
                        if viva { Perlas(color: Color(pigmento: "amarillo"), r: 2, radio: 7) }
                        else { RoundedRectangle(cornerRadius: 7).strokeBorder(Color(pigmento: esTop ? "amarillo" : "tinta"), lineWidth: esTop ? 2.4 : 1.4) }
                    }
                    .opacity(esTop || viva ? 1 : 0.84)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if viva { withAnimation(.snappy) { e.tocaDicha(d.id) } }
                        else { withAnimation(.snappy) { e.glosaDeHabla.toggle() } }
                    }
                }
            }.padding(.vertical, 2)
        }.defaultScrollAnchor(.bottom)
    }
}

/// One clue; a tap says it again and shows its English.
private struct PistaView: View {
    let x: Acertijo.Pista, k: CGFloat, di: () -> Void
    @State private var en = false
    var body: some View { Text(en ? x.en : x.es).font(en ? Letra.cursiva(22 * k) : Letra.titulo(25 * k)).multilineTextAlignment(.center).minimumScaleFactor(0.7).onTapGesture { en.toggle(); if !en { di() } } }
}

/// What was typed, with the words that don't belong crossed out.
private struct Dictada: View {
    let d: Dictado, k: CGFloat
    var body: some View {
        Renglones(espacio: 7 * k, entre: 2) { ForEach(Array(d.palabras.enumerated()), id: \.offset) { _, x in
            Text(x.texto).font(Letra.titulo(22 * k)).strikethrough(!x.bien).foregroundStyle(Color(pigmento: x.bien ? "tinta" : "rojo"))
        } }
    }
}

/// A sentence in large letters, its first one painted red. Gaps are places where the plaster has come off.
struct Escrita: View {
    let piezas: [Pieza], k: CGFloat
    var clara = false, tapada = false, ejercicio: Ejercicio?
    /// Still missing a creature: no full stop yet.
    var abierta = false
    @State private var visibles = 0

    private struct Trozo: Identifiable { let id: Int; var texto: String; var hueco = false, activo = false, dado = false, tapado = false, falta = false, forma = false; var ancho = "" }
    private var trozos: [Trozo] {
        var r: [Trozo] = []
        for (i, x) in piezas.enumerated() {
            if x.texto == ",", !r.isEmpty { r[r.count - 1].texto += ","; continue }
            if tapada, x.señala { if r.last?.tapado != true { r.append(Trozo(id: i, texto: "", tapado: true, ancho: "la bruja")) }; continue }
            var t = Trozo(id: i, texto: x.texto, falta: x.falta == .quién || x.falta == .aQuién, forma: x.falta == .forma)
            if let e = ejercicio, e.huecos.contains(i), !e.hechos.contains(i) { t.hueco = true; t.activo = e.actual == i; t.ancho = x.opciones.max { $0.count < $1.count } ?? x.texto }
            t.dado = ejercicio?.regalados.contains(i) ?? false
            r.append(t)
        }
        if let i = r.firstIndex(where: { !$0.tapado }), i == 0, !r[0].hueco, let c = r[0].texto.firstIndex(where: \.isLetter) { r[0].texto.replaceSubrange(c...c, with: r[0].texto[c].uppercased()) }
        if !abierta, let u = r.indices.last, !"?!.".contains(r[u].texto.last ?? " ") { r[u].texto += "." }
        return r
    }
    private var cuerpo: CGFloat { let n = piezas.indices.map { i in ejercicio?.huecos.contains(i) == true ? max(4, piezas[i].opciones.map(\.count).max() ?? 0) + 1 : piezas[i].texto.count }.reduce(0, +) + piezas.count; return k * (n < 15 ? 42 : n < 19 ? 36 : n < 23 ? 31 : n < 34 ? 29 : n < 48 ? 25 : 21) }

    var body: some View {
        let ts = trozos
        Renglones(espacio: cuerpo * 0.24, entre: 1) {
            ForEach(Array(ts.enumerated()), id: \.element.id) { n, t in
                palabra(t, primera: n == 0).opacity(n < visibles ? 1 : 0).offset(y: n < visibles ? 0 : 6)
                    .animation(.easeOut(duration: 0.28).delay(ejercicio == nil && !abierta ? Double(n) * 0.09 : 0), value: visibles)
            }
        }
        .onAppear { visibles = 99 }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func palabra(_ t: Trozo, primera: Bool) -> some View {
        let f = Letra.titulo(cuerpo)
        if t.hueco || t.tapado {
            Text(t.ancho).font(f).hidden().padding(.horizontal, 5 * k).frame(minWidth: 62 * k)
                .overlay { GeometryReader { g in Image(decorative: Pared.hueco(clara ? "yeso" : "pardo", g.size.width, g.size.height, t.id + 1), scale: 2).resizable() } }
                .overlay { if t.activo { Latido().padding(.vertical, 2) } }
        } else if t.falta {
            Text(t.texto).font(Letra.cursiva(cuerpo * 0.86)).foregroundStyle(Color(pigmento: "rojo"))
        } else if t.forma {
            Text(t.texto).font(f).opacity(0.42)
        } else if primera, let i = t.texto.firstIndex(where: \.isLetter) {
            (Text(t.texto[..<i]) + Text(String(t.texto[i])).font(Letra.titulo(cuerpo * 1.42)).foregroundStyle(Color(pigmento: clara ? "amarillo" : "rojo")) + Text(t.texto[t.texto.index(after: i)...])).font(f)
        } else {
            Text(t.texto).font(f).foregroundStyle(t.dado ? Color(pigmento: "rojo") : Color(pigmento: clara ? "blanco" : "tinta"))
        }
    }
}
/// The open gap, breathing.
private struct Latido: View {
    @State private var fuerte = false
    var body: some View {
        RoundedRectangle(cornerRadius: 9).strokeBorder(Color(pigmento: "amarillo"), lineWidth: 3).shadow(color: Color(pigmento: "ocre"), radius: fuerte ? 7 : 2).opacity(fuerte ? 1 : 0.55)
            .onAppear { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { fuerte = true } }
    }
}
