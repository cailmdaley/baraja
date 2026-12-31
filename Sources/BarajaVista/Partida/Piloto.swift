import Baraja
import SwiftUI

/// Plays the player's side the way a hand on the screen would: cards, creatures, chips, forms, one tap at a time.
/// For watching whole matches go by and for finding places where the screen gets stuck.
@MainActor final class Piloto {
    let e: Encuentro
    /// How often it picks a wrong form first.
    var yerra = 0.15
    private(set) var pasos = 0
    /// Called before each step.
    var mira: () -> Void = {}
    private let cabeza = Rival()
    init(_ e: Encuentro) { self.e = e }

    /// Plays until the match ends. False if nothing changes for too long.
    func juega() async -> Bool {
        var quieto = 0, antes = ""
        while e.resultado == nil {
            await e.pausa(0.7)
            mira(); await paso(); pasos += 1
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
        case .principal, .prioridad, .bloquear:
            let a = cabeza.decide(e.p)
            switch a {
            case .ir(let i): e.elige(i)
            case .decir(let f): await di(f)
            case .coger(let o, let c): e.toca(o); await e.pausa(0.4); e.toca(c)
            case .atacar(let ids): for i in ids where !e.atacan.contains(i) { if !e.toca(i) { e.queja("\(i) cannot be sent to attack") }; await e.pausa(0.2) }
            case .bloquear(let b): for x in b { e.toca(x.quien); if e.bloqueador != nil { e.toca(x.a) }; await e.pausa(0.2) }; if b.isEmpty { e.pasa(); return }
            case .pasar, .tinta, .respondePregunta, .control: e.pasa(); if e.ejercicio == nil { return }
            }
            await resuelve(a)
        }
    }
    private func di(_ f: Frase) async {
        guard e.elige(f.carta) else { e.queja("cannot choose \(e.carta(e.mano[f.carta]).lema)"); return }
        if e.ocupado { return }
        let d = e.p.dicha(f, 0)
        if case .dicha(let id) = f.objeto {
            if e.falta == .queDicha { await e.pausa(0.4); e.tocaDicha(id) }
            return
        }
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
        let niveles = Rival.Nivel.allCases
        let e = Encuentro(t, mios: m, nivel: niveles[k % niveles.count], semilla: UInt64(k * 7 + 1), ritmo: 0)
        e.deMemoria = deMemoria && k % 2 == 0
        e.queja = { q.append("match \(k): \($0)") }
        e.empieza()
        if await Piloto(e).juega(), e.resultado?.gana == true { g += 1 }
        e.deja()
    }
    return (g, q)
}

/// Whole drafts and a match with each deck, through the screen's own controls.
@MainActor public func ensayaDraft(_ n: Int) async -> [String] {
    let t = Taller(pinta: false); t.callado = true
    var q: [String] = []
    for k in 0..<n {
        let s = Sala(t, nuevo: true); var pasos = 0
        while s.fase != .mazo, pasos < 2000 { s.paso(); pasos += 1 }
        let otra = Sala(t)
        if s.fase != .mazo || otra.fase != .mazo || t.diario.coleccion.count < 42 { q.append("draft \(k) stuck at \(s.fase)"); continue }
        let e = Encuentro(t, draft: s.d, nivel: .normal, semilla: UInt64(k * 7 + 1), ritmo: 0), rotas = s.d.tomas.filter(\.gastada).count
        e.queja = { q.append("draft \(k): \($0)") }
        e.empieza(); let bien = await Piloto(e).juega(); e.deja()
        s.relee()
        if let l = s.d.tomas.first(where: \.gastada)?.lema {
            let antes = s.d.tomas.filter(\.gastada).count; while let n = t.restaura(l), n > 0 {}; s.relee()
            if s.d.tomas.filter(\.gastada).count != antes - 1 { q.append("draft \(k): \(l) was not restored") }
        }
        print("draft \(k): \(s.d.vocabulario.count) words, \(s.pedidas) asked for, \(rotas) worn, \(s.d.tomas.filter(\.gastada).count) after the match · \(bien ? e.resultado?.gana == true ? "won" : "lost" : "stuck")")
    }
    return q
}

