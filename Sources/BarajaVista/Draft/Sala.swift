import Baraja
import SwiftUI

/// A draft as the player sees it: the pack in front of him, the card he is looking at, and the multi-modal recall checks.
/// Views show it and call it.
@MainActor @Observable final class Sala {
    enum ModoRepaso: Equatable {
        /// Sound on: hear the word with name and picture covered, then turn over.
        case audio
        /// See the Spanish word with picture covered, then turn over.
        case espanol
        /// See the picture with Spanish word covered, then turn over.
        case imagen
    }
    enum Fase: Equatable {
        case sobre
        /// Looking at a card of the pack.
        case mira
        /// Stage 1: recognizing a card by ear (`escuchar == true`) or by its Spanish name (`escuchar == false`).
        case reconoce(intento: Int, escuchar: Bool)
        /// Stage 2 (word production, `forma == nil`) or Stage 3 (living grammar in context, `forma != nil`).
        case escribe(intento: Int, forma: EjercicioForma?)
        /// What came of it, when there is something to say.
        case llega(gastada: Bool)
        /// Turning over words of the pack that is leaving.
        case repaso(vuelta: Bool, modo: ModoRepaso)
        case mazo
    }
    let taller: Taller, cat: Catalogo
    private(set) var d: Draft
    private(set) var fase = Fase.sobre
    private(set) var carta: Carta?
    private(set) var aviso: String?
    /// Four choices for Stage 1 recognition (the target card plus three distractors).
    private(set) var opcionesReconoce: [Carta] = []
    /// Wrong choices already eliminated on the first try of Stage 1.
    private(set) var descartadas: Set<String> = []
    /// The expected Spanish word or inflected form shown on the outcome screen.
    private(set) var ultimaRespuesta: String?
    /// Words still to turn over.
    private(set) var pendientes: [Carta] = []
    /// Words already shown as passing-pack flashcards in this draft (no back-to-back repeats even on a miss).
    private var repasadasEnDraft: Set<String> = []
    /// Words checked in this sitting.
    private(set) var pedidas = 0
    /// How many of them at the first try.
    private(set) var sabidas = 0
    static let porRepaso = 3

    init(_ taller: Taller, nuevo: Bool = false) {
        self.taller = taller; let cat = try! Catalogo(taller.coleccion!.cartas); self.cat = cat
        // A draft whose words are no longer in the set can't go on.
        if !nuevo, let d = taller.diario.draft, d.vocabulario.allSatisfy({ cat.indice[$0] != nil }) { self.d = d } else { d = Draft(cat, taller.medidas, taller.memoria) }
        taller.diario.draft = d
        if d.acabado { fase = .mazo }
    }
    func carta(_ l: String) -> Carta { cat[cat.indice[l]!].carta }

    /// Which draft recall stage a card is due for now, or nil if unplayed or still fresh.
    func etapa(_ l: String) -> Etapa? { taller.memoria.etapa(carta(l)) }
    /// Its word has to be recalled (Stage 1, 2 or 3) before the card can be taken fresh.
    func toca(_ l: String) -> Bool { etapa(l) != nil }
    /// Has never been cast in a match yet: browse and take freely.
    func nueva(_ l: String) -> Bool { !taller.memoria.jugadas.contains(l) }
    var etapaActual: Etapa? { carta.flatMap { etapa($0.lema) } }
    var pide: Bool { etapaActual != nil }

    func abre(_ l: String) {
        let c = carta(l); carta = c; aviso = nil; opcionesReconoce = []; descartadas = []; ultimaRespuesta = nil; fase = .mira
        // Speak on open for fresh cards, Stage 3 (word known), and Stage 1 listening — never Stage 2 (which hides the word).
        if etapa(l) != .palabra { taller.di(c.palabra) }
    }

    func vuelve() { fase = .sobre; carta = nil; aviso = nil; opcionesReconoce = []; descartadas = [] }

    func quiero() {
        guard let c = carta else { return }
        switch etapa(c.lema) {
        case nil:
            toma(gastada: false)
        case .reconoce:
            pedidas += 1
            opcionesReconoce = construyeOpciones(para: c)
            descartadas = []
            aviso = nil
            let escuchar = taller.sonido
            fase = .reconoce(intento: 1, escuchar: escuchar)
            if escuchar { taller.di(c.palabra) }
        case .palabra:
            pedidas += 1
            aviso = nil
            fase = .escribe(intento: 1, forma: nil)
        case .forma:
            pedidas += 1
            aviso = nil
            let ej = c.ejercicioForma(paso: taller.memoria.pasoForma(c.lema))
            fase = .escribe(intento: 1, forma: ej)
        }
    }

    /// Escape hatch during Stage 1 listening if the player can't listen right now.
    func muestraPalabraEnReconoce() {
        if case .reconoce(let n, true) = fase { fase = .reconoce(intento: n, escuchar: false) }
    }

    /// Stage 1 answer: tapping one of the four picture/meaning cards.
    func eligeReconoce(_ elegida: Carta) {
        guard case .reconoce(let n, let escuchar) = fase, let c = carta, !descartadas.contains(elegida.lema) else { return }
        let bien = elegida.lema == c.lema
        taller.anota(Respuesta(carta: c.lema, clase: Respuesta.reconoce, pedida: c.palabra, dada: elegida.palabra, bien: bien, deMemoria: false, intento: n, frase: escuchar ? "audio" : "texto"))
        if bien {
            if n == 1 { sabidas += 1 }
            ultimaRespuesta = c.palabra
            llega(false)
        } else if n == 1 {
            descartadas.insert(elegida.lema)
            aviso = "That’s *\(elegida.palabra)* (“\(elegida.en)”). Try again."
            fase = .reconoce(intento: 2, escuchar: escuchar)
        } else {
            ultimaRespuesta = c.palabra
            llega(true)
        }
    }

