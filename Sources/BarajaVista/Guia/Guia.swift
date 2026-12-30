import Baraja
import SwiftUI

/// Something to know, told the first time it matters: one way for whoever has played Magic, another for whoever hasn't.
struct Leccion: Identifiable, Equatable {
    let id: String, magic: String, nuevo: String
    init(_ id: String, magic: String, nuevo: String) { self.id = id; self.magic = magic; self.nuevo = nuevo }
    init(_ id: String, _ ambos: String) { self.init(id, magic: ambos, nuevo: ambos) }
}

/// Who the player is, and what he has been told already. Kept on the device.
@MainActor @Observable public final class Guia {
    /// Whether he has played Magic; nil until he has been asked.
    var magic: Bool? { didSet { UserDefaults.standard.set(magic, forKey: "magic") } }
    private(set) var sabidas: Set<String> { didSet { UserDefaults.standard.set(Array(sabidas), forKey: "lecciones") } }
    init() { magic = UserDefaults.standard.object(forKey: "magic") as? Bool; sabidas = Set(UserDefaults.standard.stringArray(forKey: "lecciones") ?? []) }

    func aprende(_ id: String) { sabidas.insert(id) }
    /// From the beginning again.
    func olvida() { magic = nil; sabidas = [] }
    func texto(_ l: Leccion) -> String { magic == true ? l.magic : l.nuevo }

    private func primera(_ l: [(Bool, Leccion)]) -> Leccion? { magic == nil ? nil : l.first { $0.0 && !sabidas.contains($0.1.id) }?.1 }

    /// Still to be taught. Until then the player takes that step himself, even when there is only one way to take it.
    func pendiente(_ id: String) -> Bool { magic != nil && !sabidas.contains(id) }

    /// What to tell in a match, as it stands.
    func toca(_ e: Encuentro) -> Leccion? {
        if let x = e.ejercicio, !e.ocupado, x.actual != nil || x.escrito { return primera([(true, Self.hueco), (!e.atacan.isEmpty, Self.masAtacantes)]) }
        if let b = e.borrador, !e.ocupado { let f = e.cat[b.carta]; return primera([(e.falta == .quien, Self.quien(f)), (e.falta == .aQuien, Self.aQuien(f))]) }
        let puede = Set(e.jugables.map { e.cat[$0].tipo })
        func hay(_ t: Ficha.Tipo) -> Bool { puede.contains(t) }
        switch e.modo {
        case .escucha: return primera([(e.habla?.de == 1, Self.escucha)])
        case .bloquear: return primera([(e.bloqueador != nil, Self.aQuienBloquea), (e.bloqueador == nil, Self.bloquear)])
        case .prioridad:
            if !e.p.pila.isEmpty { return primera([(true, Self.pila)]) }
            switch e.pasoPrioridad {
            case .ataque: return primera([(true, Self.antesDeBloquear)])
            case .bloqueo: return primera([(true, Self.antesDeGolpes)])
            case .final where e.p.activo == 1: return primera([(true, Self.finRival)])
            default: return nil
            }
        case .principal: return primera([
            (hay(.Lugar), Self.lugar), (hay(.Criatura), Self.criatura), (!e.puedenAtacar.isEmpty, Self.atacar),
            (hay(.Verbo), Self.verbo(e)), (hay(.Adjetivo), Self.adjetivo), (hay(.Objeto), Self.objeto), (hay(.Idea), Self.idea), (hay(.Pregunta), Self.pregunta),
            (!e.p.haAtacado && puede.isEmpty && e.puedenAtacar.isEmpty, Self.fin),
            (e.p.turno > 6, Self.leer), (e.p.turno > 8 && !puede.isEmpty, Self.pequeñas), (e.p.turno > 10 && !puede.isEmpty, Self.memoria),
        ])
        default: return nil
        }
    }
    /// What the hand points at while a lesson is told: things on the table, the first card of a kind, or the button.
    func dedo(_ l: Leccion?, _ e: Encuentro) -> Dedo {
        guard let l else { return Dedo() }
        func mano(_ t: Ficha.Tipo) -> Dedo { Dedo(carta: e.mano.firstIndex { e.cat[$0].tipo == t && e.jugables.contains($0) }) }
        func rapida() -> Dedo {
            if let i = e.mano.firstIndex(where: { e.jugables.contains($0) && e.cat[$0].rapida }) { return Dedo(carta: i) }
            return Dedo(boton: true)
        }
        switch l.id {
        case "lugar": return mano(.Lugar)
        case "criatura": return mano(.Criatura)
        case "unVerbo": return mano(.Verbo)
        case "adjetivo": return mano(.Adjetivo)
        case "objeto": return mano(.Objeto)
        case "idea": return mano(.Idea)
        case "pregunta": return mano(.Pregunta)
        case "pila", "antesDeBloquear", "antesDeGolpes", "finRival": return rapida()
        case "atacar": return Dedo(mesa: Set(e.puedenAtacar.map { .criatura($0) }))
        case "aQuienBloquea": return Dedo(mesa: e.vivas.subtracting(e.bloqueador.map { [.criatura($0)] } ?? []))
        case "bloquear": return Dedo(mesa: e.vivas)
        case "quienHace": return Dedo(mesa: e.vivas.filter { $0.criatura.flatMap(e.p.indice).map { e.p.mesa[$0].de == 0 } ?? false })
        case _ where l.id.hasPrefix("aQuien"): return Dedo(mesa: e.vivas.subtracting((e.borrador?.sujetos ?? []).map { .criatura($0) }))
        case "fin", "escucha": return Dedo(boton: true)
        default: return Dedo()
        }
    }

