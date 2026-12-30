import Baraja
import SwiftUI

/// The first time: whether he has played Magic, the game in a few words, a first match, and the way to the draft.
struct BienvenidaView: View {
    let taller: Taller, alDraft: () -> Void, sal: () -> Void
    private enum Paso: Equatable { case pregunta, cuenta(Int), partida, luego }
    @State private var paso = Paso.pregunta
    @State private var e: Encuentro?
    @State private var confirmaReinicio = false
    @State private var reiniciada = false
    init(_ taller: Taller, paso n: Int = 0, alDraft: @escaping () -> Void, sal: @escaping () -> Void) { self.taller = taller; self.alDraft = alDraft; self.sal = sal; _paso = State(initialValue: n == 0 ? .pregunta : n > 8 ? .luego : .cuenta(n - 1)) }

    private struct Hoja { let cartas: [String], es: String, en: String }
    private var hojas: [Hoja] {
        taller.guia.magic == true ? [
            Hoja(cartas: ["loba", "campo", "morder"], es: "Como Magic", en: "Forty cards, seventeen lands, five colors, twenty life. Creatures attack and block as you know them. Lands are *places*, artifacts are *things*, enchantments are *ideas*, sorceries are *verbs*, auras and tricks are *adjectives*."),
            Hoja(cartas: ["caballero", "loba"], es: "Pero hablas tú", en: "Every play is a sentence you say in Spanish, and what you say is what happens: *La loba muerde al caballero.* There is a real stack: instants and flash creatures interrupt with *Pero antes…*, and the game stops only when you can act."),
        ] : [
            Hoja(cartas: ["loba"], es: "Una carta, una palabra", en: "Every card is a Spanish word. You play it by saying a sentence, and what you say is what happens: *Viene una loba*, and a she-wolf comes to fight for you."),
            Hoja(cartas: ["perro", "caballero"], es: "Tú contra tu rival", en: "You each have lives: normally twenty. Your creatures attack your rival, and your rival’s attack you. Whoever takes the other to zero wins."),
            Hoja(cartas: ["campo", "caballo", "morder"], es: "Lugares, criaturas y más", en: "Places give *maná*, which pays for the rest. Creatures fight. Verbs, adjectives and things turn a fight around. Don’t learn it now: I’ll tell you each thing when it comes up."),
        ]
    }

    var body: some View {
        if paso == .partida, let e { PartidaView(taller, encuentro: e) { withAnimation { paso = .luego } } } else {
            GeometryReader { g in
                let k = max(0.8, min(1.5, min(g.size.width / 393, g.size.height / 720)))
                VStack(spacing: 20 * k) {
                    Spacer(minLength: 0)
                    switch paso {
                    case .pregunta:
                        Text("Baraja").font(Letra.titulo(58 * k)); cartas(["niña", "dragón", "gato"], k)
                        Rotulo(es: "¿Has jugado a Magic?", en: "Have you played Magic: The Gathering?", glosa: true, letra: 28 * k)
                        HStack(spacing: 12 * k) { boton("No", "No, start from zero", "azul", k, 165) { responde(false) }; boton("Sí", "Yes, I know it", "rojo", k, 165) { responde(true) } }
                        if taller.guia.magic != nil {
                            Button(action: sal) { Text("Back to the cards").font(Letra.cursiva(16 * k)).underline().padding(6) }.buttonStyle(.plain).opacity(0.75)
                        }
                        let conocidas = taller.memoria.jugadas.count
                        if conocidas > 0 || !taller.diario.respuestas.isEmpty {
                            Button { confirmaReinicio = true } label: {
                                Text(conocidas > 0 ? "Reset word memory (\(conocidas) words)" : "Reset word memory")
                                    .font(Letra.cursiva(15 * k)).underline().padding(6)
                            }.buttonStyle(.plain).opacity(0.65)
                        } else if reiniciada {
                            Text("Word memory cleared — all card names are visible again.")
                                .font(Letra.cursiva(15 * k)).opacity(0.8).padding(.top, 4)
                        }
                    case .cuenta(let i):
                        let h = hojas[min(i, hojas.count - 1)], última = i >= hojas.count - 1
                        cartas(h.cartas, k)
                        Text(h.es).font(Letra.titulo(32 * k)).multilineTextAlignment(.center)
                        AvisoView(a: h.en, k: k * 1.12).padding(.horizontal, 20)
                        boton(última ? "¡A jugar!" : "Sigue", última ? "A first match, with help" : "Go on", "rojo", k, 230) { if última { let n = Encuentro(guiado: taller); e = n; paso = .partida } else { paso = .cuenta(i + 1) } }
                        Button { withAnimation { paso = .luego } } label: { Text("Skip the first match").font(Letra.cursiva(16 * k)).underline().padding(8) }.buttonStyle(.plain).opacity(0.75)
                    default:
                        cartas(["ángel", "bruja", "sirena"], k)
                        Rotulo(es: "Ahora, tus cartas", en: "That deck was borrowed. In a draft you choose your own, and you keep every card you take.", glosa: true, letra: 30 * k).padding(.horizontal, 24)
                        boton("Al draft", "To the draft", "azul", k, 230) { sal(); alDraft() }
                        Button(action: sal) { Text("Look at the cards first").font(Letra.cursiva(16 * k)).underline().padding(8) }.buttonStyle(.plain).opacity(0.75)
                    }
                    Spacer(minLength: 0)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa.ignoresSafeArea()).environment(\.colorScheme, .dark)
            .alert("Reset word memory?", isPresented: $confirmaReinicio) {
                Button("Reset", role: .destructive) { taller.reiniciaMemoria(); reiniciada = true }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All card names and pictures will show again until you play them in a match. Your match history and collection stay.")
            }
        }
    }
    private func responde(_ si: Bool) { taller.guia.olvida(); taller.guia.magic = si; paso = .cuenta(0) }
    private func cartas(_ l: [String], _ k: CGFloat) -> some View {
        HStack(spacing: -14 * k) { ForEach(Array(l.enumerated()), id: \.offset) { i, x in
            if let c = taller.cartas.first(where: { $0.lema == x.precomposedStringWithCanonicalMapping }) { CartaMano(c: c, taller: taller, ancho: (l.count == 1 ? 175 : 122) * k, apagada: false).rotationEffect(.degrees((Double(i) - Double(l.count - 1) / 2) * 7)).shadow(color: .black.opacity(0.5), radius: 5, y: 3) }
        } }.padding(.vertical, 8 * k)
    }
    private func boton(_ es: String, _ en: String, _ color: String, _ k: CGFloat, _ w: CGFloat, _ f: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { f() } } label: { Rotulo(es: es, en: en, glosa: true, letra: 23 * k).frame(width: w * k, height: 64 * k) }.buttonStyle(Tablilla(color: color))
    }
}
