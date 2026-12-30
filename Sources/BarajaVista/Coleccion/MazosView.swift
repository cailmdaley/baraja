import Baraja
import SwiftUI

/// Constructed decks built from the player's own drafted collection.
public struct MazosView: View {
    let taller: Taller
    let irAlDraft: (() -> Void)?
    let sal: () -> Void
    @State private var editando: MazoGuardado?
    @State private var jugando: Encuentro?
    @State private var nivel: Rival.Nivel
    @State private var borrando: MazoGuardado?
    @AppStorage("glosa") private var glosa = true

    public init(_ taller: Taller, abrir mazoInicial: MazoGuardado? = nil, irAlDraft: (() -> Void)? = nil, sal: @escaping () -> Void) {
        self.taller = taller; self.irAlDraft = irAlDraft; self.sal = sal
        _editando = State(initialValue: mazoInicial)
        _nivel = State(initialValue: InicioView.sugiere(taller.diario.partidas))
    }

    public var body: some View {
        let _ = taller.versionDiario
        if let e = jugando {
            PartidaView(taller, encuentro: e) { withAnimation { jugando = nil } }
        } else if let m = editando {
            EditorMazoView(taller: taller, mazo: m, nivelInicial: nivel, glosa: glosa) { guardado in
                taller.guardaMazo(guardado)
                editando = taller.mazosGuardados.first { $0.id == guardado.id } ?? guardado
            } alJugar: { guardado, n in
                taller.guardaMazo(guardado)
                let actualizado = taller.mazosGuardados.first { $0.id == guardado.id } ?? guardado
                editando = actualizado
                nivel = n
                withAnimation { jugando = Encuentro(taller, mazo: actualizado, nivel: n) }
            } sal: {
                withAnimation { editando = nil }
            }
        } else {
            lista
        }
    }