/// The first match, played `n` times from each of several deals: how often it is won, and how long it is.
@MainActor public func ensayaGuiado(_ semillas: ClosedRange<UInt64>, _ n: Int) async {
    let t = Taller(pinta: false); t.callado = true; t.guia.magic = false
    for s in semillas {
        var g = 0, turnos = 0, vistas: [String] = []
        for k in 0..<n {
            let e = Encuentro(guiado: t, semilla: s, ritmo: 0), i = Piloto(e); i.yerra = 0.2; e.deMemoria = false; t.guia.olvida(); t.guia.magic = false
            i.mira = { if let l = t.guia.toca(e) { if k == 0 { vistas.append("\(e.p.turno)\(l.id)") }; t.guia.aprende(l.id) } }
            e.empieza(); _ = await i.juega(); if e.resultado?.gana == true { g += 1 }; turnos += e.p.turno; e.deja()
        }
        print("deal \(s): won \(g) of \(n), \(turnos / n / 2) turns each · \(vistas.joined(separator: " "))")
    }
}

/// A match for trying things out, set up from the environment:
/// BARAJA_SEMILLA and BARAJA_COLORES ("VN") choose the match, BARAJA_MAZO and BARAJA_MAZO_RIVAL its decks ("dónde perro campo campo", repeated to forty), BARAJA_SOLO=1 lets the computer play both sides, BARAJA_RITMO sets its pace.
/// BARAJA_GUIADO=1 is the tutorial's match, BARAJA_GUIA=0…9 a page of its welcome, and BARAJA_MAGIC=0 or 1 who is being taught.
/// BARAJA_TURNO="9 truco" starts it at turn nine, when the player can say something quick (principal, bloquear, truco, responder; hoy, when some creature is under something that lasts the turn); a third word is a card he then picks.
/// BARAJA_DRAFT="9 escribe" shows a draft instead, at its ninth pick and in that phase: sobre, mira, pide, escribe, falla, gastada, repaso, vuelta, mazo.
public struct PartidaDePrueba: View {
    let taller: Taller
    @State private var e: Encuentro?
    public init(_ taller: Taller) {
        self.taller = taller
        let v = ProcessInfo.processInfo.environment
        if let m = v["BARAJA_MAGIC"] { taller.guia.olvida(); taller.guia.magic = m == "1" }
        if v["BARAJA_GUIADO"] != nil { _e = State(initialValue: Encuentro(guiado: taller, ritmo: v["BARAJA_RITMO"].flatMap(Double.init) ?? 1)) } else if let s = v["BARAJA_SEMILLA"].flatMap(UInt64.init) {
            let m = (v["BARAJA_COLORES"] ?? "VN").compactMap { Mana($0) }
            _e = State(initialValue: Encuentro(taller, mios: m, nivel: v["BARAJA_NIVEL"].flatMap(Int.init).flatMap(Rival.Nivel.init) ?? .fácil, semilla: s, ritmo: v["BARAJA_RITMO"].flatMap(Double.init) ?? 1,
                                                  mazos: ["BARAJA_MAZO", "BARAJA_MAZO_RIVAL"].map { v[$0].map { let c = $0.precomposedStringWithCanonicalMapping.split(separator: " ").map(String.init); return (0..<40).map { c[$0 % c.count] } } }))
        }
        if let x = v["BARAJA_TURNO"]?.split(separator: " ").map(String.init) { e?.adelanta(Int(x[0]) ?? 1, x.count > 1 ? x[1] : "principal"); if x.count > 2, let e { Task { try? await Task.sleep(for: .seconds(2)); e.elige(e.mano.firstIndex { e.carta($0).lema == x[2] } ?? e.mano.firstIndex { e.jugables.contains($0) && !e.carta($0).esLugar } ?? 0) } } }
    }
    public var body: some View {
        // A phone's status bar and home bar take their room.
        let teléfono = ProcessInfo.processInfo.environment["BARAJA_VENTANA"] == "393x852"
        Group {
            if let g = ProcessInfo.processInfo.environment["BARAJA_GUIA"], let n = Int(g) {
                BienvenidaView(taller, paso: n, alDraft: {}, sal: {})
            } else if let x = ProcessInfo.processInfo.environment["BARAJA_DRAFT"] {
                DraftView(abre: { Sala(taller, prueba: x) }) {}
            } else if let v = ProcessInfo.processInfo.environment["BARAJA_VISTA"] {
                vistaDePrueba(v)
            } else {
                PartidaView(taller, encuentro: e)
            }
        }.safeAreaPadding(.top, teléfono ? 59 : 0).safeAreaPadding(.bottom, teléfono ? 34 : 0)
            .task { if ProcessInfo.processInfo.environment["BARAJA_SOLO"] == "1", let e { _ = await Piloto(e).juega() } }
    }

