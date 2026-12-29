import Baraja
import SwiftUI

/// Plays the player's side the way a hand on the screen would: cards, creatures, chips, forms, one tap at a time.
/// For watching whole matches go by and for finding places where the screen gets stuck.
@MainActor final class Piloto {
    let e: Encuentro
    /// How often it picks a wrong form first.
    var yerra = 0.15
    private(set) var pasos = 0
    private let cabeza = Rival()
    init(_ e: Encuentro) { self.e = e }

    /// Plays until the match ends. False if nothing changes for too long.
    func juega() async -> Bool {
        var quieto = 0, antes = ""
        while e.resultado == nil {
            await e.pausa(0.7)
            await paso(); pasos += 1
            let ahora = "\(e.p.sucesos.count) \(e.p.turno) \(e.modo) \(e.habla?.id ?? 0) \(e.ejercicio?.hechos.count ?? -1) \(e.ejercicio?.fallos.count ?? 0)"
            quieto = ahora == antes ? quieto + 1 : 0; antes = ahora
            if quieto > 400 { e.queja("stuck at \(ahora), waiting for \(e.p.espera), decides \(e.p.decide), draft \(String(describing: e.borrador?.carta)), missing \(String(describing: e.falta))"); return false }
        }
        return true
    }
    private func paso() async {
        switch e.modo {
        case .escucha: await e.pausa(0.8); e.sigue()
        case .pregunta: if let q = e.pregunta { if q.elegida == nil { await e.pausa(1.5); e.destapa(Double.random(in: 0..<1) < yerra ? q.acertijo.casillas.indices.filter { q.acertijo.casillas[$0].posible }.randomElement()! : q.acertijo.buena) } else { await e.pausa(1); e.sigue() } }
        case .nada, .fin: break
        case .principal, .truco, .bloquear, .responder:
            let a = cabeza.decide(e.p)
            switch a {
            case .ir(let i): e.elige(i)
            case .decir(let f):
                guard e.modo != .responder else { e.elige(f.carta); return }
                await di(f)
            case .coger(let o, let c): e.toca(o); await e.pausa(0.4); e.toca(c)
            case .atacar(let ids): for i in ids where !e.atacan.contains(i) { if !e.toca(i) { e.queja("\(i) cannot be sent to attack") }; await e.pausa(0.2) }
            case .bloquear(let b): for x in b { e.toca(x.quien); if e.bloqueador != nil { e.toca(x.a) }; await e.pausa(0.2) }; if b.isEmpty { e.pasa(); return }
            case .pasar, .tinta: e.pasa(); if e.ejercicio == nil { return }
            }
            await resuelve(a)
        }
    }
    private func di(_ f: Frase) async {
        guard e.elige(f.carta) else { e.queja("cannot choose \(e.carta(e.mano[f.carta]).lema)"); return }
        let d = e.p.dicha(f, 0)
        if e.cat[d.carta].tipo == .Pregunta { await e.pausa(0.6); if e.falta == .que, let c = e.buscables.randomElement() { e.busca(c) }; return }
        for s in f.sujetos where e.borrador?.sujetos.contains(s) == false { await e.pausa(0.4); e.toca(s) }
        if f.objeto != .nada, e.borrador?.objeto != f.objeto { await e.pausa(0.4); if case .criatura(let id) = f.objeto { e.toca(id) } else { e.tocaRival() } }
        for g in [Gramatica.dos, .siempre, .si] where f.gramatica == g { await e.pausa(0.3); e.toca(.gramatica(g)) }
        for a in d.adjetivos { await e.pausa(0.3); e.toca(.adjetivo(a)) }
        guard case .decir(let g)? = e.ejercicio?.accion, Set(g.sujetos) == Set(f.sujetos), g.objeto == f.objeto, g.gramatica == f.gramatica, g.adjetivos.count == f.adjetivos.count else {
            e.queja("wanted «\(Lengua.frase(d, e.p))», got \(e.ejercicio.map { Lengua.une($0.piezas) } ?? "nothing")"); e.suelta(); e.pasa(); return
        }
    }
    private func resuelve(_ a: Accion) async {
        var vueltas = 0
        while let x = e.ejercicio, !e.ocupado {
            vueltas += 1; if vueltas > 60 { e.queja("sentence without end: \(Lengua.une(x.piezas))"); return }
            await e.pausa(0.6)
            if x.escrito { e.escribe(Double.random(in: 0..<1) < yerra ? "no sé" : Lengua.une(x.piezas)); continue }
            guard let i = x.actual else { e.dilo(); return }
            let q = x.piezas[i], malas = q.opciones.filter { $0 != q.texto && !(x.fallos[i]?.contains($0) ?? false) }
            if Double.random(in: 0..<1) < yerra, let m = malas.randomElement() { e.responde(m); if e.aviso?.isEmpty ?? true, e.ejercicio?.actual == i { e.queja("no comment on \(m) for \(q.texto)") }; await e.pausa(1.6) } else { e.responde(q.texto) }
        }
    }
}

