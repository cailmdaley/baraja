import Baraja
import SwiftUI

/// 17Lands-style draft, match, collection, and Spanish-learning analytics.
public struct EstadisticasView: View {
    public enum Tab: String, CaseIterable, Identifiable {
        case resumen = "Resumen"
        case cartas = "Cartas"
        case drafts = "Drafts"
        case lengua = "Español"
        public var id: String { rawValue }
    }
    enum Alcance: String, CaseIterable { case todas = "Todas", jugadas = "Jugadas", coleccion = "Colección" }
    enum Columna: String { case sim, gihWR, iwd, alsa, ata, gp }

    let taller: Taller, sal: () -> Void
    @State private var tab: Tab
    @State private var alcance = Alcance.todas
    @State private var filtroColores: Set<Mana> = []
    @State private var filtroSinColor = false
    @State private var filtroRareza: Rareza?
    @State private var orden = Columna.sim
    @State private var ascendente = false
    @State private var fichaCarta: Estadisticas.CartaStats?
    @State private var draftAbierto: UInt64?
    @State private var leeCarta: Carta?
    @AppStorage("glosa") private var glosa = true

    public init(_ taller: Taller, tab: Tab = .resumen, draftSemilla: UInt64? = nil, sal: @escaping () -> Void) {
        self.taller = taller; self.sal = sal
        _tab = State(initialValue: tab)
        _draftAbierto = State(initialValue: draftSemilla)
    }

    public var body: some View {
        let _ = taller.versionDiario
        let stats = taller.estadisticas()
        GeometryReader { g in
            let ancho = g.size.width >= 640
            let k = max(0.85, min(1.25, min(g.size.width / 393, g.size.height / 740)))
            VStack(spacing: 0) {
                barra(k)
                selectorTab(k)
                Group {
                    switch tab {
                    case .resumen: vistaResumen(stats, ancho: ancho, k: k)
                    case .cartas: vistaCartas(stats, ancho: ancho, k: k)
                    case .drafts: vistaDrafts(stats, k: k)
                    case .lengua: vistaLengua(stats, ancho: ancho, k: k)
                    }
                }
            }
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa.ignoresSafeArea()).environment(\.colorScheme, .dark)
        .sheet(item: $fichaCarta) { s in FichaCartaStatsView(stats: s, taller: taller) }
        .overlay { if let c = leeCarta { LecturaView(c: c, taller: taller) { withAnimation(.snappy) { leeCarta = nil } } } }
    }

    private func barra(_ k: CGFloat) -> some View {
        HStack(spacing: 10 * k) {
            Button(action: sal) { Image(systemName: "chevron.left").font(.system(size: 16 * k, weight: .bold)).frame(width: 44 * k, height: 38 * k) }
                .buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Las cartas")
            Spacer(minLength: 0)
            Rotulo(es: "Estadísticas", en: "17Lands-style stats & Spanish record", glosa: glosa, letra: 21 * k)
            Spacer(minLength: 0)
            Color.clear.frame(width: 44 * k, height: 38 * k)
        }
        .padding(.horizontal, 12 * k).padding(.vertical, 6 * k)
        #if os(macOS)
        .padding(.top, 24)
        #endif
    }