    static let lugar = Leccion("lugar", magic: "Places are lands: one each turn. Tap one in your hand and say where you’re going.",
        nuevo: "Everything you do costs *maná*, and places give it. You can go to one place each turn. Tap a place in your hand: they have no cost.")
    static let hueco = Leccion("hueco", magic: "Casting is saying it. Fill each gap with the form that agrees. A mistake never costs you the card.",
        nuevo: "To play a card you say its sentence. Fill each gap with the word that fits. If you get it wrong you’re told why, and you never lose the card.")
    static let criatura = Leccion("criatura", magic: "The lit cards are the ones you can pay for. Creatures are creatures: power / toughness, and they have summoning sickness.",
        nuevo: "The lit cards are the ones you can pay for now. Tap an animal or a person: it enters on your side and fights for you. On *2/3*, the 2 is its power (damage dealt) and the 3 is its toughness (damage to destroy it).")
    static let atacar = Leccion("atacar", magic: "Tap creatures to declare attackers. One attack a turn; attackers tap, blocks are the rival’s.",
        nuevo: "This one entered on an earlier turn, so it can attack. Tap it. If unblocked, your rival loses life equal to its power. Attacking taps it, so it can’t block until your next turn.")
    static let fin = Leccion("fin", magic: "Nothing more to do: end the turn.", nuevo: "Nothing more you can do now. End your turn with the button: your rival plays, and on your next turn you untap everything and draw a card.")
    static let escucha = Leccion("escucha", "Your rival speaks too. Tap the sentence for its English, and *Sigue* to see it happen.")
    static let bloquear = Leccion("bloquear", magic: "Blocks: tap your creature, then the attacker. Several can block the same one.",
        nuevo: "You’re being attacked. Tap one of your creatures to put it in the way: they hit each other, and one that takes as much damage as its second number dies. Or tap *No bloqueo* and lose lives instead.")
    static let pila = Leccion("pila", magic: "The stack: answer with a quick card (*Pero antes…*), or tap *Vale* to resolve. Last said happens first. The game stops only when you can act.",
        nuevo: "Before your rival’s sentence comes true, you can interrupt with a quick card (*Pero antes…*)—yours happens first. Or tap *Vale* to let it happen.")
    static let antesDeBloquear = Leccion("antesDeBloquear", magic: "After attackers, before blocks: flash in a blocker or play an instant, or tap *A bloquear*.",
        nuevo: "An attack is coming. Before you declare blockers, you can cast an instant or a creature with flash (*destello*) to block. Or tap *A bloquear*.")
    static let antesDeGolpes = Leccion("antesDeGolpes", magic: "After blocks, before damage: play a combat trick or instant, or tap *Nada* for damage.",
        nuevo: "Before the blows land, you can still say something quick to change how the fight ends. If you’d rather keep it, tap *Nada*.")
    static let finRival = Leccion("finRival", magic: "Your rival’s end step: flash in a creature or play an instant with open mana, or tap *Mi turno*.",
        nuevo: "Your rival’s turn is ending. With *maná* left over, you can still say something quick before your turn begins, or tap *Mi turno*.")
    static let aQuienBloquea = Leccion("aQuienBloquea", magic: "Now the attacker it blocks.", nuevo: "Now tap the attacker it should stop, on your rival’s side.")
    static let masAtacantes = Leccion("masAtacantes", magic: "Tap more creatures to send them too, or say it.", nuevo: "Tap more of your creatures to send them along, or finish the sentence to attack.")
    /// Whom a card falls on, and where to find them.
    private static func blancos(_ f: Ficha) -> String {
        switch f.objetivo {
        case .rival: "one of your rival’s creatures, at the top"
        case .mia: "one of your own creatures, at the bottom"
        case .cualquiera: "any creature, or your rival’s lives"
        default: "any creature, yours or your rival’s"
        }
    }
    static func quien(_ f: Ficha) -> Leccion {
        let v = "*\(f.carta.titulo)*, “\(f.carta.en)”"
        return Leccion("quienHace", magic: "\(v): first the creature of yours that does it.", nuevo: "\(v): somebody has to do it. Tap one of your own creatures, at the bottom." + (f.objetivo == .rival ? " Next you’ll choose whom it’s done to." : ""))
    }
    static func aQuien(_ f: Ficha) -> Leccion {
        let hiere = f.hace(.golpea) ? " It will take as much damage as your creature’s first number, and yours won’t be hurt." : ""
        return Leccion("aQuien\(f.tipo.rawValue)", magic: "Its target: \(blancos(f)).", nuevo: "Now tap whom it happens to: \(blancos(f)).\(hiere)")
    }
    static func verbo(_ e: Encuentro) -> Leccion {
        let c = e.jugables.filter { e.cat[$0].tipo == .Verbo }.min().map { e.cat[$0] }, n = c.map { "*\($0.carta.titulo)*" } ?? "It"
        let que = c.map { !$0.conSujeto ? "something you do yourself" : $0.objetivo == .rival ? "something one of your creatures does to one of your rival’s" : "something one of your creatures does" } ?? ""
        return Leccion("unVerbo", magic: "\(n) is a verb: a sorcery, \(que). It isn’t an attack, so nobody taps.",
            nuevo: "\(n) is a verb: \(que). It isn’t an attack, so nobody blocks or taps. It resolves once and goes to the graveyard. Tap the card to try it.")
    }
    static let adjetivo = Leccion("adjetivo", magic: "Adjectives with *ser* are auras; with *estar* they’re instants you can cast on the stack too.", nuevo: "An adjective changes a creature. With *es* it’s an aura that stays on it; with *está* it’s an instant you can cast at any time.")
    static let objeto = Leccion("objeto", magic: "Things are artifacts. Equipment stays on the battlefield when its creature dies: Equip 1.", nuevo: "Things are artifacts that help a creature or you. Hold the card to read its rules.")
    static let idea = Leccion("idea", magic: "Ideas are enchantments and sorceries.", nuevo: "Ideas change the whole table, or how a creature feels. Hold the card to read what this one does.")
    static let pregunta = Leccion("pregunta", "A question gets an answer in clues. Understand it, and you get what you asked for.")
    static let leer = Leccion("leer", "Hold any card to read it, in your hand or on the table. Tap its text for the English.")
    static let pequeñas = Leccion("pequeñas", magic: "*Dos*, *siempre* and *si* aren’t in your deck: they’re kickers any sentence can take. They show up beside it when you have the mana.",
        nuevo: "With mana to spare you can say more. When *dos*, *siempre* or *si* appears under a sentence, tap it: it happens twice, or every turn, or waits as a trap.")
    static let memoria = Leccion("memoria", "Want more? The pencil hides the forms and you write the whole sentence. The first one each turn earns a drop of ink: one mana of any color.")

