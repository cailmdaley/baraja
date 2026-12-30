import Foundation

/// 17Lands-style draft, match, collection, and Spanish-learning analytics computed from the player's diary.
public struct Estadisticas: Sendable {
    /// How many copies of one card the player owns in their collection.
    public struct Posesion: Hashable, Sendable {
        public var sanas: Int = 0
        public var gastadas: Int = 0
        /// Highest restoration progress (0..2) among any worn copies of this card.
        public var usosMax: Int = 0
        public var total: Int { sanas + gastadas }
        public init() {}
    }

    public struct ColeccionResumen: Sendable {
        public var draftables: Int
        public var unicas: Int
        public var copias: Int
        public var gastadas: Int
        public var porCarta: [String: Posesion]
    }

    /// Per-card 17Lands metrics combining personal draft/match logs with 20k-match simulated impact.
    public struct CartaStats: Identifiable, Sendable {
        public var id: String { carta.lema }
        public var carta: Carta
        /// Simulated Improvement When Drawn (percentage points, from `medidas.tsv`).
        public var simIWD: Double?
        /// Distinct packs where this card appeared (a wheeled pack counts once).
        public var vistas: Int
        /// Times the player drafted this card.
        public var tomadas: Int
        /// Times the player included this card in their final draft deck.
        public var enMazoDraft: Int
        /// Times this card arrived worn during draft recall.
        public var gastadasDraft: Int
        /// Average Last Seen At (1.0–14.0; lower means stronger/scarcer).
        public var alsa: Double?
        /// Average Taken At (1.0–14.0; lower means picked earlier).
        public var ata: Double?
        /// Fraction of distinct seen packs where the player picked this card.
        public var tasaToma: Double?
        /// Games Played with at least one copy in the deck.
        public var gp: Int
        public var gpGana: Int
        public var gpWR: Double?
        /// Games In Hand (at least one copy drawn during the match).
        public var gih: Int
        public var gihGana: Int
        public var gihWR: Double?
        /// Games Not Drawn (in deck, never drawn).
        public var gnd: Int
        public var gndGana: Int
        public var gndWR: Double?
        /// Personal Improvement When Drawn: (GIH WR − GND WR) × 100 in percentage points.
        public var iwd: Double?
        /// Matches where the card was drawn and cast at least once.
        public var dichas: Int
        public var tasaUso: Double?
        public var posesion: Posesion
        /// Highest draft recall stage passed (0 = unplayed/cast only, 1 = recognition, 2 = word, 3 = grammar).
        public var progresoMemoria: Int
        public var jugada: Bool
        public var recuerda: Double?
    }

    public struct ParejaStats: Identifiable, Sendable {
        public var id: String { "\(a.letra)\(b.letra)" }
        public var a: Mana, b: Mana
        public var partidas: Int, ganadas: Int
        public var wr: Double? { partidas > 0 ? Double(ganadas) / Double(partidas) : nil }
        public var turnosMedios: Double?
        public var drafts: Int
    }

    public struct ResumenPartidas: Sendable {
        public var total: Int, ganadas: Int
        public var wr: Double? { total > 0 ? Double(ganadas) / Double(total) : nil }
        public var turnosMedios: Double?
        public var porNivel: [(nivel: Rival.Nivel, total: Int, ganadas: Int)]
        /// Positive for a win streak, negative for a loss streak.
        public var racha: Int
        /// Up to the last 20 matches, oldest to newest (`true` = win).
        public var recientes: [Bool]
    }

    public struct PickResumen: Identifiable, Sendable {
        public var id: Int { ronda * Draft.porSobre + vez }
        public var indice: Int
        public var ronda: Int
        public var vez: Int
        public var elegida: String
        public var gastada: Bool
        public var habia: [String]
        /// What the draft bot (`Draft.prefiere`) would have picked here.
        public var sugeridaBot: String
        /// Highest simulated IWD card in the pack.
        public var mejorSim: String
        public var enMazo: Bool
        /// Cards from this pack (picks 1–6) that wheeled back 8 picks later.
        public var rueda: Set<String>
    }