    private func selectorTab(_ k: CGFloat) -> some View {
        HStack(spacing: 6) {
            ForEach(Tab.allCases) { t in
                Button { withAnimation(.snappy) { tab = t } } label: {
                    Text(t.rawValue).font(Letra.titulo(15 * k)).lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).padding(.vertical, 8 * k)
                        .foregroundStyle(Color(pigmento: tab == t ? "blanco" : "yeso").opacity(tab == t ? 1 : 0.72))
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color(pigmento: tab == t ? "rojo" : "piedra").opacity(tab == t ? 0.95 : 0.22)))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: tab == t ? "amarillo" : "tinta").opacity(tab == t ? 0.7 : 0.5), lineWidth: 1.4))
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12 * k).padding(.bottom, 8 * k).frame(maxWidth: 780)
    }

    // MARK: Tab 1 — Overview & Color Pairs

    private func vistaResumen(_ s: Estadisticas, ancho: Bool, k: CGFloat) -> some View {
        let p = s.partidas, c = s.coleccion, l = s.lengua
        let acuerdos = s.drafts.compactMap(\.acuerdoBot)
        let acuerdoMedio = acuerdos.isEmpty ? nil : acuerdos.reduce(0, +) / Double(acuerdos.count)

        return ScrollView {
            VStack(spacing: 14 * k) {
                let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: ancho ? 4 : 2)
                LazyVGrid(columns: cols, spacing: 10) {
                    kpi("Partidas", p.total > 0 ? "\(p.ganadas)–\(p.total - p.ganadas)" : "—",
                        p.wr.map { "\(Self.pct($0)) WR" + (p.racha != 0 ? " · \(p.racha > 0 ? "+\(p.racha)" : "\(p.racha)")" : "") } ?? "No matches yet",
                        tono: p.wr.map { $0 >= 0.55 ? "verde" : $0 < 0.45 ? "rojo" : "amarillo" } ?? "piedra", k: k)
                    kpi("Drafts", "\(s.drafts.count)",
                        acuerdoMedio.map { "\(Self.pct($0)) with bot" } ?? "Finish a draft to log picks",
                        tono: "azul", k: k)
                    kpi("Colección", "\(c.unicas)/\(c.draftables)",
                        "\(c.copias) copies" + (c.gastadas > 0 ? " · \(c.gastadas) worn" : ""),
                        tono: "amarillo", k: k)
                    kpi("Español", "\(l.draftables - l.nuevas)/\(l.draftables)",
                        l.precisionGlobal.map { "\(Self.pct($0)) accuracy" } ?? "Cast words in matches",
                        tono: "verde", k: k)
                }

                if p.total > 0 {
                    VStack(alignment: .leading, spacing: 10 * k) {
                        HStack {
                            Text("Últimas partidas").font(Letra.titulo(18 * k))
                            Spacer()
                            if let tm = p.turnosMedios { Text("\(String(format: "%.1f", tm)) turnos/partida").font(Letra.cursiva(13.5 * k)).opacity(0.75) }
                        }
                        HStack(spacing: 4) {
                            ForEach(Array(p.recientes.enumerated()), id: \.offset) { _, g in
                                Text(g ? "G" : "P").font(Letra.titulo(11.5))
                                    .frame(maxWidth: .infinity).frame(height: 24)
                                    .background(RoundedRectangle(cornerRadius: 4).fill(Color(pigmento: g ? "verde" : "rojo").opacity(0.9)))
                            }
                        }
                        HStack(spacing: 8 * k) {
                            ForEach(p.porNivel, id: \.nivel) { x in
                                VStack(spacing: 2) {
                                    Text(x.nivel.nombre).font(Letra.titulo(13.5 * k))
                                    Text(x.total > 0 ? "\(x.ganadas)–\(x.total - x.ganadas) · \(Self.pct(Double(x.ganadas) / Double(x.total)))" : "—")
                                        .font(Letra.texto(12.5 * k)).monospacedDigit().opacity(x.total > 0 ? 0.9 : 0.45)
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(0.25)))
                            }
                        }
                    }.tarjeta(k)
                }

                VStack(alignment: .leading, spacing: 10 * k) {
                    encabezadoSeccion("Parejas de colores", "17Lands color-pair win rates", k)
                    if s.parejas.isEmpty {
                        Text("Play a match or finish a draft to compare color pairs.").font(Letra.cursiva(14.5 * k)).opacity(0.7).padding(.vertical, 6)
                    } else {
                        ForEach(s.parejas) { par in
                            HStack(spacing: 10 * k) {
                                HStack(spacing: -4) { SimboloView(par.a, 24 * k); SimboloView(par.b, 24 * k) }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(par.a.mundo) + \(par.b.mundo)").font(Letra.titulo(15 * k)).lineLimit(1)
                                    GeometryReader { bg in
                                        ZStack(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 3).fill(Color.black.opacity(0.35))
                                            if let wr = par.wr {
                                                RoundedRectangle(cornerRadius: 3)
                                                    .fill(Color(pigmento: wr >= 0.55 ? "verde" : wr < 0.48 ? "rojo" : "amarillo"))
                                                    .frame(width: max(4, bg.size.width * CGFloat(wr)))
                                            }
                                        }
                                    }.frame(height: 6)
                                }
                                Spacer(minLength: 4)
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(Self.pct(par.wr)).font(Letra.titulo(15.5 * k)).monospacedDigit()
                                        .foregroundStyle(Color(pigmento: par.wr.map { $0 >= 0.55 ? "verde" : $0 < 0.48 ? "rojo" : "amarillo" } ?? "blanco"))
                                    Text(par.partidas > 0 ? "\(par.ganadas)–\(par.partidas - par.ganadas)" + (par.drafts > 0 ? " · \(par.drafts)d" : "") : "\(par.drafts) draft\(par.drafts == 1 ? "" : "s")")
                                        .font(Letra.texto(12 * k)).monospacedDigit().opacity(0.7)
                                }
                            }
                            if par.id != s.parejas.last?.id { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1) }
                        }
                    }
                }.tarjeta(k)
            }
            .padding(.horizontal, 12 * k).padding(.bottom, 22 * k).frame(maxWidth: 880).frame(maxWidth: .infinity)
        }
    }

    private func kpi(_ titulo: String, _ valor: String, _ sub: String, tono: String, k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titulo).font(Letra.cursiva(13.5 * k)).opacity(0.75)
            Text(valor).font(Letra.titulo(26 * k)).monospacedDigit().foregroundStyle(Color(pigmento: tono == "piedra" ? "blanco" : tono))
            Text(sub).font(Letra.texto(12 * k)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12 * k)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.28)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(pigmento: tono).opacity(0.45), lineWidth: 1.4))
    }

    // MARK: Tab 2 — 17Lands Card Ratings Table

    private func filtradas(_ s: Estadisticas) -> [Estadisticas.CartaStats] {
        let base = s.cartas.filter { x in
            switch alcance {
            case .todas: break
            case .jugadas: guard x.gp > 0 || x.vistas > 0 else { return false }
            case .coleccion: guard x.posesion.total > 0 else { return false }
            }
            if !filtroColores.isEmpty || filtroSinColor {
                let cs = x.carta.colores
                let casa = cs.isEmpty ? filtroSinColor : cs.contains { filtroColores.contains($0) }
                if !casa { return false }
            }
            if let r = filtroRareza, x.carta.rareza != r { return false }
            return true
        }
        func clave(_ x: Estadisticas.CartaStats) -> Double? {
            switch orden {
            case .sim: x.simIWD
            case .gihWR: x.gihWR
            case .iwd: x.iwd
            case .alsa: x.alsa
            case .ata: x.ata
            case .gp: x.gp > 0 ? Double(x.gp) : nil
            }
        }
        return base.sorted { a, b in
            switch (clave(a), clave(b)) {
            case (nil, nil): return (a.simIWD ?? -99) > (b.simIWD ?? -99)
            case (nil, _): return false
            case (_, nil): return true
            case let (va?, vb?) where va != vb: return ascendente ? va < vb : va > vb
            default: return a.carta.lema < b.carta.lema
            }
        }
    }

    private func tocaColumna(_ c: Columna) {
        withAnimation(.snappy) {
            if orden == c { ascendente.toggle() }
            else { orden = c; ascendente = (c == .alsa || c == .ata) }
        }
    }

    private func vistaCartas(_ s: Estadisticas, ancho: Bool, k: CGFloat) -> some View {
        let filas = filtradas(s)
        return VStack(spacing: 6) {
            // Scope + color + rarity filters.
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Alcance.allCases, id: \.self) { a in
                        Button { withAnimation(.snappy) { alcance = a } } label: {
                            Text(a.rawValue).font(Letra.titulo(13 * k)).padding(.horizontal, 10).padding(.vertical, 5)
                                .foregroundStyle(Color(pigmento: alcance == a ? "tinta" : "blanco"))
                                .background(Capsule().fill(Color(pigmento: alcance == a ? "amarillo" : "piedra").opacity(alcance == a ? 1 : 0.28)))
                        }.buttonStyle(.plain)
                    }
                    Spacer(minLength: 4)
                    Text("\(filas.count) cartas").font(Letra.cursiva(13 * k)).opacity(0.65)
                }
                HStack(spacing: 5) {
                    ForEach(Mana.allCases, id: \.self) { m in
                        let on = filtroColores.contains(m)
                        Button { withAnimation(.snappy) { if on { filtroColores.remove(m) } else { filtroColores.insert(m) } } } label: {
                            SimboloView(m, 23 * k).opacity((filtroColores.isEmpty && !filtroSinColor) || on ? 1 : 0.4)
                                .padding(2).background(Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: on ? 2 : 0))
                        }.buttonStyle(.plain)
                    }
                    Button { withAnimation(.snappy) { filtroSinColor.toggle() } } label: {
                        MarcaView(.cosas, 23 * k).opacity((filtroColores.isEmpty && !filtroSinColor) || filtroSinColor ? 1 : 0.4)
                            .padding(2).background(Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: filtroSinColor ? 2 : 0))
                    }.buttonStyle(.plain)
                    Spacer(minLength: 4)
                    ForEach(Rareza.allCases, id: \.self) { r in
                        let on = filtroRareza == r
                        Button { withAnimation(.snappy) { filtroRareza = on ? nil : r } } label: {
                            HStack(spacing: 3) {
                                Rectangle().fill(Marco.rareza(r)).overlay(Rectangle().stroke(Color(pigmento: "tinta"), lineWidth: 1)).frame(width: 8, height: 8).rotationEffect(.degrees(45))
                                Text(["C", "I", "R", "M"][r.rawValue]).font(Letra.titulo(12 * k))
                            }
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .background(Capsule().fill(Color(pigmento: on ? "rojo" : "piedra").opacity(on ? 0.95 : 0.25)))
                        }.buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 12 * k).frame(maxWidth: 960)

            // Column headers.
            HStack(spacing: 4) {
                Text("Carta").font(Letra.titulo(12.5 * k)).opacity(0.75).frame(maxWidth: .infinity, alignment: .leading)
                if ancho {
                    encabezado("GP", .gp, 42, k)
                    Text("GP WR").font(Letra.titulo(12 * k)).opacity(0.65).frame(width: 52, alignment: .trailing)
                }
                encabezado("Sim", .sim, ancho ? 46 : 42, k)
                encabezado("GIH", .gihWR, ancho ? 48 : 44, k)
                encabezado("IWD", .iwd, ancho ? 46 : 42, k)
                encabezado("ALSA", .alsa, ancho ? 42 : 36, k)
                encabezado("ATA", .ata, ancho ? 40 : 34, k)
                if ancho {
                    Text("Uso").font(Letra.titulo(12 * k)).opacity(0.65).frame(width: 44, alignment: .trailing)
                    Text("Col.").font(Letra.titulo(12 * k)).opacity(0.65).frame(width: 38, alignment: .trailing)
                }
            }
            .padding(.horizontal, 12 * k).padding(.vertical, 6).background(Color.black.opacity(0.32)).frame(maxWidth: 960)

            ScrollView {
                LazyVStack(spacing: 0) {
                    if filas.isEmpty {
                        Text("No cards match this filter yet.").font(Letra.cursiva(15 * k)).opacity(0.7).padding(28)
                    } else {
                        ForEach(filas) { x in
                            Button { fichaCarta = x } label: { filaCarta(x, ancho: ancho, k: k) }.buttonStyle(.plain)
                            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
                        }
                    }
                }
                .padding(.bottom, 22).frame(maxWidth: 960).frame(maxWidth: .infinity)
            }
        }
    }

    private func encabezado(_ titulo: String, _ col: Columna, _ w: CGFloat, _ k: CGFloat) -> some View {
        let on = orden == col
        return Button { tocaColumna(col) } label: {
            HStack(spacing: 2) {
                Text(titulo).font(Letra.titulo(12 * k))
                if on { Image(systemName: ascendente ? "chevron.up" : "chevron.down").font(.system(size: 8.5, weight: .bold)) }
            }
            .foregroundStyle(Color(pigmento: on ? "amarillo" : "blanco").opacity(on ? 1 : 0.72))
            .frame(width: w, alignment: .trailing)
        }.buttonStyle(.plain)
    }

    private func filaCarta(_ x: Estadisticas.CartaStats, ancho: Bool, k: CGFloat) -> some View {
        let c = x.carta
        return HStack(spacing: 4) {
            HStack(spacing: 7) {
                Cuadro(c: c, taller: taller).frame(width: 28, height: 22)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color(pigmento: Marco.color(c)), lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(c.titulo).font(Letra.titulo(14.5 * k)).lineLimit(1).minimumScaleFactor(0.75)
                        Rectangle().fill(Marco.rareza(c.rareza)).overlay(Rectangle().stroke(Color(pigmento: "tinta"), lineWidth: 0.8)).frame(width: 6.5, height: 6.5).rotationEffect(.degrees(45))
                    }
                    HStack(spacing: 5) {
                        Text(c.coste.description).font(Letra.texto(11 * k)).opacity(0.65)
                        if x.posesion.total > 0 { Text("×\(x.posesion.total)").font(Letra.texto(11 * k)).foregroundStyle(Color(pigmento: "amarillo")).opacity(0.85) }
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)

            if ancho {
                Text(x.gp > 0 ? "\(x.gp)" : "—").font(Letra.texto(13 * k)).monospacedDigit().opacity(x.gp > 0 ? 0.9 : 0.4).frame(width: 42, alignment: .trailing)
                Text(Self.pct(x.gpWR)).font(Letra.texto(13 * k)).monospacedDigit().opacity(x.gpWR != nil ? 0.9 : 0.4).frame(width: 52, alignment: .trailing)
            }

            Text(Self.pp(x.simIWD)).font(Letra.titulo(13 * k)).monospacedDigit()
                .foregroundStyle(Color(pigmento: x.simIWD.map { $0 >= 6 ? "verde" : $0 < 0 ? "rojo" : "yeso" } ?? "blanco"))
                .opacity(x.simIWD != nil ? 1 : 0.35).frame(width: ancho ? 46 : 42, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 0) {
                Text(Self.pct(x.gihWR)).font(Letra.titulo(13 * k)).monospacedDigit()
                    .foregroundStyle(Color(pigmento: x.gihWR.map { $0 >= 0.58 ? "verde" : $0 < 0.48 ? "rojo" : "amarillo" } ?? "blanco"))
                    .opacity(x.gihWR != nil ? 1 : 0.35)
                if x.gih > 0 { Text("\(x.gih)").font(Letra.texto(9.5)).monospacedDigit().opacity(0.55) }
            }.frame(width: ancho ? 48 : 44, alignment: .trailing)

            Text(Self.pp(x.iwd)).font(Letra.texto(13 * k)).monospacedDigit()
                .foregroundStyle(Color(pigmento: x.iwd.map { $0 >= 3 ? "verde" : $0 <= -3 ? "rojo" : "yeso" } ?? "blanco"))
                .opacity(x.iwd != nil ? 0.95 : 0.35).frame(width: ancho ? 46 : 42, alignment: .trailing)

            Text(Self.dec(x.alsa)).font(Letra.texto(13 * k)).monospacedDigit().opacity(x.alsa != nil ? 0.9 : 0.35).frame(width: ancho ? 42 : 36, alignment: .trailing)
            Text(Self.dec(x.ata)).font(Letra.texto(13 * k)).monospacedDigit().opacity(x.ata != nil ? 0.9 : 0.35).frame(width: ancho ? 40 : 34, alignment: .trailing)

            if ancho {
                Text(Self.pct(x.tasaUso)).font(Letra.texto(13 * k)).monospacedDigit().opacity(x.tasaUso != nil ? 0.85 : 0.35).frame(width: 44, alignment: .trailing)
                Text(x.posesion.total > 0 ? "×\(x.posesion.total)" : "—").font(Letra.texto(13 * k)).monospacedDigit().opacity(x.posesion.total > 0 ? 0.85 : 0.35).frame(width: 38, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12 * k).padding(.vertical, 8).contentShape(Rectangle())
    }

    // MARK: Tab 3 — Pick-by-Pick Draft Log

    @ViewBuilder
    private func vistaDrafts(_ s: Estadisticas, k: CGFloat) -> some View {
        if let id = draftAbierto, let d = s.drafts.first(where: { $0.id == id }) {
            DetalleDraftView(resumen: d, taller: taller, glosa: glosa, k: k, lee: { leeCarta = $0 }) {
                withAnimation(.snappy) { draftAbierto = nil }
            }
        } else {
            ScrollView {
                VStack(spacing: 10 * k) {
                    if s.drafts.isEmpty {
                        VStack(spacing: 10) {
                            Text("Sin drafts todavía").font(Letra.titulo(22 * k))
                            Text("Finish a draft to replay every pick, compare against the bot, and see which cards wheeled.")
                                .font(Letra.cursiva(15 * k)).opacity(0.75).multilineTextAlignment(.center)
                        }.padding(28).frame(maxWidth: .infinity).tarjeta(k)
                    } else {
                        ForEach(s.drafts) { d in
                            Button { withAnimation(.snappy) { draftAbierto = d.id } } label: {
                                HStack(spacing: 10 * k) {
                                    HStack(spacing: -4) { ForEach(d.colores, id: \.self) { SimboloView($0, 26 * k) } }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(d.colores.map(\.mundo).joined(separator: " + ")).font(Letra.titulo(17 * k)).lineLimit(1)
                                        HStack(spacing: 6) {
                                            Text(d.fecha.formatted(date: .abbreviated, time: .shortened))
                                            if let ac = d.acuerdoBot { Text("· \(Self.pct(ac)) bot") }
                                            if d.gastadas > 0 { Text("· \(d.gastadas) gast.").foregroundStyle(Color(pigmento: "amarillo")) }
                                        }.font(Letra.texto(12.5 * k)).opacity(0.75)
                                    }
                                    Spacer(minLength: 4)
                                    if d.partidas > 0 {
                                        Text("\(d.ganadas)–\(d.partidas - d.ganadas)").font(Letra.titulo(15.5 * k)).monospacedDigit()
                                            .padding(.horizontal, 9).padding(.vertical, 4)
                                            .background(Capsule().fill(Color(pigmento: d.ganadas * 2 >= d.partidas ? "verde" : "rojo").opacity(0.85)))
                                    } else {
                                        Text("42 picks").font(Letra.cursiva(13 * k)).opacity(0.6)
                                    }
                                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).opacity(0.55)
                                }
                                .padding(13 * k)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.28)))
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.14), lineWidth: 1.2))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 12 * k).padding(.bottom, 22 * k).frame(maxWidth: 780).frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: Tab 4 — Spanish Mastery & Memory

    private func vistaLengua(_ s: Estadisticas, ancho: Bool, k: CGFloat) -> some View {
        let l = s.lengua
        let tot = max(1, l.draftables)
        let bandas: [(String, Int, String)] = [
            ("Seguras", l.seguras, "verde"),
            ("Etapa 3 · Forma", l.etapa3, "amarillo"),
            ("Etapa 2 · Palabra", l.etapa2, "azul"),
            ("Etapa 1 · Reconoce", l.etapa1, "rojo"),
            ("Nuevas", l.nuevas, "piedra"),
        ]
        return ScrollView {
            VStack(spacing: 14 * k) {
                VStack(alignment: .leading, spacing: 10 * k) {
                    HStack {
                        Rotulo(es: "Vocabulario en juego", en: "3-stage recall progress across \(l.draftables) words", glosa: glosa, letra: 18 * k)
                        Spacer()
                        Text("\(l.draftables - l.nuevas)/\(l.draftables)").font(Letra.titulo(20 * k)).monospacedDigit()
                    }
                    GeometryReader { g in
                        HStack(spacing: 2) {
                            ForEach(bandas, id: \.0) { b in
                                if b.1 > 0 {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color(pigmento: b.2).opacity(b.2 == "piedra" ? 0.4 : 0.92))
                                        .frame(width: max(4, (g.size.width - 8) * CGFloat(b.1) / CGFloat(tot)))
                                }
                            }
                        }
                    }.frame(height: 12)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], alignment: .leading, spacing: 6) {
                        ForEach(bandas, id: \.0) { b in
                            HStack(spacing: 6) {
                                Circle().fill(Color(pigmento: b.2).opacity(b.2 == "piedra" ? 0.5 : 1)).frame(width: 9, height: 9)
                                Text("\(b.0): \(b.1)").font(Letra.texto(13 * k)).monospacedDigit().opacity(0.88)
                            }
                        }
                    }
                }.tarjeta(k)

                let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: ancho ? 4 : 2)
                LazyVGrid(columns: cols, spacing: 10) {
                    kpi("En partida", Self.pct(l.precisionPartida), l.tasaDeMemoria.map { "\(Self.pct($0)) de memoria" } ?? "Gap-fill & typed", tono: Self.tonoPrecision(l.precisionPartida), k: k)
                    kpi("Reconoce (1)", Self.pct(l.precisionReconoce), "Listening & reading", tono: Self.tonoPrecision(l.precisionReconoce), k: k)
                    kpi("Palabra (2)", Self.pct(l.precisionPalabra), "Picture to Spanish", tono: Self.tonoPrecision(l.precisionPalabra), k: k)
                    kpi("Forma (3)", Self.pct(l.precisionForma), "Plurals, verbs, ser/estar", tono: Self.tonoPrecision(l.precisionForma), k: k)
                }

                HStack(spacing: 10 * k) {
                    VStack(spacing: 2) {
                        Text("Pistas").font(Letra.cursiva(13 * k)).opacity(0.75)
                        Text("Nivel \(l.nivelPistas) / 3").font(Letra.titulo(18 * k))
                    }.frame(maxWidth: .infinity).tarjeta(k)
                    VStack(spacing: 2) {
                        Text("Viajes").font(Letra.cursiva(13 * k)).opacity(0.75)
                        Text("Nivel \(l.nivelViaje) / 4").font(Letra.titulo(18 * k))
                    }.frame(maxWidth: .infinity).tarjeta(k)
                }

                if !l.porRepasar.isEmpty {
                    VStack(alignment: .leading, spacing: 8 * k) {
                        encabezadoSeccion("Por repasar · \(l.porRepasar.count)", "Due in your next draft — tap to hear & read", k)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(l.porRepasar.prefix(16)) { c in
                                    let bg = Marco.color(c)
                                    let claro = ["blanco", "piedra", "amarillo", "yeso"].contains(bg)
                                    Button { taller.di(c.palabra); leeCarta = c } label: {
                                        HStack(spacing: 6) {
                                            Cuadro(c: c, taller: taller).frame(width: 26, height: 20).clipShape(RoundedRectangle(cornerRadius: 4))
                                            Text(c.palabra).font(Letra.titulo(14 * k)).foregroundStyle(Color(pigmento: claro ? "tinta" : "blanco"))
                                        }
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(Capsule().fill(Color(pigmento: bg).opacity(claro ? 0.92 : 0.8)))
                                        .overlay(Capsule().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.5))
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }.tarjeta(k)
                }

                if !l.dificiles.isEmpty {
                    VStack(alignment: .leading, spacing: 8 * k) {
                        encabezadoSeccion("Palabras difíciles", "Lowest accuracy or fading recall", k)
                        ForEach(l.dificiles.prefix(15)) { d in
                            HStack(spacing: 10) {
                                Button { taller.di(d.carta.palabra) } label: {
                                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 13)).frame(width: 30, height: 30)
                                        .background(Circle().fill(Color(pigmento: "rojo").opacity(0.85)))
                                }.buttonStyle(.plain)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(d.carta.palabra).font(Letra.titulo(15.5 * k))
                                    Text(d.carta.en).font(Letra.cursiva(13 * k)).opacity(0.75)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text("\(d.aciertos)/\(d.intentos) · \(Self.pct(d.precision))").font(Letra.titulo(14 * k)).monospacedDigit()
                                        .foregroundStyle(Color(pigmento: d.precision < 0.6 ? "rojo" : "amarillo"))
                                    if let r = d.recuerda { Text("Recuerdo \(Self.pct(r))").font(Letra.texto(11.5 * k)).opacity(0.65) }
                                }
                            }
                            .contentShape(Rectangle()).onTapGesture { leeCarta = d.carta }
                            if d.id != l.dificiles.prefix(15).last?.id { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1) }
                        }
                    }.tarjeta(k)
                }
            }
            .padding(.horizontal, 12 * k).padding(.bottom, 22 * k).frame(maxWidth: 880).frame(maxWidth: .infinity)
        }
    }

    private func encabezadoSeccion(_ es: String, _ en: String, _ k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(es).font(Letra.titulo(18 * k))
            if glosa { Text(en).font(Letra.cursiva(13 * k)).opacity(0.72) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    static func tonoPrecision(_ x: Double?) -> String {
        guard let x else { return "piedra" }
        return x >= 0.75 ? "verde" : x >= 0.5 ? "amarillo" : "rojo"
    }
    static func pct(_ x: Double?) -> String { x.map { "\(Int(($0 * 100).rounded()))%" } ?? "—" }
    static func pp(_ x: Double?) -> String { x.map { "\($0 >= 0 ? "+" : "−")\(String(format: "%.1f", abs($0)))" } ?? "—" }
    static func dec(_ x: Double?) -> String { x.map { String(format: "%.1f", $0) } ?? "—" }
}

private extension View {
    func tarjeta(_ k: CGFloat) -> some View {
        self.padding(14 * k)
            .background(RoundedRectangle(cornerRadius: 11).fill(Color.black.opacity(0.28)))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Color.white.opacity(0.14), lineWidth: 1.2))
    }
}

