import Baraja
import SwiftUI

/// The middle of the table: a band of plaster with the sentence on it, written as it is made.
struct FraseView: View {
    let e: Encuentro, k: CGFloat
    /// A waiting sentence being read again.
    @Binding var mira: Habla?

    private var rival: Bool { (mira ?? e.habla)?.de == 1 || e.pregunta != nil }
    var body: some View {
        // What was here before leaves at once, so two sentences are never on the wall together.
        ZStack { VStack(spacing: 6 * k) { contenido }.id(clave) }.transaction(value: clave) { $0.animation = nil }
        .padding(.horizontal, 18 * k).padding(.vertical, 10 * k).frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color(pigmento: rival ? "blanco" : "tinta"))
        .background { Muralla(color: rival ? "granate" : "yeso", semilla: 9) }
        .overlay(alignment: .top) { filete }.overlay(alignment: .bottom) { filete }
        .animation(.easeInOut(duration: 0.25), value: rival)
        .contentShape(Rectangle())
    }
    /// What the band is about: when it changes, everything on it does.
    private var clave: String {
        if let h = mira ?? e.habla { return "h\(h.id)" }
        return e.pregunta != nil ? "pregunta" : e.ejercicio != nil ? "ejercicio" : e.borrador != nil ? "borrador" : "\(e.modo) \(e.recoge ?? 0) \(e.bloqueador ?? 0)"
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
                if h.espera || h.de == 1 || mira != nil {
                    Text(e.glosaDeHabla ? h.en : "¿?").font(e.glosaDeHabla ? Letra.cursiva(18 * k) : Letra.titulo(14 * k)).padding(.horizontal, 9 * k).padding(.vertical, 2 * k)
                        .overlay { if !e.glosaDeHabla { Capsule().strokeBorder(lineWidth: 1.4).opacity(0.6) } }.opacity(e.glosaDeHabla ? 1 : 0.8).multilineTextAlignment(.center)
                }
            }
        } else if let x = e.ejercicio {
            if x.escrito {
                Text(x.en).font(Letra.cursiva(25 * k)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if let d = x.dictado, !d.bien { Dictada(d: d, k: k) }
            } else { Escrita(piezas: x.piezas, k: k, ejercicio: x) ; if e.glosa { Text(x.en).font(Letra.cursiva(15 * k)).opacity(0.6).multilineTextAlignment(.center) } }
        } else if let q = e.enBorrador { Escrita(piezas: q, k: k, abierta: true)
        } else if e.recoge != nil { Rotulo(es: "¿Quién la coge?", en: "Who picks it up?", glosa: e.glosa, letra: 26 * k)
        } else {
            switch e.modo {
            case .principal: Rotulo(es: e.p.haAtacado ? "¿Algo más?" : "¿Qué dices?", en: "Tap a card to say something" + (e.puedenAtacar.isEmpty ? "" : ", or creatures to attack"), glosa: e.glosa, letra: 28 * k)
            case .bloquear: Rotulo(es: e.bloqueador == nil ? "¿Quién bloquea?" : "¿A quién?", en: e.bloqueador == nil ? "Tap a creature of yours to stop an attacker" : "Tap the attacker it stops", glosa: e.glosa, letra: 28 * k)
            case .truco: Rotulo(es: "¿Algo rápido?", en: "A chance to say something quick before the blows land", glosa: e.glosa, letra: 28 * k)
            case .responder:
                if case .responder(let d) = e.p.espera { Escrita(piezas: Lengua.piezas(d, e.p), k: k) }
                Rotulo(es: "¿Dices que no?", en: "Your No would stop this sentence", glosa: e.glosa, letra: 17 * k)
            default: Rotulo(es: e.p.activo == 1 ? "Le toca a tu rival" : "", en: "Your rival’s turn", glosa: e.glosa && e.p.activo == 1, letra: 20 * k).opacity(0.5)
            }
        }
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