    private var lista: some View {
        let stats = taller.estadisticas()
        let col = stats.coleccion
        let cat = taller.catalogo
        let legales = col.porCarta.values.reduce(0) { $0 + min(MazoGuardado.limiteCopias, $1.total) }
        let puedeConstruir = legales >= MazoGuardado.minimo

        return GeometryReader { g in
            let k = max(0.85, min(1.35, min(g.size.width / 393, g.size.height / 740)))
            VStack(spacing: 0) {
                HStack(spacing: 10 * k) {
                    Button(action: sal) { Image(systemName: "chevron.left").font(.system(size: 16 * k, weight: .bold)).frame(width: 44 * k, height: 40 * k) }
                        .buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Las cartas")
                    Spacer(minLength: 0)
                    Rotulo(es: "Tus mazos", en: "Decks from your collection", glosa: glosa, letra: 22 * k)
                    Spacer(minLength: 0)
                    Button { nuevoMazo(sugerido: false, cat: cat) } label: {
                        Image(systemName: "plus").font(.system(size: 17 * k, weight: .bold)).frame(width: 44 * k, height: 40 * k)
                    }.buttonStyle(Tablilla(color: col.copias > 0 ? "rojo" : "piedra")).disabled(col.copias == 0).accessibilityLabel("Nuevo mazo")
                }
                .padding(.horizontal, 12 * k).padding(.vertical, 6 * k)
                #if os(macOS)
                .padding(.top, 24)
                #endif

                ScrollView {
                    VStack(spacing: 14 * k) {
                        resumenColeccion(col, k)
                        if !puedeConstruir {
                            vacio(col, k)
                        } else {
                            accionesRapidas(cat: cat, k: k)
                            if !taller.mazosGuardados.isEmpty {
                                HStack(spacing: 8 * k) {
                                    ForEach(Rival.Nivel.allCases, id: \.self) { n in
                                        Button { withAnimation(.snappy) { nivel = n } } label: {
                                            Rotulo(es: n.nombre, en: ["easy", "fair", "hard"][n.rawValue], glosa: glosa, letra: 14.5 * k).frame(maxWidth: .infinity, minHeight: 38 * k)
                                        }.buttonStyle(Tablilla(color: n == nivel ? "rojo" : "piedra", activa: n == nivel))
                                    }
                                }
                                ForEach(taller.mazosGuardados) { m in
                                    tarjetaMazo(m, stats: stats, cat: cat, k: k)
                                }
                            } else {
                                Text("Build a 40-card deck (22–25 spells + free places) from anything you’ve drafted, or tap *Sugiere un mazo* to start.")
                                    .font(Letra.cursiva(15.5 * k)).opacity(0.8).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.top, 8)
                            }
                        }
                    }
                    .padding(.horizontal, 14 * k).padding(.vertical, 10 * k).frame(maxWidth: 780).frame(maxWidth: .infinity)
                }
            }
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa.ignoresSafeArea()).environment(\.colorScheme, .dark)
        .alert("Delete deck?", isPresented: Binding { borrando != nil } set: { if !$0 { borrando = nil } }) {
            Button("Delete", role: .destructive) { if let m = borrando { taller.borraMazo(m.id) }; borrando = nil }
            Button("Cancel", role: .cancel) { borrando = nil }
        } message: {
            Text("The deck “\(borrando?.nombre ?? "")” will be removed. All of its cards stay in your collection.")
        }
    }

    private func resumenColeccion(_ col: Estadisticas.ColeccionResumen, _ k: CGFloat) -> some View {
        let frac = col.draftables > 0 ? CGFloat(col.unicas) / CGFloat(col.draftables) : 0
        return VStack(alignment: .leading, spacing: 8 * k) {
            HStack(alignment: .firstTextBaseline) {
                Text("Mi colección").font(Letra.titulo(20 * k))
                Spacer()
                Text("\(col.unicas) / \(col.draftables) palabras · \(col.copias) cartas").font(Letra.texto(14 * k)).opacity(0.85)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.35))
                    RoundedRectangle(cornerRadius: 4).fill(Color(pigmento: "amarillo")).frame(width: max(4, g.size.width * frac))
                }
            }.frame(height: 8)
            if col.gastadas > 0 {
                Text("\(col.gastadas) worn \(col.gastadas == 1 ? "copy" : "copies") — play them cleanly in matches (\(Ejemplar.paraRestaurar)×) to restore.")
                    .font(Letra.cursiva(13.5 * k)).foregroundStyle(Color(pigmento: "amarillo")).opacity(0.9)
            }
        }
        .padding(14 * k)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.28)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(pigmento: "blanco").opacity(0.16), lineWidth: 1.2))
    }

    private func vacio(_ col: Estadisticas.ColeccionResumen, _ k: CGFloat) -> some View {
        VStack(spacing: 14 * k) {
            Text("Todavía no tienes mazo").font(Letra.titulo(24 * k))
            Text(col.copias == 0
                 ? "Every card you draft joins your collection forever. Finish a draft to start building your own decks."
                 : "You have \(col.copias) cards so far — a deck needs at least \(MazoGuardado.minimo). Finish one draft and you’ll have 42.")
                .font(Letra.cursiva(16 * k)).opacity(0.85).multilineTextAlignment(.center)
            if let irAlDraft {
                Button { sal(); irAlDraft() } label: {
                    Rotulo(es: "Al draft", en: "Start drafting", glosa: true, letra: 21 * k).frame(width: 220 * k, height: 56 * k)
                }.buttonStyle(Tablilla(color: "azul"))
            }
        }
        .padding(22 * k).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.22)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(pigmento: "blanco").opacity(0.15), lineWidth: 1.2))
    }

    private func accionesRapidas(cat: Catalogo?, k: CGFloat) -> some View {
        let tieneDraft = taller.diario.draft?.acabado == true
        return HStack(spacing: 8 * k) {
            Button { nuevoMazo(sugerido: true, cat: cat) } label: {
                Rotulo(es: "Sugiere", en: "Auto-build 23", glosa: glosa, letra: 16 * k).frame(maxWidth: .infinity, minHeight: 48 * k)
            }.buttonStyle(Tablilla(color: "azul"))
            Button { nuevoMazo(sugerido: false, cat: cat) } label: {
                Rotulo(es: "Nuevo", en: "From scratch", glosa: glosa, letra: 16 * k).frame(maxWidth: .infinity, minHeight: 48 * k)
            }.buttonStyle(Tablilla(color: "piedra"))
            if tieneDraft, let d = taller.diario.draft {
                Button {
                    if let m = taller.guardaDraftComoMazo(d) { withAnimation(.snappy) { editando = m } }
                } label: {
                    Rotulo(es: "Del draft", en: "Import draft", glosa: glosa, letra: 16 * k).frame(maxWidth: .infinity, minHeight: 48 * k)
                }.buttonStyle(Tablilla(color: "verde"))
            }
        }
    }

    private func tarjetaMazo(_ m: MazoGuardado, stats: Estadisticas, cat: Catalogo?, k: CGFloat) -> some View {
        let colores = cat.map { m.coloresActuales($0) } ?? []
        let criaturas = cat.map { c in m.cartas.filter { c.indice[$0].map { c[$0].tipo == .Criatura } == true }.count } ?? 0
        let gastadas = m.cuantasGastadas(coleccion: taller.coleccionJugador)
        let rec = stats.record(para: m)
        let listo = m.vale && m.claves(coleccion: taller.coleccionJugador).count == m.cartas.count

        return VStack(alignment: .leading, spacing: 10 * k) {
            HStack(spacing: 10 * k) {
                if colores.isEmpty {
                    MarcaView(.cosas, 28 * k)
                } else {
                    HStack(spacing: -5 * k) { ForEach(colores, id: \.self) { SimboloView($0, 28 * k) } }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.nombre).font(Letra.titulo(20 * k)).lineLimit(1).minimumScaleFactor(0.78)
                    Text("\(m.cartas.count) cartas (\(criaturas) criat.) · \(m.lugares) lugares" + (gastadas > 0 ? " · \(gastadas) gast." : ""))
                        .font(Letra.cursiva(13.5 * k)).opacity(0.8)
                }
                Spacer(minLength: 4)
                if rec.partidas > 0 {
                    let wr = Int((Double(rec.ganadas) / Double(rec.partidas) * 100).rounded())
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(rec.ganadas)–\(rec.partidas - rec.ganadas)").font(Letra.titulo(16 * k))
                        Text("\(wr)%").font(Letra.texto(12 * k)).foregroundStyle(Color(pigmento: wr >= 55 ? "verde" : wr < 45 ? "rojo" : "amarillo"))
                    }
                }
                Menu {
                    Button("Editar", systemImage: "pencil") { withAnimation(.snappy) { editando = m } }
                    Button("Duplicar", systemImage: "doc.on.doc") { _ = taller.duplicaMazo(m) }
                    Divider()
                    Button("Borrar", systemImage: "trash", role: .destructive) { borrando = m }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 16 * k, weight: .bold)).frame(width: 34 * k, height: 34 * k).contentShape(Rectangle())
                }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            }
            HStack(spacing: 8 * k) {
                Button { withAnimation(.snappy) { editando = m } } label: {
                    Text("Editar").font(Letra.titulo(16 * k)).frame(maxWidth: .infinity, minHeight: 40 * k)
                }.buttonStyle(Tablilla(color: "piedra"))
                Button {
                    withAnimation { jugando = Encuentro(taller, mazo: m, nivel: nivel) }
                } label: {
                    Text(listo ? "¡A jugar!" : "Faltan cartas").font(Letra.titulo(16 * k)).frame(maxWidth: .infinity, minHeight: 40 * k)
                }.buttonStyle(Tablilla(color: listo ? "rojo" : "piedra")).disabled(!listo)
            }
        }
        .padding(14 * k)
        .background(RoundedRectangle(cornerRadius: 11).fill(Color.black.opacity(0.3)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Color(pigmento: listo ? "blanco" : "amarillo").opacity(listo ? 0.18 : 0.45), lineWidth: 1.4))
    }

    private func nuevoMazo(sugerido: Bool, cat: Catalogo?) {
        guard let cat else { return }
        let cartas = sugerido ? MazoGuardado.sugiere(de: taller.coleccionJugador, cat, taller.medidas) : []
        let nombre = sugerido ? MazoGuardado.nombreSugerido(para: cartas, cat) : "Mazo \(taller.mazosGuardados.count + 1)"
        let m = MazoGuardado(nombre: nombre, cartas: cartas)
        if sugerido { taller.guardaMazo(m) }
        withAnimation(.snappy) { editando = m }
    }
}