/// Detailed pick-by-pick 17Lands draft replay with bot comparison and wheel badges.
private struct DetalleDraftView: View {
    let resumen: Estadisticas.DraftResumen, taller: Taller, glosa: Bool, k: CGFloat
    let lee: (Carta) -> Void
    let vuelve: () -> Void
    @State private var ronda = 0
    @State private var pick = 1
    @State private var verMazo = false
    @State private var guardado = false

    private func carta(_ l: String) -> Carta? {
        guard let cat = taller.catalogo, let i = cat.indice[l] else { return nil }
        return cat[i].carta
    }

    private var actual: Estadisticas.PickResumen? {
        resumen.picks.first { $0.ronda == ronda && $0.vez == pick } ?? resumen.picks.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8 * k) {
                Button(action: vuelve) {
                    HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("Drafts").font(Letra.titulo(14 * k)) }
                        .padding(.horizontal, 10).frame(height: 34 * k)
                }.buttonStyle(Tablilla(color: "piedra"))
                HStack(spacing: -4) { ForEach(resumen.colores, id: \.self) { SimboloView($0, 22 * k) } }
                if resumen.partidas > 0 {
                    Text("\(resumen.ganadas)–\(resumen.partidas - resumen.ganadas)").font(Letra.titulo(14 * k)).padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Color(pigmento: resumen.ganadas * 2 >= resumen.partidas ? "verde" : "rojo")))
                }
                Spacer(minLength: 4)
                Button {
                    if taller.guardaDraftComoMazo(resumen.draft) != nil { withAnimation(.snappy) { guardado = true } }
                } label: {
                    Text(guardado ? "Guardado" : "Guardar mazo").font(Letra.titulo(13 * k)).padding(.horizontal, 10).frame(height: 34 * k)
                }.buttonStyle(Tablilla(color: guardado ? "verde" : "azul")).disabled(guardado)
            }
            .padding(.horizontal, 12 * k).padding(.bottom, 8).frame(maxWidth: 880)

            HStack(spacing: 6) {
                Button { withAnimation(.snappy) { verMazo = false } } label: {
                    Text("Picks (42)").font(Letra.titulo(14 * k)).frame(maxWidth: .infinity).padding(.vertical, 6)
                        .foregroundStyle(Color(pigmento: !verMazo ? "tinta" : "blanco"))
                        .background(Capsule().fill(Color(pigmento: !verMazo ? "amarillo" : "piedra").opacity(!verMazo ? 1 : 0.25)))
                }.buttonStyle(.plain)
                Button { withAnimation(.snappy) { verMazo = true } } label: {
                    Text("Mazo (\(resumen.draft.mazo.count))").font(Letra.titulo(14 * k)).frame(maxWidth: .infinity).padding(.vertical, 6)
                        .foregroundStyle(Color(pigmento: verMazo ? "tinta" : "blanco"))
                        .background(Capsule().fill(Color(pigmento: verMazo ? "amarillo" : "piedra").opacity(verMazo ? 1 : 0.25)))
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 12 * k).padding(.bottom, 8).frame(maxWidth: 440)

            if verMazo {
                vistaMazoDraft
            } else {
                vistaPicks
            }
        }
    }

    private var vistaPicks: some View {
        ScrollView {
            VStack(spacing: 10 * k) {
                // Pack selector (Sobre 1 / 2 / 3) + prev/next buttons.
                HStack(spacing: 6) {
                    ForEach(0..<Draft.rondas, id: \.self) { r in
                        Button { withAnimation(.snappy) { ronda = r; pick = 1 } } label: {
                            Text("Sobre \(r + 1)").font(Letra.titulo(13.5 * k)).frame(maxWidth: .infinity).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(Color(pigmento: ronda == r ? "azul" : "piedra").opacity(ronda == r ? 0.95 : 0.25)))
                        }.buttonStyle(.plain)
                    }
                }
                // Pick 1..14 scrubber.
                HStack(spacing: 6) {
                    Button { mueve(-1) } label: { Image(systemName: "chevron.left").frame(width: 30, height: 30) }.buttonStyle(Tablilla(color: "piedra")).disabled(ronda == 0 && pick == 1)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(1...Draft.porSobre, id: \.self) { v in
                                let pItem = resumen.picks.first { $0.ronda == ronda && $0.vez == v }
                                let on = v == pick
                                Button { withAnimation(.snappy) { pick = v } } label: {
                                    ZStack(alignment: .topTrailing) {
                                        Text("P\(v)").font(Letra.titulo(13)).frame(width: 34, height: 30)
                                            .foregroundStyle(Color(pigmento: on ? "tinta" : "blanco"))
                                            .background(RoundedRectangle(cornerRadius: 6).fill(Color(pigmento: on ? "amarillo" : "piedra").opacity(on ? 1 : 0.25)))
                                        if pItem?.gastada == true {
                                            Circle().fill(Color(pigmento: "rojo")).frame(width: 7, height: 7).offset(x: 2, y: -2)
                                        }
                                    }
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    Button { mueve(1) } label: { Image(systemName: "chevron.right").frame(width: 30, height: 30) }.buttonStyle(Tablilla(color: "piedra")).disabled(ronda == Draft.rondas - 1 && pick == Draft.porSobre)
                }

                if let a = actual {
                    let elegida = carta(a.elegida), bot = carta(a.sugeridaBot)
                    let coincide = a.elegida == a.sugeridaBot
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("P\(a.ronda + 1)P\(a.vez) · \(elegida?.palabra ?? a.elegida)").font(Letra.titulo(18 * k)).foregroundStyle(Color(pigmento: "amarillo"))
                            if let m = taller.medidas[a.elegida] { Text("(\(EstadisticasView.pp(m)))").font(Letra.texto(13 * k)).opacity(0.8) }
                            Spacer()
                            if a.gastada {
                                Text("Gastada").font(Letra.titulo(11.5)).padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(Color(pigmento: "rojo")))
                            }
                            Text(a.enMazo ? "En mazo" : "Fuera").font(Letra.titulo(11.5)).padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(Color(pigmento: a.enMazo ? "verde" : "piedra").opacity(0.8)))
                        }
                        HStack(spacing: 8) {
                            if coincide {
                                Label("Same pick as bot", systemImage: "checkmark.circle.fill").font(Letra.cursiva(13.5 * k)).foregroundStyle(Color(pigmento: "verde"))
                            } else {
                                Text("Bot preferred: \(bot?.palabra ?? a.sugeridaBot) (\(EstadisticasView.pp(taller.medidas[a.sugeridaBot])))")
                                    .font(Letra.cursiva(13.5 * k)).foregroundStyle(Color(pigmento: "celeste"))
                            }
                            if !a.rueda.isEmpty {
                                Text("· \(a.rueda.count) wheeled").font(Letra.cursiva(13 * k)).opacity(0.75)
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).tarjeta(k)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100, maximum: 145), spacing: 8)], spacing: 8) {
                        ForEach(Array(a.habia.enumerated()), id: \.offset) { _, l in
                            if let c = carta(l) {
                            let esTuya = l == a.elegida
                            let esBot = l == a.sugeridaBot && !esTuya
                            let volvio = a.rueda.contains(l)
                            let sim = taller.medidas[l]
                            GeometryReader { cg in
                                Tarjeta(c: esTuya && a.gastada ? c.desgastada : c, taller: taller, ancho: cg.size.width - 6)
                                    .overlay {
                                        if esTuya {
                                            RoundedRectangle(cornerRadius: 10).strokeBorder(Color(pigmento: "amarillo"), lineWidth: 3.5)
                                        } else if esBot {
                                            RoundedRectangle(cornerRadius: 10).strokeBorder(Color(pigmento: "celeste"), lineWidth: 2.5)
                                        }
                                    }
                                    .overlay(alignment: .topLeading) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            if esTuya { badge("Elegida", "amarillo", texto: "tinta") }
                                            if esBot { badge("Bot", "azul", texto: "blanco") }
                                            if volvio { badge("Volvió", "celeste", texto: "tinta") }
                                        }.padding(5)
                                    }
                                    .overlay(alignment: .bottomLeading) {
                                        if let sim {
                                            Text(EstadisticasView.pp(sim)).font(Letra.titulo(10.5)).foregroundStyle(Color(pigmento: "blanco"))
                                                .padding(.horizontal, 5).padding(.vertical, 1)
                                                .background(RoundedRectangle(cornerRadius: 4).fill(Color(pigmento: sim >= 6 ? "verde" : sim >= 1 ? "azul" : "piedra").opacity(0.92)))
                                                .padding(.leading, 5).padding(.bottom, cg.size.width * 0.21)
                                        }
                                    }
                                    .opacity(esTuya || esBot || volvio ? 1 : 0.78)
                            }
                            .aspectRatio(1 / Tarjeta.alto, contentMode: .fit)
                            .contentShape(Rectangle())
                            .onTapGesture { lee(c) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 12 * k).padding(.bottom, 22 * k).frame(maxWidth: 880).frame(maxWidth: .infinity)
        }
    }

    private var vistaMazoDraft: some View {
        let enMazo = resumen.draft.mazo.sorted().compactMap { i -> (carta: Carta, gastada: Bool)? in
            guard i < resumen.draft.tomas.count else { return nil }
            let t = resumen.draft.tomas[i]
            guard let c = carta(t.lema) else { return nil }
            return (c, t.gastada)
        }.sorted { a, b in (a.carta.colores.first?.rawValue ?? 9, a.carta.coste.total, a.carta.lema) < (b.carta.colores.first?.rawValue ?? 9, b.carta.coste.total, b.carta.lema) }
        let criaturas = enMazo.filter { $0.carta.tipo == "Criatura" }.count

        return ScrollView {
            VStack(spacing: 12 * k) {
                Text("\(enMazo.count) cartas (\(criaturas) criat. · \(enMazo.count - criaturas) hechizos) · \(40 - enMazo.count) lugares")
                    .font(Letra.cursiva(14.5 * k)).opacity(0.85)
                CurvaView(cartas: enMazo.map(\.carta))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100, maximum: 145), spacing: 8)], spacing: 8) {
                    ForEach(Array(enMazo.enumerated()), id: \.offset) { _, x in
                        let mostrada = x.gastada ? x.carta.desgastada : x.carta
                        GeometryReader { cg in Tarjeta(c: mostrada, taller: taller, ancho: cg.size.width - 6) }
                            .aspectRatio(1 / Tarjeta.alto, contentMode: .fit)
                            .contentShape(Rectangle())
                            .onTapGesture { lee(mostrada) }
                    }
                }
            }
            .padding(.horizontal, 12 * k).padding(.bottom, 22 * k).frame(maxWidth: 880).frame(maxWidth: .infinity)
        }
    }

    private func badge(_ t: String, _ fondo: String, texto: String) -> some View {
        Text(t).font(Letra.titulo(10.5)).foregroundStyle(Color(pigmento: texto))
            .padding(.horizontal, 5).padding(.vertical, 1.5)
            .background(Capsule().fill(Color(pigmento: fondo)))
            .overlay(Capsule().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1))
    }

    private func mueve(_ d: Int) {
        let idx = ronda * Draft.porSobre + (pick - 1) + d
        guard idx >= 0, idx < Draft.rondas * Draft.porSobre else { return }
        withAnimation(.snappy) { ronda = idx / Draft.porSobre; pick = idx % Draft.porSobre + 1 }
    }
}