    @ViewBuilder private func vistaDePrueba(_ spec: String) -> some View {
        let partes = spec.split(separator: " ").map(String.init)
        let modo = partes.first ?? "mazos"
        switch modo {
        case "mazos":
            MazosView(taller, irAlDraft: {}) {}
        case "editor":
            MazosView(taller, abrir: taller.mazosGuardados.first, irAlDraft: {}) {}
        case "datos":
            let sub = partes.count > 1 ? partes[1] : "resumen"
            let tab: EstadisticasView.Tab = switch sub {
            case "cartas": .cartas
            case "drafts", "draftlog": .drafts
            case "espanol": .lengua
            default: .resumen
            }
            let sem = sub == "draftlog" ? taller.diario.drafts.last?.semilla : nil
            EstadisticasView(taller, tab: tab, draftSemilla: sem) {}
        case "coleccion":
            #if os(macOS)
            Album(taller, soloColeccion: true)
            #else
            Album(taller)
            #endif
        default:
            MazosView(taller, irAlDraft: {}) {}
        }
    }
}

public extension Taller {
    /// Populates a temporary diary with 3 realistic drafts, 2 constructed decks, 10 matches, and multi-stage Spanish history for screenshot previews.
    func siembraDemo() {
        guard let col = coleccion, let cat = try? Catalogo(col.cartas) else { return }
        let base = Date.now.addingTimeInterval(-5 * 86400)
        var mem = Memoria()
        var drafts: [Draft] = []
        for k in 0..<3 {
            let t0 = base.addingTimeInterval(Double(k) * 86400)
            var d = Draft(cat, medidas, mem, semilla: UInt64(101 + k), ahora: t0)
            var p = 0
            while !d.acabado {
                let botPick = d.sugiere(cat, medidas)
                let chosen = (p % 4 == 1 && d.sobre.count > 2) ? d.sobre[1] : botPick
                let gastada = p % 11 == 3
                d.toma(chosen, gastada: gastada, cat, medidas, mem, ahora: t0.addingTimeInterval(Double(p * 20)))
                p += 1
            }
            recoge(d)
            drafts.append(d)
            for l in Set(d.mazo.map { d.tomas[$0].lema }).sorted().prefix(14) {
                let c = cat[cat.indice[l]!].carta
                anota(Respuesta(carta: l, clase: Respuesta.jugada, pedida: c.palabra, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: t0.addingTimeInterval(900)))
                mem.anota(Respuesta(carta: l, clase: Respuesta.jugada, pedida: c.palabra, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: t0.addingTimeInterval(900)))
            }
        }
        // Create 2 saved constructed decks from the player's drafted collection.
        let c1 = MazoGuardado.sugiere(de: diario.coleccion, cat, medidas)
        let m1 = MazoGuardado(nombre: MazoGuardado.nombreSugerido(para: c1, cat), cartas: c1)
        let c2 = MazoGuardado.sugiere(de: diario.coleccion, colores: [.azul, .rojo], cat, medidas)
        let m2 = MazoGuardado(nombre: MazoGuardado.nombreSugerido(para: c2, cat), cartas: c2)
        guardaMazo(m1); guardaMazo(m2)

        // Seed 10 matches linked across the drafts and constructed decks.
        let sim = Simulacion(cat)
        for i in 0..<10 {
            let gana = i % 3 != 1
            let niveles = Rival.Nivel.allCases
            let nivel = niveles[i % niveles.count]
            let cuando = base.addingTimeInterval(Double(i) * 36000 + 3600)
            let deckSpells: [String]
            let colores: [Mana]
            let dSem: UInt64?
            let mId: UUID?
            if i < 6 {
                let d = drafts[i / 2], mio = d.mio(cat)
                deckSpells = mio.cartas; colores = mio.colores; dSem = d.semilla; mId = nil
            } else {
                let m = i % 2 == 0 ? m1 : m2, mio = m.construido(cat, coleccion: diario.coleccion, semilla: UInt64(i + 1))
                deckSpells = mio.cartas; colores = mio.colores; dSem = nil; mId = m.id
            }
            let rivalMazo = sim.mazo(.blanco, .rojo, semilla: UInt64(i + 50)).map { cat[$0].carta.lema }
            let noLugar = deckSpells.filter { let k = $0.hasSuffix("*") ? String($0.dropLast()) : $0; return cat.indice[k].map { Draft.sirve(cat[$0]) } == true }
            let robadas = Array(noLugar.enumerated().filter { ($0.offset + i) % 2 == 0 }.map(\.element).prefix(11))
            let dichas = Array(robadas.prefix(7))
            var r = Resultado(mios: colores, suyos: [.blanco, .rojo], nivel: nivel, gana: gana, turnos: 16 + (i % 7), vida: gana ? 11 : 0, vidaRival: gana ? 0 : 7, como: gana ? "Tu rival se queda sin vida." : "Te quedas sin vida.", mazo: deckSpells, mazoRival: rivalMazo, robadas: robadas, dichas: dichas, draftSemilla: dSem, mazoId: mId)
            r.cuando = cuando
            registraPartida(r)
        }

        // Seed multi-stage Spanish answers across played words.
        let jugadas = Array(memoria.jugadas).sorted()
        for (i, l) in jugadas.enumerated() {
            let c = cat[cat.indice[l]!].carta
            let t1 = Date.now.addingTimeInterval(-Double(3 + i % 5) * 86400)
            let ok1 = i % 5 != 0
            anota(Respuesta(carta: l, clase: Respuesta.reconoce, pedida: c.palabra, dada: ok1 ? c.palabra : "otra", bien: ok1, deMemoria: false, intento: 1, frase: "audio", cuando: t1))
            if i % 3 != 0 {
                let ok2 = i % 4 != 0
                anota(Respuesta(carta: l, clase: Respuesta.palabra, pedida: c.palabra, dada: ok2 ? c.palabra : "mal", bien: ok2, deMemoria: true, intento: 1, frase: "", cuando: t1.addingTimeInterval(43200)))
            }
            if i % 3 == 0 && c.tieneForma {
                let ok3 = i % 6 != 0
                anota(Respuesta(carta: l, clase: Respuesta.forma, pedida: c.lema, dada: ok3 ? c.lema : "mal", bien: ok3, deMemoria: true, intento: 1, frase: c.lema, cuando: Date.now.addingTimeInterval(-3600)))
            }
            anota(Respuesta(carta: l, clase: "artículo", pedida: "la", dada: i % 6 == 0 ? "el" : "la", bien: i % 6 != 0, deMemoria: i % 2 == 0, intento: 1, frase: "Viene \(c.palabra).", cuando: t1))
        }
        recargaDiario()
    }
}