/// Interactive deckbuilder backed by the player's drafted collection.
private struct EditorMazoView: View {
    enum Orden: String, CaseIterable { case coste = "Coste", sim = "Sim", rareza = "Rareza" }
    let taller: Taller, glosa: Bool
    let alGuardar: (MazoGuardado) -> Void
    let alJugar: (MazoGuardado, Rival.Nivel) -> Void
    let sal: () -> Void
    @State private var mazo: MazoGuardado
    @State private var nivel: Rival.Nivel
    @State private var filtroColores: Set<Mana> = []
    @State private var orden = Orden.coste
    @State private var lee: Carta?

    init(taller: Taller, mazo: MazoGuardado, nivelInicial: Rival.Nivel, glosa: Bool, alGuardar: @escaping (MazoGuardado) -> Void, alJugar: @escaping (MazoGuardado, Rival.Nivel) -> Void, sal: @escaping () -> Void) {
        self.taller = taller; self.glosa = glosa; self.alGuardar = alGuardar; self.alJugar = alJugar; self.sal = sal
        _mazo = State(initialValue: mazo); _nivel = State(initialValue: nivelInicial)
    }

    private func calculaInventario(_ cat: Catalogo) -> [String: (sanas: Int, gastadas: Int)] {
        var r: [String: (Int, Int)] = [:]
        for e in taller.coleccionJugador {
            guard let i = cat.indice[e.lema], Draft.sirve(cat[i]) else { continue }
            var cur = r[e.lema] ?? (0, 0)
            if e.gastada { cur.1 += 1 } else { cur.0 += 1 }
            r[e.lema] = cur
        }
        return r
    }