/// Full 17Lands + collection + Spanish breakdown for a single card.
private struct FichaCartaStatsView: View {
    let stats: Estadisticas.CartaStats, taller: Taller
    @Environment(\.dismiss) private var cierra

    var body: some View {
        let c = stats.carta
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.palabra).font(Letra.titulo(26))
                        Text(c.en).font(Letra.cursiva(16)).opacity(0.75)
                    }
                    Spacer()
                    Button { taller.di(c.palabra) } label: {
                        Image(systemName: "speaker.wave.2.fill").frame(width: 36, height: 36).background(Circle().fill(Color(pigmento: "rojo")))
                    }.buttonStyle(.plain)
                    Button("Cierra") { cierra() }.font(Letra.titulo(16)).buttonStyle(.plain).padding(.leading, 8)
                }

                CartaView(c, taller.pintura(c, grande: true), interactiva: true)
                    .scaleEffect(0.74).frame(width: Marco.ancho * 0.74, height: Marco.alto * 0.74)

                // 17Lands grid.
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    celda("Sim IWD", EstadisticasView.pp(stats.simIWD), "20k matches")
                    celda("GIH WR", EstadisticasView.pct(stats.gihWR), stats.gih > 0 ? "\(stats.gihGana)/\(stats.gih) games" : "0 drawn")
                    celda("Your IWD", EstadisticasView.pp(stats.iwd), "GIH − GND")
                    celda("GP WR", EstadisticasView.pct(stats.gpWR), "\(stats.gp) in deck")
                    celda("ALSA", EstadisticasView.dec(stats.alsa), "\(stats.vistas) packs")
                    celda("ATA", EstadisticasView.dec(stats.ata), "\(stats.tomadas) picked")
                    celda("Take %", EstadisticasView.pct(stats.tasaToma), "picked / seen")
                    celda("Cast %", EstadisticasView.pct(stats.tasaUso), "cast when drawn")
                    celda("Owned", stats.posesion.total > 0 ? "×\(stats.posesion.total)" : "0",
                          stats.posesion.gastadas > 0 ? "\(stats.posesion.gastadas) worn" : (stats.posesion.total > 0 ? "all fresh" : "draft it"))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(etapaTexto).font(Letra.titulo(15))
                    if let r = stats.recuerda {
                        Text("Estimated recall right now: \(EstadisticasView.pct(r))").font(Letra.cursiva(14)).opacity(0.8)
                    }
                    if stats.posesion.gastadas > 0 {
                        Text("Worn copy restoration: \(stats.posesion.usosMax) of \(Ejemplar.paraRestaurar) clean casts in matches.")
                            .font(Letra.cursiva(14)).foregroundStyle(Color(pigmento: "amarillo"))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.28)))
            }
            .padding(18).foregroundStyle(Color(pigmento: "blanco"))
        }
        .background(Marco.mesa)
        #if os(macOS)
        .frame(minWidth: 370, minHeight: 560)
        #endif
    }

    private var etapaTexto: String {
        if !stats.jugada { return "Spanish recall: unplayed in matches yet (free in drafts)" }
        switch stats.progresoMemoria {
        case 0: return "Spanish recall: cast in a match · Stage 1 (listen/read)"
        case 1: return "Spanish recall: Stage 2 (word production)"
        case 2: return stats.carta.tieneForma ? "Spanish recall: Stage 3 (living grammar in context)" : "Spanish recall: Stage 2 passed (invariant word)"
        default: return "Spanish recall: Stage 3 passed"
        }
    }

    private func celda(_ titulo: String, _ valor: String, _ sub: String) -> some View {
        VStack(spacing: 2) {
            Text(titulo).font(Letra.cursiva(12)).opacity(0.7)
            Text(valor).font(Letra.titulo(19)).monospacedDigit()
            Text(sub).font(Letra.texto(10.5)).opacity(0.6).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8).padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.28)))
    }
}