extension Encuentro {
    /// The computer plays both sides at once until turn `n`, or later, when the player is to decide what `modo` asks for.
    func adelanta(_ n: Int, _ modo: String) {
        for _ in 0..<6000 {
            if case .fin = p.espera { return }
            if p.turno >= n, p.decide == 0 {
                let sirve: Bool = switch modo {
                case "hoy": p.mesa.contains { !porHoy($0).isEmpty }
                case "pila", "responder": !p.pila.isEmpty
                case "pila2": p.pila.count >= 2
                case "ataque": p.espera == .prioridad(.ataque) && p.pila.isEmpty
                case "bloqueo", "truco": p.espera == .prioridad(.bloqueo) && p.pila.isEmpty
                case "final": p.espera == .prioridad(.final) && p.pila.isEmpty
                default: "\(p.espera)".hasPrefix(modo)
                }
                if sirve {
                    enPila = [:]
                    for d in p.pila { enPila[d.id] = hablaEnPila(d) }
                    return
                }
            }
            let antes = p
            let a = rival.decide(p)
            let k = p.sucesos.count
            p.haz(a)
            for s in p.sucesos[k...] {
                if case .dice(let d, _) = s {
                    let esNo = cat[d.carta].hace(.contra)
                    let base = Lengua.piezas(d, antes), ps = d.enRespuesta ? Lengua.respuesta(base, esNo: esNo) : base
                    let enBase = Lengua.english(d, antes, tapada: d.si && d.de == 1)
                    enPila[d.id] = Habla(id: d.id, de: d.de, piezas: ps, es: Lengua.une(ps), en: d.enRespuesta ? Lengua.englishRespuesta(enBase, esNo: esNo) : enBase, tapada: d.si && d.de == 1)
                }
            }
            let activas = Set(p.pila.map(\.id))
            enPila = enPila.filter { activas.contains($0.key) }
        }
    }
}