    /// What to tell in a draft.
    func toca(_ s: Sala) -> Leccion? {
        switch s.fase {
        case .sobre: primera([(true, Self.sobre), (s.d.sobre.contains(where: s.toca), Self.conocidas), (s.d.tomas.count > 4, Self.colores)])
        case .mira: primera([(!s.pide, Self.mira)])
        case .reconoce(let n, _): primera([(n == 1, Self.reconoce)])
        case .escribe(let n, let forma): primera([(n == 1, forma == nil ? Self.escribe : Self.forma)])
        case .repaso(let v, _): primera([(!v, Self.repaso)])
        case .mazo: primera([(true, Self.mazo)])
        case .llega: nil
        }
    }
    static let sobre = Leccion("sobre", magic: "A real draft: eight players, three packs of fourteen, and the other seven are after their own colors. Browse freely — cards stay readable until you cast them in a match.",
        nuevo: "This is how you get your cards. Eight players each open a pack, keep one card and pass the rest on. By the end you’ll have forty-two, enough to build your own deck. Tap any card freely to read it.")
    static let mira = Leccion("mira", magic: "Unplayed cards are free to inspect and take. Once you cast one in a match, future drafts will test it.",
        nuevo: "Top right is what it costs. If you’re not sure, take creatures: they win games. Once you’ve played a card in a match, later drafts will test whether you remember it.")
    static let conocidas = Leccion("conocidas", magic: "Plastered cards are words you’ve played in a match. First recognize them, then name them, then inflect them in context.",
        nuevo: "Plastered cards are words you’ve already cast in a match. Recall them to take them fresh — so a word you know is worth more.")
    static let colores = Leccion("colores", magic: "Your colors so far are at the bottom. Tap them to see your cards.",
        nuevo: "At the bottom is how many you have of each color. Each place gives one color of *maná*, so a deck works best with two. Which are your best two?")
    static let reconoce = Leccion("reconoce", "Pick the matching card. Miss once and you get a second try; miss twice and it arrives worn.")
    static let escribe = Leccion("escribe", "Type the word — or tap the mic to speak it. If you miss you get a hint; miss twice and it arrives worn, costing one more until you’ve used it well.")
    static let forma = Leccion("forma", "You know the base word — now write its inflected form in context: plural with article, conjugated verb, or *ser*/*estar* with agreement.")
    static let repaso = Leccion("repaso", "While the pack goes round: quick flashcards on words you’ve played. Your answer only decides when you’ll see it again.")
    static let mazo = Leccion("mazo", magic: "A suggested 23, and lands split by your costs. Swap as you like.",
        nuevo: "We’ve picked your best two colors and twenty-three cards for you, and the places come by themselves. You can play right away, or tap cards to swap them.")
}