    public struct DraftResumen: Identifiable, Sendable {
        public var id: UInt64 { draft.semilla }
        public var draft: Draft
        public var fecha: Date
        public var colores: [Mana]
        public var gastadas: Int
        public var palabrasNuevas: Int
        public var partidas: Int
        public var ganadas: Int
        /// Fraction of non-trivial picks (pack size > 1) matching `Draft.prefiere`.
        public var acuerdoBot: Double?
        public var picks: [PickResumen]
    }

    public struct DificilPalabra: Identifiable, Sendable {
        public var id: String { carta.lema }
        public var carta: Carta
        public var aciertos: Int, intentos: Int
        public var precision: Double { intentos > 0 ? Double(aciertos) / Double(intentos) : 1 }
        public var recuerda: Double?
    }

    public struct ResumenLengua: Sendable {
        public var draftables: Int
        public var nuevas: Int
        public var etapa1: Int
        public var etapa2: Int
        public var etapa3: Int
        public var seguras: Int
        public var totalRespuestas: Int
        public var precisionGlobal: Double?
        public var precisionPartida: Double?
        public var precisionReconoce: Double?
        public var precisionPalabra: Double?
        public var precisionForma: Double?
        public var tasaDeMemoria: Double?
        public var nivelPistas: Int
        public var nivelViaje: Int
        public var porRepasar: [Carta]
        public var dificiles: [DificilPalabra]
    }

    public let coleccion: ColeccionResumen
    public let cartas: [CartaStats]
    public let porLema: [String: CartaStats]
    public let parejas: [ParejaStats]
    public let partidas: ResumenPartidas
    public let drafts: [DraftResumen]
    public let lengua: ResumenLengua
    private let porMazoId: [UUID: (partidas: Int, ganadas: Int)]