    /// Stage 2 (word production) or Stage 3 (living grammar in context) answer.
    func responde(_ s: String) {
        guard case .escribe(let n, let forma) = fase, let c = carta else { return }
        if let forma {
            let pista = forma.juzga(s, carta: c), bien = pista == nil
            taller.anota(Respuesta(carta: c.lema, clase: Respuesta.forma, pedida: forma.respuesta, dada: s, bien: bien, deMemoria: true, intento: n, frase: forma.es))
            if bien { if n == 1 { sabidas += 1 }; ultimaRespuesta = forma.respuesta; llega(false) }
            else if n == 1 { aviso = pista; fase = .escribe(intento: 2, forma: forma) }
            else { ultimaRespuesta = forma.respuesta; llega(true) }
        } else {
            let otras = d.vocabulario.map(carta), r = c.juzga(s, otras: otras)
            taller.anota(Respuesta(carta: c.lema, clase: Respuesta.palabra, pedida: c.palabra, dada: s, bien: r == .bien, deMemoria: true, intento: n, frase: ""))
            if r == .bien { if n == 1 { sabidas += 1 }; ultimaRespuesta = c.palabra; llega(false) }
            else if n == 1 { aviso = c.pista(r, otras: otras); fase = .escribe(intento: 2, forma: nil) }
            else { ultimaRespuesta = c.palabra; llega(true) }
        }
    }

    private func llega(_ gastada: Bool) {
        aviso = nil; opcionesReconoce = []; descartadas = []; fase = .llega(gastada: gastada)
        if let c = carta {
            taller.di(ultimaRespuesta ?? c.palabra)
            if gastada { carta = c.desgastada }
        }
    }

    /// Goes on from what came of the last word.
    func sigue() { if case .llega(let g) = fase { toma(gastada: g) } }

    /// Four cards for Stage 1 recognition: target plus three distractors, preferring the same card type or word class.
    private func construyeOpciones(para c: Carta) -> [Carta] {
        Draft.opcionesReconoce(para: c, cat, semilla: d.semilla &+ UInt64((d.tomas.count + 1) * 97 + c.numero * 13))
    }

    private func toma(gastada: Bool) {
        guard let c = carta else { return }
        let pasan = d.sobre.filter { $0 != c.lema }.map(carta)
        d.toma(c.lema, gastada: gastada, cat, taller.medidas, taller.memoria); taller.diario.draft = d
        if d.acabado { taller.recoge(d) }
        pendientes = Array(pasan.filter { $0.lema != c.lema && !repasadasEnDraft.contains($0.lema) && taller.memoria.repasa($0.lema) }.shuffled().prefix(Self.porRepaso))
        otra()
    }

    /// Cycles flashcard direction across listening (when sound is on), reading, and picture recall.
    private func modoRepaso(_ c: Carta) -> ModoRepaso {
        let k = abs(c.numero + d.tomas.count) % (taller.sonido ? 3 : 2)
        if taller.sonido { return [.audio, .espanol, .imagen][k] }
        return [.espanol, .imagen][k]
    }

    /// The next word to turn over, or the next pack.
    private func otra() {
        carta = pendientes.first
        if let c = carta {
            let modo = modoRepaso(c)
            fase = .repaso(vuelta: false, modo: modo)
            if modo == .audio { taller.di(c.palabra) }
        } else {
            fase = d.acabado ? .mazo : .sobre
        }
    }

    func voltea() {
        if case .repaso(_, let modo) = fase {
            fase = .repaso(vuelta: true, modo: modo)
            if let c = carta { taller.di(c.palabra) }
        }
    }

    func sabia(_ si: Bool) {
        guard let c = carta else { return }
        repasadasEnDraft.insert(c.lema)
        taller.anota(Respuesta(carta: c.lema, clase: Respuesta.repaso, pedida: c.palabra, dada: "", bien: si, deMemoria: false, intento: 1, frase: ""))
        pendientes.removeFirst(); otra()
    }

    func salta() { pendientes = []; otra() }

    // MARK: the deck

    func cambia(_ i: Int) { if d.mazo.remove(i) == nil { d.mazo.insert(i) }; taller.actualizaDraft(d) }
    /// A forty-card deck with fifteen to eighteen places.
    var vale: Bool { (22...25).contains(d.mazo.count) }
    /// How many cards taken so far are of each color, and of none.
    var cuenta: [(mana: Mana?, n: Int)] {
        let cs = d.tomas.map { carta($0.lema).colores.first }
        return (Mana.allCases.map { Optional($0) } + [nil]).map { m in (m, cs.filter { $0 == m }.count) }
    }
    func otro() {
        d = Draft(cat, taller.medidas, taller.memoria); taller.diario.draft = d
        fase = .sobre; carta = nil; aviso = nil; opcionesReconoce = []; descartadas = []; ultimaRespuesta = nil; repasadasEnDraft = []; pedidas = 0; sabidas = 0
    }
    /// What a match may have restored.
    func relee() { if let x = taller.diario.draft { d = x } }
}