extension Sala {
    /// A new draft brought by the computer to a pick and a phase, for looking at.
    /// `que` can be: sobre, mira, pide, reconoce, reconoce-texto, escribe, forma, falla, gastada, repaso, vuelta, mazo.
    convenience init(_ t: Taller, prueba: String) {
        let x = prueba.split(separator: " ").map(String.init), que = x.count > 1 ? x[1] : "sobre", n = que == "mazo" ? 43 : Int(x[0]) ?? 1
        t.sonido = que != "reconoce-texto"
        self.init(t, nuevo: true)
        // Seed Stage 1, 2, and 3 cards directly in the active pack so screenshots show every recall state reliably.
        if ["sobre", "pide", "reconoce", "reconoce-texto", "escribe", "forma", "falla", "gastada", "repaso", "vuelta"].contains(que), t.memoria.jugadas.isEmpty {
            let antes = Date.now.addingTimeInterval(-90_000), antes2 = Date.now.addingTimeInterval(-250_000)
            let enSobre = d.sobre.map(carta)
            for c in enSobre.prefix(3) {
                t.anota(Respuesta(carta: c.lema, clase: Respuesta.jugada, pedida: c.palabra, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: antes2))
            }
            for c in enSobre.dropFirst(3).prefix(3) {
                t.anota(Respuesta(carta: c.lema, clase: Respuesta.jugada, pedida: c.palabra, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: antes2))
                t.anota(Respuesta(carta: c.lema, clase: Respuesta.reconoce, pedida: c.palabra, dada: c.palabra, bien: true, deMemoria: false, intento: 1, frase: "audio", cuando: antes2))
            }
            for c in enSobre.dropFirst(6).filter(\.tieneForma).prefix(3) {
                t.anota(Respuesta(carta: c.lema, clase: Respuesta.jugada, pedida: c.palabra, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: antes2))
                t.anota(Respuesta(carta: c.lema, clase: Respuesta.reconoce, pedida: c.palabra, dada: c.palabra, bien: true, deMemoria: false, intento: 1, frase: "audio", cuando: antes2))
                t.anota(Respuesta(carta: c.lema, clase: Respuesta.palabra, pedida: c.palabra, dada: c.palabra, bien: true, deMemoria: true, intento: 1, frase: "", cuando: antes))
            }
        }
        while d.tomas.count < n - 1, fase != .mazo { paso() }
        if que == "repaso" || que == "vuelta" {
            var guardas = 0
            while guardas < 120 {
                if case .repaso(false, _) = fase { break }
                paso(repasa: true); guardas += 1
            }
            if que == "vuelta" { voltea() }
            return
        }
        guard ["mira", "pide", "reconoce", "reconoce-texto", "escribe", "forma", "falla", "gastada"].contains(que) else { return }
        let elegida: String = switch que {
        case "mira": d.sobre.first { nueva($0) } ?? d.sobre[0]
        case "reconoce", "reconoce-texto": d.sobre.first { etapa($0) == .reconoce } ?? d.sobre[0]
        case "forma": d.sobre.first { etapa($0) == .forma } ?? d.sobre[0]
        case "escribe", "falla", "gastada": d.sobre.first { etapa($0) == .palabra } ?? d.sobre.first { toca($0) } ?? d.sobre[0]
        default: d.sobre.first { toca($0) } ?? d.sobre[0]
        }
        abre(elegida)
        if ["reconoce", "reconoce-texto", "escribe", "forma", "falla", "gastada"].contains(que) { quiero() }
        if que == "falla" || que == "gastada" {
            if case .escribe = fase { responde("el"); if que == "gastada" { responde("") } }
            else if case .reconoce = fase, let mal = opcionesReconoce.first(where: { $0.lema != carta?.lema }) {
                eligeReconoce(mal)
                if que == "gastada", let mal2 = opcionesReconoce.first(where: { $0.lema != carta?.lema && !descartadas.contains($0.lema) }) { eligeReconoce(mal2) }
            }
        }
    }
    /// One pick, or whatever comes next; every fifth word is missed.
    func paso(repasa: Bool = false) {
        switch fase {
        case .sobre: for l in d.sobre.prefix(3) { abre(l); vuelve() }; abre(d.sugiere(cat, taller.medidas))
        case .mira: quiero()
        case .reconoce:
            if pedidas % 5 == 0, let mal = opcionesReconoce.first(where: { $0.lema != carta?.lema && !descartadas.contains($0.lema) }) { eligeReconoce(mal) }
            else if let c = carta { eligeReconoce(c) }
        case .escribe(_, let forma):
            if pedidas % 5 == 0 { responde("no sé") }
            else if let forma { responde(forma.respuesta) }
            else if let c = carta { responde(c.palabra) }
        case .llega: sigue()
        case .repaso(let v, _): if repasa, !v { return }; if v { sabia(true) } else { voltea() }
        case .mazo: break
        }
    }
}
