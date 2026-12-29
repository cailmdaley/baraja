import Baraja
import SwiftUI

/// A draft as the player sees it: the pack in front of him, the card he is looking at, the word he has to remember.
/// Views show it and call it.
@MainActor @Observable final class Sala {
    enum Fase: Equatable {
        case sobre
        /// Looking at a card of the pack.
        case mira
        /// Typing its word. `intento` counts from 1.
        case escribe(intento: Int)
        /// What came of it, when there is something to say.
        case llega(gastada: Bool)
        /// Turning over words of the pack that is leaving.
        case repaso(vuelta: Bool)
        case mazo
    }
    let taller: Taller, cat: Catalogo
    private(set) var d: Draft
    private(set) var fase = Fase.sobre
    private(set) var carta: Carta?
    private(set) var aviso: String?
    /// Words still to turn over.
    private(set) var pendientes: [Carta] = []
    /// Words typed in this sitting.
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
    /// Words first opened during this pick: their names stay visible and free to take until the pack is passed.
    private var vistasEnSobre: Set<String> = []
    /// Its word has to be remembered before the card can be taken.
    func toca(_ l: String) -> Bool { taller.memoria.toca(l) && !vistasEnSobre.contains(l) }
    func nueva(_ l: String) -> Bool { !taller.memoria.presentadas.contains(l) && !vistasEnSobre.contains(l) }

    func abre(_ l: String) {
        let c = carta(l); carta = c; aviso = nil; fase = .mira
        // Meeting a word is seeing its name; hearing it comes on top.
        if !toca(l) {
            taller.di(c.palabra)
            if !taller.memoria.presentadas.contains(l) { vistasEnSobre.insert(l) }
        }
    }
    var pide: Bool { carta.map { toca($0.lema) } ?? false }

    func vuelve() { fase = .sobre; carta = nil; aviso = nil }
    func quiero() { if pide { pedidas += 1; fase = .escribe(intento: 1) } else { toma(gastada: false) } }

    func responde(_ s: String) {
        guard case .escribe(let n) = fase, let c = carta else { return }
        let otras = d.vocabulario.map(carta), r = c.juzga(s, otras: otras)
        taller.anota(Respuesta(carta: c.lema, clase: Respuesta.palabra, pedida: c.palabra, dada: s, bien: r == .bien, deMemoria: true, intento: n, frase: ""))
        if r == .bien { if n == 1 { sabidas += 1 }; llega(false) } else if n == 1 { aviso = c.pista(r, otras: otras); fase = .escribe(intento: 2) } else { llega(true) }
    }
    private func llega(_ gastada: Bool) {
        aviso = nil; fase = .llega(gastada: gastada)
        if let c = carta { taller.di(c.palabra); if gastada { carta = c.desgastada } }
    }
    /// Goes on from what came of the last word.
    func sigue() { if case .llega(let g) = fase { toma(gastada: g) } }

    private func toma(gastada: Bool) {
        guard let c = carta else { return }
        for l in vistasEnSobre { taller.presenta(carta(l)) }
        vistasEnSobre.removeAll()
        let pasan = d.sobre.filter { $0 != c.lema }.map(carta)
        d.toma(c.lema, gastada: gastada, cat, taller.medidas, taller.memoria); taller.diario.draft = d
        if d.acabado { taller.recoge(d) }
        pendientes = Array(pasan.filter { $0.lema != c.lema && taller.memoria.repasa($0.lema) }.shuffled().prefix(Self.porRepaso))
        otra()
    }
    /// The next word to turn over, or the next pack.
    private func otra() {
        carta = pendientes.first
        fase = carta != nil ? .repaso(vuelta: false) : d.acabado ? .mazo : .sobre
    }
    func voltea() { fase = .repaso(vuelta: true); if let c = carta { taller.di(c.palabra) } }
    func sabia(_ si: Bool) {
        guard let c = carta else { return }
        taller.anota(Respuesta(carta: c.lema, clase: Respuesta.repaso, pedida: c.palabra, dada: "", bien: si, deMemoria: false, intento: 1, frase: ""))
        pendientes.removeFirst(); otra()
    }
    func salta() { pendientes = []; otra() }

    // MARK: the deck

    func cambia(_ i: Int) { if d.mazo.remove(i) == nil { d.mazo.insert(i) }; taller.diario.draft = d }
    /// A forty-card deck with fifteen to eighteen places.
    var vale: Bool { (22...25).contains(d.mazo.count) }
    /// How many cards taken so far are of each color, and of none.
    var cuenta: [(mana: Mana?, n: Int)] {
        let cs = d.tomas.map { carta($0.lema).colores.first }
        return (Mana.allCases.map { Optional($0) } + [nil]).map { m in (m, cs.filter { $0 == m }.count) }
    }
    func otro() { d = Draft(cat, taller.medidas, taller.memoria); taller.diario.draft = d; fase = .sobre; carta = nil; aviso = nil; vistasEnSobre = []; pedidas = 0; sabidas = 0 }
    /// What a match may have restored.
    func relee() { if let x = taller.diario.draft { d = x } }
}
