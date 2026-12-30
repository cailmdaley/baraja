#if os(macOS)
import Baraja
import SwiftUI

/// A card that leans toward the pointer.
struct CartaInclinada: View {
    let c: Carta, taller: Taller, escala: CGFloat, interactiva: Bool
    @State private var i = CGSize.zero
    @State private var encima = false
    @State private var saluda = false

    var body: some View {
        CartaView(c, taller.pintura(c, grande: interactiva), inclina: i, interactiva: interactiva, agitada: encima || saluda)
            .scaleEffect(escala).frame(width: Marco.ancho * escala, height: Marco.alto * escala)
            .rotation3DEffect(.degrees(i.width * 11), axis: (0, 1, 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-i.height * 11), axis: (1, 0, 0), perspective: 0.5)
            .shadow(color: .black.opacity(0.55), radius: encima ? 18 : 7, x: -i.width * 14, y: 7 - i.height * 10)
            .scaleEffect(encima && !interactiva ? 1.05 : 1)
            .onContinuousHover { f in
                switch f {
                case .active(let p):
                    withAnimation(.interactiveSpring(duration: 0.18)) { encima = true; i = CGSize(width: p.x / (Marco.ancho * escala) * 2 - 1, height: p.y / (Marco.alto * escala) * 2 - 1) }
                case .ended: withAnimation(.spring(duration: 0.6, bounce: 0.35)) { encima = false; i = .zero }
                }
            }
            .task { if interactiva { saluda = true; try? await Task.sleep(for: .seconds(c.saludo)); saluda = false } }
    }
}