/// Where to tap next.
struct Dedo: Equatable { var mesa: Set<Objetivo> = [], carta: Int?, boton = false }
extension EnvironmentValues { @Entry var dedo = Dedo() }

/// A hand that taps on whatever it is laid over.
struct DedoView: View {
    var letra: CGFloat = 30
    @State private var baja = false
    var body: some View {
        Image(systemName: "hand.point.up.left.fill").font(.system(size: letra)).foregroundStyle(Color(pigmento: "yeso"))
            .shadow(color: Color(pigmento: "tinta"), radius: 0, x: 1.5, y: 1.5).shadow(color: .black.opacity(0.7), radius: 4, y: 2)
            .scaleEffect(baja ? 0.86 : 1, anchor: .topLeading).offset(x: baja ? 0 : 7, y: baja ? 0 : 9)
            .onAppear { withAnimation(.easeInOut(duration: 0.55).repeatForever()) { baja = true } }
            .allowsHitTesting(false).accessibilityHidden(true).transition(.opacity)
    }
}

/// The guide's words, on the table. Goes when it is tapped, or when what it says has been done.
struct LeccionView: View {
    let guia: Guia, leccion: Leccion?, k: CGFloat
    var body: some View {
        Group {
            if let l = leccion {
                Button { withAnimation(.snappy) { guia.aprende(l.id) } } label: {
                    HStack(alignment: .center, spacing: 8 * k) {
                        AvisoView(a: guia.texto(l), k: k * 0.95)
                        Image(systemName: "xmark").font(.system(size: 11 * k, weight: .bold)).opacity(0.7)
                    }
                }.buttonStyle(.plain).padding(.horizontal, 12 * k).padding(.vertical, 5 * k).id(l.id).transition(.opacity)
            }
        }
        .onChange(of: leccion?.id) { antes, _ in if let antes { guia.aprende(antes) } }
    }
}