    private func calculaEnMazo(_ cat: Catalogo, inv: [String: (sanas: Int, gastadas: Int)]) -> [(carta: Carta, n: Int, gastadas: Int)] {
        var cuenta: [String: Int] = [:]
        for l in mazo.cartas { cuenta[l, default: 0] += 1 }
        return cuenta.compactMap { l, n in
            guard let i = cat.indice[l] else { return nil }
            let p = inv[l] ?? (0, 0)
            return (cat[i].carta, n, min(p.gastadas, max(0, n - p.sanas)))
        }.sorted { a, b in
            (a.carta.colores.first?.rawValue ?? 9, a.carta.coste.total, a.carta.lema) < (b.carta.colores.first?.rawValue ?? 9, b.carta.coste.total, b.carta.lema)
        }
    }

    private func calculaDisponibles(_ cat: Catalogo, inv: [String: (sanas: Int, gastadas: Int)]) -> [(carta: Carta, total: Int, sanas: Int, enMazo: Int)] {
        var enMazo: [String: Int] = [:]
        for l in mazo.cartas { enMazo[l, default: 0] += 1 }
        let items: [(carta: Carta, total: Int, sanas: Int, enMazo: Int)] = inv.compactMap { l, p in
            guard let i = cat.indice[l] else { return nil }
            let c = cat[i].carta
            if !filtroColores.isEmpty {
                let cs = c.colores
                if !cs.isEmpty && !cs.allSatisfy({ filtroColores.contains($0) }) { return nil }
            }
            return (c, p.sanas + p.gastadas, p.sanas, enMazo[l] ?? 0)
        }
        return items.sorted { a, b in
            switch orden {
            case .coste:
                return (a.carta.colores.first?.rawValue ?? 9, a.carta.coste.total, a.carta.lema) < (b.carta.colores.first?.rawValue ?? 9, b.carta.coste.total, b.carta.lema)
            case .sim:
                let sa = taller.medidas[a.carta.lema] ?? -99, sb = taller.medidas[b.carta.lema] ?? -99
                return sa != sb ? sa > sb : a.carta.lema < b.carta.lema
            case .rareza:
                return a.carta.rareza.rawValue != b.carta.rareza.rawValue ? a.carta.rareza.rawValue > b.carta.rareza.rawValue : a.carta.coste.total < b.carta.coste.total
            }
        }
    }