struct Detalle: View {
    let c: Carta, taller: Taller
    var claro: Color { Color(pigmento: "blanco") }
    var body: some View {
        let _ = taller.versionDiario
        let stats = taller.estadisticas()
        let cs = stats.porLema[c.lema]
        HStack(alignment: .center, spacing: 52) {
            CartaInclinada(c: c, taller: taller, escala: 1.28, interactiva: true)
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.titulo).font(Letra.titulo(46))
                    Text(c.en).font(Letra.cursiva(23)).opacity(0.75)
                }
                if !c.formas.isEmpty {
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 7) {
                        ForEach(c.formas, id: \.self) { f in Button(f) { taller.di(f.replacingOccurrences(of: "…", with: "")) }.buttonStyle(.plain).font(Letra.texto(20)) }
                    }
                }
                HStack(spacing: 10) {
                    boton("La palabra") { taller.di(c.lema) }
                    boton("La regla") { taller.di(c.regla.es, .regla) }
                    if !c.sabor.es.isEmpty { boton("El dicho") { taller.di(c.sabor.es, .dicho) } }
                }
                if let x = c.sabor.contexto { Text(x).font(Letra.texto(16.5)).lineSpacing(3).opacity(0.88).fixedSize(horizontal: false, vertical: true) }
                if let cs {
                    VStack(alignment: .leading, spacing: 4) {
                        if cs.posesion.total > 0 {
                            let worn = cs.posesion.gastadas > 0 ? " · \(cs.posesion.gastadas) worn (\(cs.posesion.usosMax)/\(Ejemplar.paraRestaurar) casts to restore)" : ""
                            Text("In your collection: ×\(cs.posesion.total)\(worn)").foregroundStyle(Color(pigmento: "amarillo"))
                        } else {
                            Text("Not yet in your collection — draft to collect it").opacity(0.7)
                        }
                        if cs.gp > 0 || cs.vistas > 0 {
                            let partes = [
                                cs.gihWR.map { "GIH \(EstadisticasView.pct($0)) (\(cs.gih))" },
                                cs.alsa.map { "ALSA \(EstadisticasView.dec($0))" },
                                cs.ata.map { "ATA \(EstadisticasView.dec($0))" },
                                cs.gp > 0 ? "GP \(cs.gp)" : nil,
                            ].compactMap { $0 }
                            Text("Your record: " + partes.joined(separator: " · "))
                        }
                        if cs.jugada {
                            let etapa: String = switch cs.progresoMemoria {
                            case 0: "Stage 1 (listen/read)"
                            case 1: "Stage 2 (word)"
                            case 2: c.tieneForma ? "Stage 3 (grammar)" : "Stage 2 passed (invariant)"
                            default: "Stage 3 passed"
                            }
                            Text("Spanish recall: \(etapa)" + (cs.recuerda.map { " · \(EstadisticasView.pct($0))" } ?? ""))
                        }
                    }.font(Letra.texto(13.5)).opacity(0.88)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.rango > 50000 ? "Not among the 50,000 most common words in Spanish" : "Word no. \(c.rango.formatted()) in Spanish by frequency")
                    if let m = taller.medidas[c.lema] { Text("Drawing it changes your chance of winning by \(m >= 0 ? "+" : "−")\(String(format: "%.1f", abs(m))) points, over thousands of simulated matches") }
                }.font(Letra.texto(13)).opacity(0.6)
            }
            .foregroundStyle(claro).frame(width: 350, alignment: .leading)
        }
    }
    func boton(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Label(t, systemImage: "speaker.wave.2.fill").font(Letra.texto(14)).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(Color(pigmento: "rojo"))).overlay(Capsule().stroke(claro.opacity(0.5), lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

/// Every card there is, on shelves — plus the player's drafted collection, constructed decks, and 17Lands stats.
public struct Album: View {
    public enum Vista: String, CaseIterable { case todas = "Todas", coleccion = "Mi colección" }
    enum SubColeccion: String, CaseIterable { case tengo = "Tengo", faltan = "Faltan", gastadas = "Gastadas" }

    let taller: Taller
    public init(_ taller: Taller, soloColeccion: Bool = false) { self.taller = taller; _vista = State(initialValue: soloColeccion ? .coleccion : .todas) }
    @State var abierta: Carta?
    @State var filtro: Estante?
    @State var vista: Vista
    @State var sub = SubColeccion.tengo
    @State var jugando = false
    @State var drafteando = false
    @State var mazos = false
    @State var datos = false
    /// The question and the first match: shown once, and again from the ? button.
    @State var bienvenida = false
    let escala: CGFloat = 0.72

    public var body: some View {
        if bienvenida { BienvenidaView(taller) { drafteando = true } sal: { withAnimation { bienvenida = false } } }
        else if jugando { PartidaView(taller) { withAnimation { jugando = false } } }
        else if drafteando { DraftView(taller) { withAnimation { drafteando = false } } }
        else if mazos { MazosView(taller, irAlDraft: { drafteando = true }) { withAnimation { mazos = false } } }
        else if datos { EstadisticasView(taller) { withAnimation { datos = false } } }
        else { estantería }
    }

    private var estantería: some View {
        let _ = taller.versionDiario
        let colStats = taller.estadisticas().coleccion
        let inv = colStats.porCarta
        let unicas = colStats.unicas
        let totalCopias = colStats.copias
        let totalGastadas = colStats.gastadas
        let estantesVisibles = vista == .coleccion ? Estante.allCases.filter { $0 != .lugares } : Estante.allCases

        let visibles: [Carta] = taller.cartas.filter { c in
            if let filtro, Estante(c) != filtro { return false }
            guard vista == .coleccion else { return true }
            if c.esLugar { return false }
            let p = inv[c.lema] ?? Estadisticas.Posesion()
            switch sub {
            case .tengo: return p.total > 0
            case .faltan: return p.total == 0
            case .gastadas: return p.gastadas > 0
            }
        }

        return ZStack {
            Marco.mesa.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    if vista == .coleccion {
                        HStack(spacing: 14) {
                            Text("\(unicas) / \(colStats.draftables) palabras · \(totalCopias) cartas" + (totalGastadas > 0 ? " · \(totalGastadas) gastadas" : ""))
                                .font(Letra.titulo(18)).foregroundStyle(Color(pigmento: "blanco"))
                            Spacer()
                            ForEach(SubColeccion.allCases, id: \.self) { s in
                                Button { withAnimation(.snappy) { sub = s } } label: {
                                    Text(s.rawValue).font(Letra.titulo(14)).padding(.horizontal, 12).padding(.vertical, 5)
                                        .foregroundStyle(Color(pigmento: sub == s ? "tinta" : "blanco"))
                                        .background(Capsule().fill(Color(pigmento: sub == s ? "amarillo" : "piedra").opacity(sub == s ? 1 : 0.3)))
                                }.buttonStyle(.plain)
                            }
                            Button { withAnimation { mazos = true } } label: {
                                Text("Tus mazos").font(Letra.titulo(14)).padding(.horizontal, 12).padding(.vertical, 5)
                            }.buttonStyle(Tablilla(color: "azul"))
                        }
                        .padding(.horizontal, 34)
                    }
                    if visibles.isEmpty && vista == .coleccion {
                        let mensaje: String = if let filtro {
                            sub == .gastadas ? "No worn copies in \(filtro.nombre)."
                            : sub == .faltan ? "You already own every card in \(filtro.nombre)!"
                            : "No cards from \(filtro.nombre) in your collection yet."
                        } else {
                            sub == .gastadas ? "No worn copies right now."
                            : sub == .faltan ? "You own every draftable card in the set!"
                            : "Your collection is empty — finish a draft to keep every card you pick."
                        }
                        VStack(spacing: 14) {
                            Text(mensaje)
                                .font(Letra.cursiva(20)).foregroundStyle(Color(pigmento: "blanco")).opacity(0.85)
                            if sub == .tengo && filtro == nil {
                                Button { withAnimation { drafteando = true } } label: {
                                    Text("Al draft").font(Letra.titulo(20)).padding(.horizontal, 24).padding(.vertical, 10)
                                }.buttonStyle(Tablilla(color: "azul"))
                            }
                        }.padding(.top, 70)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: Marco.ancho * escala, maximum: Marco.ancho * escala + 40), spacing: 26)], spacing: 26) {
                            ForEach(visibles) { c in
                                let p = inv[c.lema] ?? Estadisticas.Posesion(), tot = p.total
                                VStack(spacing: 7) {
                                    CartaInclinada(c: c, taller: taller, escala: escala, interactiva: false)
                                        .opacity(vista == .coleccion && sub == .faltan ? 0.55 : 1)
                                    if tot > 0 {
                                        Text(p.gastadas > 0 ? "×\(tot) · \(p.gastadas) gast." : "×\(tot)")
                                            .font(Letra.titulo(13.5))
                                            .foregroundStyle(Color(pigmento: p.gastadas > 0 ? "tinta" : "blanco"))
                                            .padding(.horizontal, 10).padding(.vertical, 2.5)
                                            .background(Capsule().fill(Color(pigmento: p.gastadas > 0 ? "amarillo" : "piedra").opacity(p.gastadas > 0 ? 1 : 0.35)))
                                            .overlay(Capsule().strokeBorder(Color(pigmento: "blanco").opacity(0.28), lineWidth: 1))
                                    } else if vista == .coleccion {
                                        Text("Sin copias").font(Letra.cursiva(12.5)).foregroundStyle(Color(pigmento: "blanco")).opacity(0.45)
                                    }
                                }
                                .onTapGesture { abre(c) }
                            }
                        }.padding(.horizontal, 34)
                    }
                }.padding(.bottom, 34).padding(.top, 118)
            }
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Button { withAnimation { drafteando = true } } label: { Text("Draft").font(Letra.titulo(17)).padding(.horizontal, 14).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "azul"))
                        Button { withAnimation { mazos = true } } label: { Text("Mazos").font(Letra.titulo(17)).padding(.horizontal, 14).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "verde"))
                        Button { withAnimation { jugando = true } } label: { Text("Jugar").font(Letra.titulo(17)).padding(.horizontal, 14).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "rojo"))
                        Button { withAnimation { datos = true } } label: { Label("Datos", systemImage: "chart.bar.fill").font(Letra.titulo(16)).padding(.horizontal, 12).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "piedra"))
                        Button { withAnimation { bienvenida = true } } label: { Text("?").font(Letra.titulo(17)).padding(.horizontal, 11).padding(.vertical, 5) }.buttonStyle(Tablilla(color: "piedra")).accessibilityLabel("Cómo se juega")
                        Spacer(minLength: 10)
                        HStack(spacing: 4) {
                            ForEach(Vista.allCases, id: \.self) { v in
                                Button {
                                    withAnimation(.snappy) {
                                        vista = v
                                        if v == .coleccion && filtro == .lugares { filtro = nil }
                                    }
                                } label: {
                                    Text(v == .coleccion ? "Colección (\(unicas))" : "Todas").font(Letra.titulo(14)).padding(.horizontal, 11).padding(.vertical, 5)
                                        .foregroundStyle(Color(pigmento: vista == v ? "tinta" : "blanco"))
                                        .background(Capsule().fill(Color(pigmento: vista == v ? "amarillo" : "piedra").opacity(vista == v ? 1 : 0.3)))
                                }.buttonStyle(.plain)
                            }
                        }
                    }.padding(.horizontal, 20)
                    HStack(spacing: 6) {
                        ForEach(estantesVisibles, id: \.self) { e in
                            Button { withAnimation(.snappy) { filtro = filtro == e ? nil : e } } label: {
                                HStack(spacing: 5) {
                                    MarcaView(e, 18)
                                    Text(e.nombre).font(Letra.titulo(14))
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5).foregroundStyle(Color(pigmento: "blanco"))
                                .background(Capsule().fill(Color(pigmento: "granate").opacity(filtro == e ? 1 : 0.35)))
                            }.buttonStyle(.plain)
                        }
                    }
                }.padding(.top, 28).padding(.bottom, 10).frame(maxWidth: .infinity).background(Marco.mesa.opacity(0.95))
            }
            .blur(radius: abierta == nil ? 0 : 14).allowsHitTesting(abierta == nil)
            if let c = abierta {
                Color.black.opacity(0.62).ignoresSafeArea().onTapGesture { abre(nil) }
                Detalle(c: c, taller: taller).id(c.lema).transition(.scale(scale: 0.92).combined(with: .opacity))
            }
            if let f = taller.fallo { Text(f).padding().background(.red).foregroundStyle(.white) }
        }
        .frame(minWidth: 980, minHeight: 740)
        .focusable().focusEffectDisabled()
        .onKeyPress(.escape) { abre(nil); return .handled }
        .onKeyPress(.rightArrow) { mueve(1) }
        .onKeyPress(.leftArrow) { mueve(-1) }
        .onAppear { if PartidaView.pendiente(taller) { jugando = true } else if taller.guia.magic == nil { bienvenida = true }; if let l = ProcessInfo.processInfo.environment["BARAJA_ABRE"] { abierta = taller.cartas.first { $0.lema == l } } }
    }
    func abre(_ c: Carta?) { withAnimation(.spring(duration: 0.35, bounce: 0.2)) { abierta = c } }
    func mueve(_ d: Int) -> KeyPress.Result {
        guard let a = abierta, let k = taller.cartas.firstIndex(of: a) else { return .ignored }
        abre(taller.cartas[(k + d + taller.cartas.count) % taller.cartas.count]); return .handled
    }
}
#endif
