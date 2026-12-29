import Baraja
import SwiftUI

/// Where the hand was: the forms to choose from, the small words, and what it all costs. Everything within reach of a thumb.
struct AtrilView: View {
    let e: Encuentro, k: CGFloat
    @State private var escrito = ""
    @FocusState private var foco: Bool

    var body: some View {
        VStack(spacing: 9 * k) {
            if let a = e.aviso { AvisoView(a: a, k: k) }
            Group {
                if let x = e.ejercicio {
                    if x.escrito { campo } else if let i = x.actual { formas(x, i) } else { diloBoton }
                } else if let f = e.falta { pide(f) }
            }.frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            HStack(spacing: 9 * k) {
                Button { withAnimation(.snappy) { e.suelta() } } label: { Image(systemName: "xmark").font(.system(size: 15 * k, weight: .bold)).frame(width: 42 * k, height: 42 * k) }
                    .buttonStyle(Tablilla(color: "piedra")).keyboardShortcut(.cancelAction).accessibilityLabel("Déjalo")
                if e.fichas.isEmpty { Spacer() } else { fichas }
                if let c = e.coste { CosteView(c, 24 * k).contentTransition(.numericText()) }
                if e.borrador != nil {
                    Button { withAnimation(.snappy) { e.deMemoria.toggle() } } label: { Image(systemName: e.deMemoria ? "pencil.and.scribble" : "pencil").font(.system(size: 18 * k, weight: .semibold)).frame(width: 44 * k, height: 42 * k) }
                        .buttonStyle(Tablilla(color: e.deMemoria ? "azul" : "piedra", activa: e.deMemoria)).accessibilityLabel("De memoria")
                }
            }
        }
        .padding(.horizontal, 14 * k).padding(.top, 8 * k).padding(.bottom, 6 * k)
    }

    private func formas(_ x: Ejercicio, _ i: Int) -> some View {
        let o = x.piezas[i].opciones, malas = x.fallos[i] ?? [], largo = o.map(\.count).max() ?? 4
        return HStack(spacing: 9 * k) {
            ForEach(o, id: \.self) { f in
                let mala = malas.contains(f)
                Button { withAnimation(.snappy) { e.responde(f) } } label: {
                    Text(f.trimmingCharacters(in: .punctuationCharacters)).font(Letra.titulo((o.count > 3 || largo > 9 ? 20 : 25) * k)).lineLimit(1).minimumScaleFactor(0.5).strikethrough(mala).padding(.horizontal, 4).frame(maxWidth: 190 * k).frame(height: 56 * k)
                }.buttonStyle(Tablilla(color: mala ? "piedra" : "yeso")).disabled(mala).opacity(mala ? 0.5 : 1)
            }
        }
    }
    private var diloBoton: some View {
        Button { e.dilo() } label: { Rotulo(es: "¡Dilo!", en: "Say it", glosa: e.glosa, letra: 24 * k).frame(width: 200 * k, height: 56 * k) }.buttonStyle(Tablilla(color: "rojo")).keyboardShortcut(.defaultAction)
    }
    private var campo: some View {
        HStack(spacing: 8 * k) {
            TextField("", text: $escrito)
                .textFieldStyle(.plain).font(Letra.titulo(20 * k)).foregroundStyle(Color(pigmento: "tinta")).autocorrectionDisabled().focused($foco).onSubmit(manda)
                .background(alignment: .leading) { if escrito.isEmpty { Text("En español…").font(Letra.cursiva(20 * k)).foregroundStyle(Color(pigmento: "tinta").opacity(0.5)) } }
                .padding(.horizontal, 12 * k).frame(height: 52 * k).background { Muralla(color: "blanco").clipShape(RoundedRectangle(cornerRadius: 8)) }.overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2.4) }
            #if os(iOS)
                .textInputAutocapitalization(.never)
            #endif
            Button(action: manda) { Rotulo(es: "¡Dilo!", en: "Say it", glosa: false, letra: 18 * k).frame(width: 74 * k, height: 52 * k) }.buttonStyle(Tablilla(color: "rojo"))
        }.onAppear { foco = true }
    }
    private func manda() { withAnimation(.snappy) { e.escribe(escrito) } }

    @ViewBuilder private func pide(_ f: Encuentro.Falta) -> some View {
        switch f {
        case .quien: pregunta("¿Quién?", "Tap who does it")
        case .aQuien: pregunta("¿A quién?", "Tap whom it happens to")
        case .queDicha: pregunta("¿A qué frase?", "Tap the sentence on the stack to counter")
        case .que:
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7 * k) { ForEach(e.buscables, id: \.self) { c in
                    Button { withAnimation(.snappy) { e.busca(c) } } label: { CartaMano(c: e.carta(c), taller: e.taller, ancho: 82 * k, apagada: false) }.buttonStyle(.plain)
                } }.padding(.horizontal, 4)
            }.frame(height: 112 * k)
        }
    }
    private func pregunta(_ es: String, _ en: String) -> some View { Rotulo(es: es, en: en, glosa: e.glosa, letra: 25 * k).foregroundStyle(Color(pigmento: "blanco")).frame(height: 56 * k) }

    private var fichas: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7 * k) {
                ForEach(e.fichas, id: \.ficha) { f in
                    Button { withAnimation(.snappy) { e.toca(f.ficha) } } label: {
                        HStack(spacing: 5 * k) { Text((f.dentro ? "" : "+ ") + f.palabra).font(Letra.titulo(17 * k)); if f.coste.total > 0 { CosteView(f.coste, 15 * k) } }.padding(.horizontal, 10 * k).frame(height: 42 * k)
                    }.buttonStyle(Tablilla(color: { if case .adjetivo(let a) = f.ficha { return Marco.color(e.carta(a)) }; return "granate" }(), activa: f.dentro))
                }
            }.frame(minWidth: 0)
        }.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

/// A comment on what was said, in English.
struct AvisoView: View {
    let a: String, k: CGFloat
    var body: some View {
        Text(texto).font(Letra.texto(15.5 * k)).foregroundStyle(Color(pigmento: "tinta")).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12 * k).padding(.vertical, 7 * k).frame(maxWidth: 560 * k, alignment: .leading)
            .background { Muralla(color: "amarillo").clipShape(RoundedRectangle(cornerRadius: 8)) }.overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "tinta"), lineWidth: 2) }
            .transition(.scale(scale: 0.94).combined(with: .opacity))
    }
    /// Spanish, between asterisks, in red italics.
    private var texto: AttributedString {
        var r = AttributedString()
        for (i, t) in a.components(separatedBy: "*").enumerated() { var x = AttributedString(t); if i % 2 == 1 { x.font = Letra.cursiva(16.5 * k); x.foregroundColor = Color(pigmento: "granate") }; r += x }
        return r
    }
}