    public init(cat: Catalogo, medidas: [String: Double], coleccion: [Ejemplar], drafts: [Draft], partidas: [Resultado], respuestas: [Respuesta], memoria: Memoria, ahora: Date = .now) {
        let draftables = cat.fichas.filter(Draft.sirve).map(\.carta)
        let draftableSet = Set(draftables.map(\.lema))

        // 1. Player collection inventory.
        var pos: [String: Posesion] = [:]
        var totalCopias = 0, totalGastadas = 0
        for e in coleccion where draftableSet.contains(e.lema) {
            totalCopias += 1
            var p = pos[e.lema] ?? Posesion()
            if e.gastada {
                p.gastadas += 1; totalGastadas += 1
                p.usosMax = max(p.usosMax, e.usos)
            } else {
                p.sanas += 1
            }
            pos[e.lema] = p
        }
        self.coleccion = ColeccionResumen(draftables: draftables.count, unicas: pos.count, copias: totalCopias, gastadas: totalGastadas, porCarta: pos)

        // 2. Match summary & per-card GP / GIH / GND / IWD / cast rate.
        var gp: [String: Int] = [:], gpGana: [String: Int] = [:]
        var gih: [String: Int] = [:], gihGana: [String: Int] = [:]
        var gnd: [String: Int] = [:], gndGana: [String: Int] = [:]
        var dichas: [String: Int] = [:]
        var parCuenta: [String: (a: Mana, b: Mana, n: Int, g: Int, turnos: Int, drafts: Int)] = [:]
        var porNivel: [Rival.Nivel: (n: Int, g: Int)] = [:]
        var mazoCuenta: [UUID: (partidas: Int, ganadas: Int)] = [:]
        var totalGana = 0, totalTurnos = 0

        for r in partidas {
            if r.gana { totalGana += 1 }
            totalTurnos += r.turnos
            var nv = porNivel[r.nivel] ?? (0, 0)
            nv.n += 1; if r.gana { nv.g += 1 }
            porNivel[r.nivel] = nv

            if let mid = r.mazoId {
                var mc = mazoCuenta[mid] ?? (0, 0)
                mc.partidas += 1; if r.gana { mc.ganadas += 1 }
                mazoCuenta[mid] = mc
            }

            if r.mios.count >= 2 {
                let cs = r.mios.prefix(2).sorted { $0.rawValue < $1.rawValue }
                if cs[0] != cs[1] {
                    let key = "\(cs[0].letra)\(cs[1].letra)"
                    var cur = parCuenta[key] ?? (cs[0], cs[1], 0, 0, 0, 0)
                    cur.n += 1; if r.gana { cur.g += 1 }; cur.turnos += r.turnos
                    parCuenta[key] = cur
                }
            }

            let enMazo = Set(r.mazo.map(Self.base)).filter { draftableSet.contains($0) }
            let enMano = Set(r.robadas.map(Self.base))
            let jugadas = Set(r.dichas.map(Self.base))
            for l in enMazo {
                gp[l, default: 0] += 1
                if r.gana { gpGana[l, default: 0] += 1 }
                if enMano.contains(l) {
                    gih[l, default: 0] += 1
                    if r.gana { gihGana[l, default: 0] += 1 }
                    if jugadas.contains(l) { dichas[l, default: 0] += 1 }
                } else {
                    gnd[l, default: 0] += 1
                    if r.gana { gndGana[l, default: 0] += 1 }
                }
            }
        }

        var racha = 0
        if let ultima = partidas.last?.gana {
            for r in partidas.reversed() {
                if r.gana == ultima { racha += ultima ? 1 : -1 } else { break }
            }
        }
        self.partidas = ResumenPartidas(
            total: partidas.count,
            ganadas: totalGana,
            turnosMedios: partidas.isEmpty ? nil : Double(totalTurnos) / Double(partidas.count) / 2.0,
            porNivel: Rival.Nivel.allCases.map { n in let c = porNivel[n] ?? (0, 0); return (n, c.n, c.g) },
            racha: racha,
            recientes: partidas.suffix(20).map(\.gana)
        )

        self.porMazoId = mazoCuenta

        // 3. Draft logs, exact ALSA (with pack-wheel matching), ATA, wheel tracking, and bot agreement.
        var vistas: [String: Int] = [:], sumaLastSeen: [String: Double] = [:]
        var tomadas: [String: Int] = [:], sumaTakenAt: [String: Double] = [:]
        var enMazoDraft: [String: Int] = [:], gastadasDraft: [String: Int] = [:]
        var resDrafts: [DraftResumen] = []

        for d in drafts {
            let mio = d.mio(cat)
            let cs = mio.colores.prefix(2).sorted { $0.rawValue < $1.rawValue }
            if cs.count == 2 {
                let key = "\(cs[0].letra)\(cs[1].letra)"
                var cur = parCuenta[key] ?? (cs[0], cs[1], 0, 0, 0, 0)
                cur.drafts += 1
                parCuenta[key] = cur
            }
            for i in d.mazo where i < d.tomas.count { enMazoDraft[d.tomas[i].lema, default: 0] += 1 }

            // Compute wheel sets per pick and exact ALSA across each round's 8 distinct packs.
            var ruedasPorIndice: [Int: Set<String>] = [:]
            for r in 0..<Draft.rondas {
                let delSobre = d.tomas.enumerated().filter { $0.element.ronda == r }
                for p in 0..<min(Draft.sillas, delSobre.count) {
                    let (idx1, t1) = delSobre[p]
                    let vez1 = Draft.porSobre - t1.habia.count + 1
                    let wheelEntry: (offset: Int, element: Draft.Toma)? = p + Draft.sillas < delSobre.count ? delSobre[p + Draft.sillas] : nil
                    let wheelSet = Set(wheelEntry?.element.habia ?? [])
                    if !wheelSet.isEmpty { ruedasPorIndice[idx1] = wheelSet }
                    let vez2 = wheelEntry.map { Draft.porSobre - $0.element.habia.count + 1 }
                    for l in t1.habia {
                        vistas[l, default: 0] += 1
                        if let v2 = vez2, wheelSet.contains(l) {
                            sumaLastSeen[l, default: 0] += Double(v2)
                        } else {
                            sumaLastSeen[l, default: 0] += Double(vez1)
                        }
                    }
                }
            }

            var picks: [PickResumen] = []
            var noTriviales = 0, acuerdos = 0
            for (idx, t) in d.tomas.enumerated() {
                let vez = Draft.porSobre - t.habia.count + 1
                tomadas[t.lema, default: 0] += 1
                sumaTakenAt[t.lema, default: 0] += Double(vez)
                if t.gastada { gastadasDraft[t.lema, default: 0] += 1 }

                let prev = Array(d.tomas[0..<idx].map(\.lema))
                var z = Azar(s: d.semilla &+ UInt64(1000 + idx))
                let sugerida: String = if !t.habia.isEmpty, t.habia.allSatisfy({ cat.indice[$0] != nil }) {
                    t.habia[Draft.prefiere(t.habia, prev, cat, medidas, &z)]
                } else { t.lema }
                let mejorSim = t.habia.max { (medidas[$0] ?? -99) < (medidas[$1] ?? -99) } ?? t.lema
                if t.habia.count > 1 {
                    noTriviales += 1
                    if t.lema == sugerida { acuerdos += 1 }
                }
                picks.append(PickResumen(
                    indice: idx,
                    ronda: t.ronda,
                    vez: vez,
                    elegida: t.lema,
                    gastada: t.gastada,
                    habia: t.habia,
                    sugeridaBot: sugerida,
                    mejorSim: mejorSim,
                    enMazo: d.mazo.contains(idx),
                    rueda: ruedasPorIndice[idx] ?? []
                ))
            }

            let firmaDraft = Self.firma(mio.cartas, draftableSet)
            let fecha = d.tomas.last?.cuando ?? .distantPast
            let delDraft = partidas.filter { r in
                if let s = r.draftSemilla { return s == d.semilla }
                guard r.mazoId == nil else { return false }
                return Self.firma(r.mazo, draftableSet) == firmaDraft && r.cuando >= fecha.addingTimeInterval(-60)
            }
            resDrafts.append(DraftResumen(
                draft: d,
                fecha: fecha,
                colores: mio.colores,
                gastadas: d.tomas.filter(\.gastada).count,
                palabrasNuevas: d.nuevas.count,
                partidas: delDraft.count,
                ganadas: delDraft.filter(\.gana).count,
                acuerdoBot: noTriviales > 0 ? Double(acuerdos) / Double(noTriviales) : nil,
                picks: picks
            ))
        }
        self.drafts = resDrafts.sorted { $0.fecha > $1.fecha }

        self.parejas = parCuenta.values.map { x in
            ParejaStats(a: x.a, b: x.b, partidas: x.n, ganadas: x.g, turnosMedios: x.n > 0 ? Double(x.turnos) / Double(x.n) / 2.0 : nil, drafts: x.drafts)
        }.sorted {
            if $0.partidas != $1.partidas, ($0.partidas == 0) != ($1.partidas == 0) { return $0.partidas > $1.partidas }
            let w0 = $0.wr ?? -1, w1 = $1.wr ?? -1
            if w0 != w1 { return w0 > w1 }
            return ($0.partidas, $0.drafts, $0.id) > ($1.partidas, $1.drafts, $1.id)
        }

        // 4. Assemble per-card stats.
        var lista: [CartaStats] = []
        var mapa: [String: CartaStats] = [:]
        for c in draftables {
            let l = c.lema
            let v = vistas[l] ?? 0, t = tomadas[l] ?? 0
            let g = gp[l] ?? 0, gg = gpGana[l] ?? 0
            let h = gih[l] ?? 0, hg = gihGana[l] ?? 0
            let nd = gnd[l] ?? 0, ndg = gndGana[l] ?? 0
            let di = dichas[l] ?? 0
            let gpWR = g > 0 ? Double(gg) / Double(g) : nil
            let gihWR = h > 0 ? Double(hg) / Double(h) : nil
            let gndWR = nd > 0 ? Double(ndg) / Double(nd) : nil
            let iwd: Double? = if let a = gihWR, let b = gndWR { (a - b) * 100 } else { nil }
            let row = CartaStats(
                carta: c,
                simIWD: medidas[l],
                vistas: v,
                tomadas: t,
                enMazoDraft: enMazoDraft[l] ?? 0,
                gastadasDraft: gastadasDraft[l] ?? 0,
                alsa: v > 0 ? sumaLastSeen[l]! / Double(v) : nil,
                ata: t > 0 ? sumaTakenAt[l]! / Double(t) : nil,
                tasaToma: v > 0 ? Double(t) / Double(v) : nil,
                gp: g, gpGana: gg, gpWR: gpWR,
                gih: h, gihGana: hg, gihWR: gihWR,
                gnd: nd, gndGana: ndg, gndWR: gndWR,
                iwd: iwd,
                dichas: di, tasaUso: h > 0 ? Double(di) / Double(h) : nil,
                posesion: pos[l] ?? Posesion(),
                progresoMemoria: memoria.progreso(l),
                jugada: memoria.jugadas.contains(l),
                recuerda: memoria.recuerda(l, ahora)
            )
            lista.append(row)
            mapa[l] = row
        }
        self.cartas = lista
        self.porLema = mapa

        // 5. Spanish learning & memory summary (mutually exclusive buckets summing to draftables).
        var nuevas = 0, e1 = 0, e2 = 0, e3 = 0, seguras = 0
        var repasar: [Carta] = []
        for c in draftables {
            let l = c.lema
            if !memoria.jugadas.contains(l) {
                nuevas += 1
            } else {
                let p = memoria.progreso(l)
                let tope = c.tieneForma ? 3 : 2
                let rec = memoria.palabras[l + "/reto"] ?? memoria.palabras[l]
                if p >= tope, let rec, rec.estabilidad >= 4 && rec.recuerda(ahora) >= 0.85 {
                    seguras += 1
                } else if p == 0 {
                    e1 += 1
                } else if p == 1 || !c.tieneForma {
                    e2 += 1
                } else {
                    e3 += 1
                }
                if memoria.toca(l, ahora) { repasar.append(c) }
            }
        }
        repasar.sort { (memoria.recuerda($0.lema, ahora) ?? -1) < (memoria.recuerda($1.lema, ahora) ?? -1) }

        let reales = respuestas.filter {
            $0.intento == 1 && $0.clase != Respuesta.presentada && $0.clase != Respuesta.jugada && $0.clase != Memoria.viaje
        }
        func tasa(_ xs: [Respuesta]) -> Double? { xs.isEmpty ? nil : Double(xs.filter(\.bien).count) / Double(xs.count) }
        let partidaR = reales.filter { ![Respuesta.reconoce, Respuesta.palabra, Respuesta.forma, Respuesta.repaso].contains($0.clase) }
        let recR = reales.filter { $0.clase == Respuesta.reconoce }
        let palR = reales.filter { $0.clase == Respuesta.palabra }
        let forR = reales.filter { $0.clase == Respuesta.forma }
        let deMem = partidaR.filter(\.deMemoria).count

        var fallosPorCarta: [String: (ok: Int, tot: Int)] = [:]
        for r in reales where draftableSet.contains(r.carta) {
            var cur = fallosPorCarta[r.carta] ?? (0, 0)
            cur.tot += 1; if r.bien { cur.ok += 1 }
            fallosPorCarta[r.carta] = cur
        }
        let dificiles: [DificilPalabra] = draftables.compactMap { c in
            guard let x = fallosPorCarta[c.lema], x.tot > 0 else { return nil }
            let rec = memoria.recuerda(c.lema, ahora)
            guard x.ok < x.tot || (rec ?? 1) < 0.7 else { return nil }
            return DificilPalabra(carta: c, aciertos: x.ok, intentos: x.tot, recuerda: rec)
        }.sorted {
            if $0.precision != $1.precision { return $0.precision < $1.precision }
            return ($0.recuerda ?? 1) < ($1.recuerda ?? 1)
        }

        self.lengua = ResumenLengua(
            draftables: draftables.count,
            nuevas: nuevas,
            etapa1: e1,
            etapa2: e2,
            etapa3: e3,
            seguras: seguras,
            totalRespuestas: reales.count,
            precisionGlobal: tasa(reales),
            precisionPartida: tasa(partidaR),
            precisionReconoce: tasa(recR),
            precisionPalabra: tasa(palR),
            precisionForma: tasa(forR),
            tasaDeMemoria: partidaR.isEmpty ? nil : Double(deMem) / Double(partidaR.count),
            nivelPistas: memoria.nivelDePistas,
            nivelViaje: memoria.nivelDeViaje,
            porRepasar: repasar,
            dificiles: dificiles
        )
    }

    /// Win/loss record for a specific constructed deck (pre-aggregated by `mazoId`).
    public func record(para mazo: MazoGuardado) -> (partidas: Int, ganadas: Int) {
        porMazoId[mazo.id] ?? (0, 0)
    }

    private static func base(_ clave: String) -> String { clave.hasSuffix("*") ? String(clave.dropLast()) : clave }
    private static func firma(_ claves: [String], _ validas: Set<String>) -> [String] {
        claves.map(base).filter { validas.contains($0) }.sorted()
    }
}