    var body: some View {
        let cat = taller.catalogo ?? (try! Catalogo(taller.coleccion!.cartas))
        let inv = calculaInventario(cat)
        let enMazoPorLema = calculaEnMazo(cat, inv: inv)
        let disponibles = calculaDisponibles(cat, inv: inv)
        let cartasMazo = mazo.cartas.compactMap { l in cat.indice[l].map { cat[$0].carta } }
        let criaturas = cartasMazo.filter { $0.tipo == "Criatura" }.count
        let armado = mazo.construido(cat, coleccion: taller.coleccionJugador)
        let gastadas = mazo.cuantasGastadas(coleccion: taller.coleccionJugador)
        let listo = mazo.vale && mazo.claves(coleccion: taller.coleccionJugador).count == mazo.cartas.count

        return GeometryReader { g in
            let k = max(0.85, min(1.3, min(g.size.width / 393, g.size.height / 740)))
            VStack(spacing: 0) {
                HStack(spacing: 8 * k) {
                    Button {
                        if !mazo.cartas.isEmpty { alGuardar(mazo) }
                        sal()
                    } label: { Image(systemName: "chevron.left").font(.system(size: 16 * k, weight: .bold)).frame(width: 42 * k, height: 38 * k) }
                        .buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Volver")

                    TextField("Nombre del mazo", text: $mazo.nombre)
                        .textFieldStyle(.plain).font(Letra.titulo(19 * k)).foregroundStyle(Color(pigmento: "blanco"))
                        .padding(.horizontal, 10).frame(height: 38 * k)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.3)))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(pigmento: "blanco").opacity(0.22), lineWidth: 1.2))
                        .onSubmit { if !mazo.cartas.isEmpty { alGuardar(mazo) } }

                    Text("\(mazo.cartas.count)/23")
                        .font(Letra.titulo(16 * k))
                        .foregroundStyle(Color(pigmento: mazo.vale ? "verde" : "amarillo"))
                        .padding(.horizontal, 9).frame(height: 38 * k)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.35)))
                }
                .padding(.horizontal, 12 * k).padding(.vertical, 6 * k)
                #if os(macOS)
                .padding(.top, 24)
                #endif

                ScrollView {
                    VStack(spacing: 12 * k) {
                        // Curve, creature/spell split, and automatic land split.
                        VStack(spacing: 8 * k) {
                            HStack(spacing: 8 * k) {
                                Text("\(criaturas) criat. · \(mazo.cartas.count - criaturas) hechizos · \(mazo.lugares) lugares").font(Letra.cursiva(13.5 * k)).opacity(0.85)
                                Spacer(minLength: 4)
                                if !mazo.cartas.isEmpty {
                                    HStack(spacing: 6 * k) {
                                        ForEach(armado.lugares, id: \.mana) { x in
                                            HStack(spacing: 3) { SimboloView(x.mana, 16 * k); Text("\(x.n)").font(Letra.titulo(13.5 * k)) }
                                        }
                                    }
                                }
                            }
                            if gastadas > 0 {
                                Text("\(gastadas) worn \(gastadas == 1 ? "copy" : "copies") in deck (+1 mana until restored)").font(Letra.cursiva(12.5 * k)).foregroundStyle(Color(pigmento: "amarillo"))
                            }
                            CurvaView(cartas: cartasMazo)
                            HStack(spacing: 8 * k) {
                                Button {
                                    let s = MazoGuardado.sugiere(de: taller.coleccionJugador, colores: filtroColores, cat, taller.medidas)
                                    withAnimation(.snappy) {
                                        mazo.cartas = s
                                        if mazo.nombre.hasPrefix("Mazo ") || mazo.nombre == "Nuevo mazo" { mazo.nombre = MazoGuardado.nombreSugerido(para: s, cat) }
                                    }
                                    if !s.isEmpty { alGuardar(mazo) }
                                } label: {
                                    Text(filtroColores.isEmpty ? "Sugiere 23" : "Sugiere en estos colores").font(Letra.titulo(14 * k)).padding(.horizontal, 12).frame(height: 34 * k)
                                }.buttonStyle(Tablilla(color: "azul"))
                                Button {
                                    withAnimation(.snappy) { mazo.cartas = [] }
                                } label: {
                                    Text("Vaciar").font(Letra.titulo(14 * k)).padding(.horizontal, 12).frame(height: 34 * k)
                                }.buttonStyle(Tablilla(color: "piedra")).disabled(mazo.cartas.isEmpty)
                                Spacer()
                            }
                        }
                        .padding(12 * k).background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.24)))

                        // Cards currently in the deck.
                        VStack(alignment: .leading, spacing: 8 * k) {
                            Rotulo(es: "En el mazo · \(mazo.cartas.count)", en: "Tap to remove one copy · hold to read", glosa: glosa, letra: 18 * k).frame(maxWidth: .infinity)
                            if enMazoPorLema.isEmpty {
                                Text("Tap cards from your collection below to add them.").font(Letra.cursiva(14.5 * k)).opacity(0.65).frame(maxWidth: .infinity).padding(.vertical, 10)
                            } else {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 98, maximum: 142), spacing: 8)], spacing: 8) {
                                    ForEach(enMazoPorLema, id: \.carta.lema) { item in
                                        let mostrada = item.gastadas > 0 ? item.carta.desgastada : item.carta
                                        GeometryReader { cg in
                                            Tarjeta(c: mostrada, taller: taller, ancho: cg.size.width - 6)
                                                .overlay(alignment: .topLeading) {
                                                    Text(item.gastadas > 0 ? "×\(item.n)·\(item.gastadas)*" : "×\(item.n)")
                                                        .font(Letra.titulo(12)).foregroundStyle(Color(pigmento: item.gastadas > 0 ? "tinta" : "blanco"))
                                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                                        .background(Capsule().fill(Color(pigmento: item.gastadas > 0 ? "amarillo" : "rojo")))
                                                        .overlay(Capsule().strokeBorder(Color(pigmento: "tinta"), lineWidth: 1.2)).padding(5)
                                                }
                                        }
                                        .aspectRatio(1 / Tarjeta.alto, contentMode: .fit)
                                        .contentShape(Rectangle())
                                        .onTapGesture { quita(item.carta.lema) }
                                        .onLongPressGesture(minimumDuration: 0.3) { withAnimation(.snappy) { lee = mostrada } }
                                    }
                                }
                            }
                        }

                        // Collection browser with color filter + sort.
                        VStack(alignment: .leading, spacing: 8 * k) {
                            Rotulo(es: "Tu colección · \(disponibles.count)", en: "Tap to add (up to 4 copies) · hold to read", glosa: glosa, letra: 18 * k).frame(maxWidth: .infinity)
                            HStack(spacing: 6 * k) {
                                ForEach(Mana.allCases, id: \.self) { m in
                                    let on = filtroColores.contains(m)
                                    Button {
                                        withAnimation(.snappy) { if on { filtroColores.remove(m) } else { filtroColores.insert(m) } }
                                    } label: {
                                        SimboloView(m, 26 * k).scaleEffect(on ? 1.15 : 1).opacity(filtroColores.isEmpty || on ? 1 : 0.45)
                                            .padding(3).background(Circle().strokeBorder(Color(pigmento: "amarillo"), lineWidth: on ? 2.2 : 0))
                                    }.buttonStyle(.plain)
                                }
                                Spacer(minLength: 4)
                                HStack(spacing: 4) {
                                    ForEach(Orden.allCases, id: \.self) { o in
                                        Button { withAnimation(.snappy) { orden = o } } label: {
                                            Text(o.rawValue).font(Letra.titulo(12.5 * k)).padding(.horizontal, 8).padding(.vertical, 5)
                                                .foregroundStyle(Color(pigmento: orden == o ? "tinta" : "blanco"))
                                                .background(Capsule().fill(Color(pigmento: orden == o ? "amarillo" : "piedra").opacity(orden == o ? 1 : 0.35)))
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 98, maximum: 142), spacing: 8)], spacing: 8) {
                                ForEach(disponibles, id: \.carta.lema) { item in
                                    let tope = min(MazoGuardado.limiteCopias, item.total)
                                    let llena = item.enMazo >= tope
                                    let siguienteGastada = item.enMazo >= item.sanas && item.enMazo < tope
                                    let sim = taller.medidas[item.carta.lema]
                                    GeometryReader { cg in
                                        Tarjeta(c: item.carta, taller: taller, ancho: cg.size.width - 6)
                                            .overlay(alignment: .topLeading) {
                                                Text(item.enMazo > 0 ? "\(item.enMazo)/\(tope)" : "×\(item.total)")
                                                    .font(Letra.titulo(11.5))
                                                    .foregroundStyle(Color(pigmento: item.enMazo > 0 ? "tinta" : "blanco"))
                                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                                    .background(Capsule().fill(Color(pigmento: item.enMazo > 0 ? "amarillo" : "tinta").opacity(0.92)))
                                                    .overlay(Capsule().strokeBorder(Color(pigmento: "blanco").opacity(0.35), lineWidth: 1)).padding(5)
                                            }
                                            .overlay(alignment: .bottomLeading) {
                                                if let sim {
                                                    Text("\(sim >= 0 ? "+" : "−")\(String(format: "%.1f", abs(sim)))")
                                                        .font(Letra.titulo(10.5))
                                                        .foregroundStyle(Color(pigmento: "blanco"))
                                                        .padding(.horizontal, 5).padding(.vertical, 1)
                                                        .background(RoundedRectangle(cornerRadius: 4).fill(Color(pigmento: sim >= 6 ? "verde" : sim >= 1 ? "azul" : "piedra").opacity(0.92)))
                                                        .padding(.leading, 5).padding(.bottom, cg.size.width * 0.21)
                                                }
                                            }
                                            .overlay(alignment: .topTrailing) {
                                                if siguienteGastada {
                                                    Text("*").font(Letra.titulo(13)).foregroundStyle(Color(pigmento: "amarillo")).padding(.trailing, 5).padding(.top, 22)
                                                }
                                            }
                                            .opacity(llena ? 0.45 : 1)
                                    }
                                    .aspectRatio(1 / Tarjeta.alto, contentMode: .fit)
                                    .contentShape(Rectangle())
                                    .onTapGesture { if !llena { agrega(item.carta.lema) } }
                                    .onLongPressGesture(minimumDuration: 0.3) { withAnimation(.snappy) { lee = item.carta } }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12 * k).padding(.vertical, 8 * k).frame(maxWidth: 880).frame(maxWidth: .infinity)
                }

                // Play footer.
                VStack(spacing: 6 * k) {
                    HStack(spacing: 8 * k) {
                        ForEach(Rival.Nivel.allCases, id: \.self) { n in
                            Button { withAnimation(.snappy) { nivel = n } } label: {
                                Rotulo(es: n.nombre, en: ["easy", "fair", "hard"][n.rawValue], glosa: glosa, letra: 14 * k).frame(width: 92 * k, height: 36 * k)
                            }.buttonStyle(Tablilla(color: n == nivel ? "rojo" : "piedra", activa: n == nivel))
                        }
                    }
                    Button { alJugar(mazo, nivel) } label: {
                        Rotulo(es: "¡A jugar!", en: listo ? "Play with “\(mazo.nombre)”" : "A deck takes \(MazoGuardado.minimo) to \(MazoGuardado.maximo) cards", glosa: glosa || !listo, letra: 20 * k)
                            .frame(width: 260 * k, height: 52 * k)
                    }.buttonStyle(Tablilla(color: listo ? "rojo" : "piedra")).disabled(!listo)
                }
                .padding(.vertical, 8 * k).frame(maxWidth: .infinity).background(Marco.mesa)
            }
        }
        .foregroundStyle(Color(pigmento: "blanco")).background(Marco.mesa.ignoresSafeArea()).environment(\.colorScheme, .dark)
        .overlay { if let c = lee { LecturaView(c: c, taller: taller) { withAnimation(.snappy) { lee = nil } } } }
    }

    private func agrega(_ lema: String) {
        withAnimation(.snappy) { mazo.cartas.append(lema) }
        alGuardar(mazo)
    }
    private func quita(_ lema: String) {
        guard let i = mazo.cartas.lastIndex(of: lema) else { return }
        _ = withAnimation(.snappy) { mazo.cartas.remove(at: i) }
        if !mazo.cartas.isEmpty { alGuardar(mazo) }
    }
}