/// Whole matches between the pilot and the rival with nobody watching; what went wrong, if anything.
@MainActor public func ensaya(_ n: Int, deMemoria: Bool = false) async -> (ganadas: Int, quejas: [String]) {
    let t = Taller(pinta: false); t.callado = true
    var g = 0; var q: [String] = []
    for k in 0..<n {
        let m = [Mana(rawValue: k % 5)!, Mana(rawValue: (k + 1 + k / 5 % 4) % 5)!]
        let e = Encuentro(t, mios: m, nivel: Rival.Nivel(rawValue: k % 3)!, semilla: UInt64(k * 7 + 1), ritmo: 0)
        e.deMemoria = deMemoria && k % 2 == 0
        e.queja = { q.append("match \(k): \($0)") }
        e.empieza()
        if await Piloto(e).juega(), e.resultado?.gana == true { g += 1 }
        e.deja()
    }
    return (g, q)
}

/// A match for trying things out, set up from the environment:
/// BARAJA_SEMILLA and BARAJA_COLORES ("VN") choose the match, BARAJA_MAZO and BARAJA_MAZO_RIVAL its decks ("dónde perro campo campo", repeated to forty), BARAJA_SOLO=1 lets the computer play both sides, BARAJA_RITMO sets its pace.
public struct PartidaDePrueba: View {
    let taller: Taller
    @State private var e: Encuentro?
    public init(_ taller: Taller) {
        self.taller = taller
        let v = ProcessInfo.processInfo.environment
        if let s = v["BARAJA_SEMILLA"].flatMap(UInt64.init) {
            let m = (v["BARAJA_COLORES"] ?? "VN").compactMap { Mana($0) }
            _e = State(initialValue: Encuentro(taller, mios: m, nivel: v["BARAJA_NIVEL"].flatMap(Int.init).flatMap(Rival.Nivel.init) ?? .fácil, semilla: s, ritmo: v["BARAJA_RITMO"].flatMap(Double.init) ?? 1,
                                                  mazos: ["BARAJA_MAZO", "BARAJA_MAZO_RIVAL"].map { v[$0].map { let c = $0.precomposedStringWithCanonicalMapping.split(separator: " ").map(String.init); return (0..<40).map { c[$0 % c.count] } } }))
        }
    }
    public var body: some View {
        // A phone's status bar and home bar take their room.
        let teléfono = ProcessInfo.processInfo.environment["BARAJA_VENTANA"] == "393x852"
        PartidaView(taller, encuentro: e).safeAreaPadding(.top, teléfono ? 59 : 0).safeAreaPadding(.bottom, teléfono ? 34 : 0)
            .task { if ProcessInfo.processInfo.environment["BARAJA_SOLO"] == "1", let e { _ = await Piloto(e).juega() } }
    }
}
