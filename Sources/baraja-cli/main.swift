import Baraja
import BarajaVista
import SwiftUI
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func guarda(_ i: CGImage, _ ruta: String) throws {
    let u = URL(fileURLWithPath: ruta)
    try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let d = CGImageDestinationCreateWithURL(u as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw Fallo("cannot write \(ruta)") }
    CGImageDestinationAddImage(d, i, nil)
    guard CGImageDestinationFinalize(d) else { throw Fallo("cannot write \(ruta)") }
    print(ruta)
}

/// Lays images out in a grid.
func hoja(_ im: [CGImage], columnas: Int, ancho: Int) -> CGImage {
    let col = min(columnas, im.count), alto = ancho * im[0].height / im[0].width, g = 12, filas = (im.count + col - 1) / col
    let w = col * (ancho + g) + g, h = filas * (alto + g) + g
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.setFillColor(CGColor(srgbRed: 0.12, green: 0.1, blue: 0.09, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h)); c.interpolationQuality = .high
    for (k, i) in im.enumerated() { c.draw(i, in: CGRect(x: g + (k % col) * (ancho + g), y: h - (k / col + 1) * (alto + g), width: ancho, height: alto)) }
    return c.makeImage()!
}

func cuentaPartida(_ cat: Catalogo, _ semilla: UInt64) {
    var p = Simulacion(cat).partida(semilla), k = 0
    let r = Rival()
    var antes = p
    while true {
        for s in p.sucesos[k...] {
            switch s {
            case .turno(let j): print("\n— Turno \(p.turno), jugador \(j + 1). Vida \(p.jugadores[0].vida) a \(p.jugadores[1].vida).")
            case .ir(_, let c): print("  \(Lengua.voy(cat.fichas[c].carta))")
            case .dice(let d, let f): print("  \(f)   · \(Lengua.english(d, antes))")
            case .repite(_, let f): print("  Otra vez: \(f)")
            case .ataca(_, let f), .bloquea(_, let f): print("  \(f)")
            case .salta(_, let f): print("  ¡Ahora! \(f)")
            case .noPasa(_, let motivo): print("  (\(motivo))")
            case .muere(let c, _): print("      † \(cat.fichas[c].carta.lema)")
            case .daño(.jugador(let j), let n): print("      jugador \(j + 1): −\(n)")
            case .vida(let j, let n) where n > 0: print("      jugador \(j + 1): +\(n)")
            case .fin(let g): print("\nGana el jugador \((g ?? 0) + 1)."); return
            default: break
            }
        }
        k = p.sucesos.count; antes = p; p.haz(r.decide(p))
    }
}
func informe(_ r: Simulacion, _ cat: Catalogo, _ s: Double) {
    func pc(_ x: Double) -> String { String(format: "%5.1f", x * 100) }
    print("\(r.partidas) matches in \(String(format: "%.0f", s)) s · \(String(format: "%.1f", Double(r.turnos) / Double(r.partidas) / 2)) turns each · whoever starts wins \(pc(Double(r.primero) / Double(r.partidas)))%")
    print("per match: \(String(format: "%.1f", Double(r.frases) / Double(r.partidas))) sentences, of them dos \(pc(Double(r.conDos) / Double(r.frases)))%, siempre \(pc(Double(r.conSiempre) / Double(r.frases)))%, si \(pc(Double(r.conSi) / Double(r.frases)))%, three words or more \(pc(Double(r.largas) / Double(r.frases)))%")
    let L = Array("BANRV")
    print("colors: " + r.pareja.sorted { Double($0.value.gana) / Double($0.value.n) > Double($1.value.gana) / Double($1.value.n) }.map { "\(L[$0.key / 5])\(L[$0.key % 5])\(pc(Double($0.value.gana) / Double($0.value.n)))" }.joined(separator: "  "))
    for q in Rareza.allCases {
        let f = cat.fichas.indices.filter { cat.fichas[$0].carta.rareza == q && r.cartas[$0].robada > 0 }.sorted { r.cartas[$0].mejora > r.cartas[$1].mejora }
        print("\n\(q.nombre.uppercased())  mean \(pc(f.map { r.cartas[$0].mejora }.reduce(0, +) / Double(f.count)))")
        for i in f { let c = r.cartas[i], k = cat.fichas[i].carta; print("  \(k.lema.padding(toLength: 11, withPad: " ", startingAt: 0)) \(k.coste.description.padding(toLength: 5, withPad: " ", startingAt: 0)) \(k.fuerza.map { "\($0)/\(k.resistencia!)" } ?? "   ")  drawn\(pc(c.mano))  adds\(pc(c.mejora)) ±\(String(format: "%.1f", c.error * 100))") }
    }
}

let uso = """
baraja arte  [lema…] [-o out/arte.png] [--dir Cartas]   the pictures alone, as one sheet (SVG files in --dir need no JSON)
baraja cartas [lema…] [-o out/cartas.png]              the finished cards
baraja revisa                                           checks every card: picture, text, forms, sources
baraja partida [semilla]                                one match between two computer players, told in Spanish
baraja simula [-n 20000] [-o medidas.tsv]               many matches; how much each card helps when drawn
baraja draft  [-n 200]                                  drafts by the computer, one after another with a memory that grows: words, colors, decks
baraja memoria lema  [-o out/memoria.png]               one card from freshly restored to nearly forgotten
baraja gramatica [-n 20000]                             what the small words are worth in matches won
baraja ensayo [-n 20]                                   matches played through the screen's own controls; what got stuck
baraja pantalla "9 escribe" [-t 393x852] [-o out/pantalla.png]   a screen of the draft at a phone's size, without opening a window
baraja pantalla partida 9 truco fuerte [--semilla 7]     a match at turn nine, where the player can say something quick, with that card picked
baraja pantalla mazos|editor|coleccion|datos [cartas|drafts|draftlog|espanol]   collection, deckbuilder, or 17Lands stats preview
baraja datos [carpeta]                                  prints 17Lands-style stats for a Baraja diary folder
baraja guiado [-n 20]                                   the tutorial's match from several deals: won how often, and what is explained when
baraja fases lema    [-o out/fases.png]                 the motion loop of one picture, frame by frame
baraja web           [-o out/web]                       the site's pictures, data and pages (needs avifenc)
baraja icono dibujo.svg [-o out/icono.png]              the app's icon, from a picture
"""
var args = Array(CommandLine.arguments.dropFirst()), op: [String: String] = [:], lemas: [String] = []
let orden = args.isEmpty ? "" : args.removeFirst()
var k = 0
while k < args.count { if args[k].hasPrefix("-"), k + 1 < args.count { op[args[k]] = args[k + 1]; k += 2 } else { lemas.append(args[k]); k += 1 } }
let dir = URL(fileURLWithPath: op["--dir"] ?? "Sources/Baraja/Cartas")

func arte(_ l: String) throws -> Arte {
    do { return try Arte(Data(contentsOf: dir.appendingPathComponent("\(l).svg"))) } catch { throw Fallo("\(l): \(error)") }
}
do {
    switch orden {
    case "arte":
        if lemas.isEmpty { lemas = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".svg") }.map { String($0.dropLast(4)) }.sorted() }
        let im = try lemas.map { l in do { return try arte(l).pinta(t: 0.15) } catch { throw Fallo("\(l): \(error)") } }
        try guarda(hoja(im, columnas: im.count == 4 ? 2 : 3, ancho: im.count == 1 ? 800 : 600), op["-o"] ?? "out/arte.png")
    case "fases":
        let a = try arte(lemas[0])
        try guarda(hoja((0..<6).map { try! a.pinta(escala: 1, t: Double($0) / 6) }, columnas: 3, ancho: 400), op["-o"] ?? "out/fases.png")
    case "cartas":
        let col = try Coleccion(dir), cs = lemas.isEmpty ? col.cartas : col.cartas.filter { lemas.contains($0.lema) }
        let im: [CGImage] = try cs.map { c in try MainActor.assumeIsolated {
            let p = try Pintura(col.arte(c))
            let r = ImageRenderer(content: CartaView(c, p)); r.scale = 2
            guard let i = r.cgImage else { throw Fallo("\(c.lema): no image") }
            return i
        } }
        try guarda(hoja(im, columnas: im.count == 1 ? 1 : im.count > 20 ? 7 : 4, ancho: im.count <= 4 ? 720 : im.count > 20 ? 330 : 480), op["-o"] ?? "out/cartas.png")
    case "icono":
        // The middle square of the picture, 1024 pixels wide, with no transparency.
        let a = try Arte(Data(contentsOf: URL(fileURLWithPath: lemas[0]))), e = 1024 / Arte.alto
        let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.draw(try a.pinta(escala: e, desgaste: 0.12), in: CGRect(x: (1024 - Arte.ancho * e) / 2, y: 0, width: Arte.ancho * e, height: 1024))
        try guarda(c.makeImage()!, op["-o"] ?? "out/icono.png")
    case "memoria":
        let col = try Coleccion(dir), c = col.cartas.first { $0.lema == lemas[0] }!
        let im: [CGImage] = try [0.0, 0.35, 0.7, 1.0].map { w in try MainActor.assumeIsolated {
            let r = ImageRenderer(content: CartaView(c, try Pintura(col.arte(c), desgaste: w))); r.scale = 2; return r.cgImage!
        } }
        try guarda(hoja(im, columnas: 4, ancho: 480), op["-o"] ?? "out/memoria.png")
    case "revisa":
        let col = try Coleccion(dir); var malas = 0
        for c in col.cartas {
            var q: [String] = []
            do { _ = try col.arte(c).pinta(escala: 0.25) } catch { q.append("picture: \(error)") }
            if c.sabor.fuente == nil, c.ficha != true { q.append("flavor text has no source") }
            if ["nombre", "verbo", "adjetivo"].contains(c.clase), c.formas.isEmpty { q.append("no forms") }
            if c.sabor.es.isEmpty, c.ficha != true { q.append("no flavor text") }
            if (c.tipo == "Criatura") != (c.fuerza != nil && c.resistencia != nil) { q.append("creatures, and only creatures, have strength") }
            malas += q.isEmpty ? 0 : 1; print(q.isEmpty ? "✓" : "✗", c.lema, q.joined(separator: "; "))
        }
        if Set(col.cartas.map(\.numero)).count != col.cartas.count { throw Fallo("two cards share a number") }
        if malas > 0 { exit(1) }
    case "partida":
        let col = try Coleccion(dir), cat = try Catalogo(col.cartas)
        cuentaPartida(cat, UInt64(lemas.first ?? "1") ?? 1)
    case "simula":
        let col = try Coleccion(dir), cat = try Catalogo(col.cartas), t0 = Date()
        let r = Simulacion.corre(cat, Int(op["-n"] ?? "20000")!, semilla: UInt64(op["-s"] ?? "1")!)
        informe(r, cat, Date().timeIntervalSince(t0))
        if let f = op["-o"] {
            try cat.fichas.indices.filter { r.cartas[$0].robada > 0 }.map { "\(cat.fichas[$0].carta.lema)\t\(String(format: "%.1f", r.cartas[$0].mejora * 100))\t\(String(format: "%.1f", r.cartas[$0].error * 100))" }.joined(separator: "\n").write(toFile: f, atomically: true, encoding: .utf8)
        }
    case "pantalla":
        let m = (op["-t"] ?? "393x852").split(separator: "x").compactMap { Double($0) }
        let vistasDemo: Set<String> = ["mazos", "editor", "datos", "coleccion"]
        setenv("BARAJA_DIARIO", NSTemporaryDirectory() + "baraja-pantalla-\(getpid())", 1); setenv("BARAJA_CALLADO", "1", 1)
        if let first = lemas.first, vistasDemo.contains(first) {
            setenv("BARAJA_VISTA", lemas.joined(separator: " "), 1)
        } else if lemas.first == "guia" {
            setenv("BARAJA_GUIA", lemas[1], 1)
        } else if lemas.first == "partida" {
            if op["--semilla"] == nil { setenv("BARAJA_GUIADO", "1", 1) } else { setenv("BARAJA_SEMILLA", op["--semilla"]!, 1) }
            setenv("BARAJA_MAGIC", "1", 0)
            if lemas.count > 1 { setenv("BARAJA_TURNO", lemas.dropFirst().joined(separator: " "), 1) }
        } else {
            setenv("BARAJA_DRAFT", lemas.joined(separator: " "), 1)
        }
        setenv("BARAJA_VENTANA", op["-t"] ?? "393x852", 1)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let taller = Taller()
        if let first = lemas.first, vistasDemo.contains(first) { taller.siembraDemo() }
        let w = NSWindow(contentRect: NSRect(x: -9000, y: -9000, width: m[0], height: m[1]), styleMask: .borderless, backing: .buffered, defer: false), h = NSHostingView(rootView: PartidaDePrueba(taller).frame(width: m[0], height: m[1]))
        w.contentView = h; w.orderBack(nil)
        try await Task.sleep(for: .seconds(Double(op["-s"] ?? "6")!))
        let r = h.bitmapImageRepForCachingDisplay(in: h.bounds)!; h.cacheDisplay(in: h.bounds, to: r)
        try guarda(r.cgImage!, op["-o"] ?? "out/pantalla.png")
    case "datos":
        let col = try Coleccion(dir), cat = try Catalogo(col.cartas)
        let diario = Diario(lemas.first.map { URL(fileURLWithPath: $0) })
        let st = Estadisticas(cat: cat, medidas: col.medidas, coleccion: diario.coleccion, drafts: diario.drafts, partidas: diario.partidas, respuestas: diario.respuestas, memoria: Memoria(diario.respuestas))
        print("Collection: \(st.coleccion.unicas)/\(st.coleccion.draftables) unique (\(st.coleccion.copias) copies, \(st.coleccion.gastadas) worn)")
        print("Matches: \(st.partidas.ganadas)-\(st.partidas.total - st.partidas.ganadas) (\(st.partidas.wr.map { String(format: "%.1f%%", $0 * 100) } ?? "—")) · Drafts: \(st.drafts.count)")
        for x in st.cartas.filter({ $0.gp > 0 || $0.vistas > 0 }).sorted(by: { ($0.gihWR ?? -1) > ($1.gihWR ?? -1) }).prefix(15) {
            let gih = x.gihWR.map { String(format: "%4.0f%%", $0 * 100) } ?? "   —"
            let alsa = x.alsa.map { String(format: "%4.1f", $0) } ?? "   —"
            let ata = x.ata.map { String(format: "%4.1f", $0) } ?? "   —"
            let sim = x.simIWD.map { String(format: "%+5.1f", $0) } ?? "    —"
            print("  \(x.carta.lema.padding(toLength: 12, withPad: " ", startingAt: 0)) Sim \(sim)  GIH \(gih) (\(x.gih))  ALSA \(alsa)  ATA \(ata)  GP \(x.gp)")
        }
    case "draft":
        let col = try Coleccion(dir), cat = try Catalogo(col.cartas), n = Int(op["-n"] ?? "200")!
        var t = Date(), m = Memoria(), cuantas = [String: Int](), fuera = 0, criaturas = 0, tierras = 0, vistas = [String: Int]()
        for i in 0..<n {
            if i % 12 == 0 { m = Memoria() }
            var d = Draft(cat, col.medidas, m, semilla: UInt64(i + 1), ahora: t), pide = 0
            while !d.acabado {
                for l in d.sobre { vistas[l, default: 0] += 1 }
                let l = d.sugiere(cat, col.medidas), c = cat[cat.indice[l]!].carta
                if let e = m.etapa(c, t) {
                    pide += 1
                    let cl = e == .reconoce ? Respuesta.reconoce : e == .palabra ? Respuesta.palabra : Respuesta.forma
                    m.anota(Respuesta(carta: l, clase: cl, pedida: l, dada: l, bien: pide % 5 != 0, deMemoria: e != .reconoce, intento: 1, frase: "", cuando: t))
                }
                d.toma(l, gastada: false, cat, col.medidas, m, ahora: t); t += 20
            }
            // Playing a match with the drafted deck graduates roughly half its spells (~11 distinct words).
            for l in Set(d.mazo.map { d.tomas[$0].lema }).sorted().prefix(11) {
                m.anota(Respuesta(carta: l, clase: Respuesta.jugada, pedida: l, dada: "", bien: true, deMemoria: false, intento: 1, frase: "", cuando: t))
            }
            if i < 12 { print("draft \(i + 1): \(d.vocabulario.count) words, \(d.nuevas.count) of them new, \(pide) asked for · \(d.mio(cat).colores.map(\.mundo).joined(separator: " + "))  ·  " + d.mazo.sorted().map { d.tomas[$0].lema }.joined(separator: " ")) }
            t += 86400
            for j in 0..<Draft.sillas - 1 {
                let k = d.suyo(j, cat, col.medidas), cs = k.colores.map { $0.rawValue }
                cuantas[cs.sorted().map { String(Mana.letras[$0]) }.joined(), default: 0] += 1
                for l in k.cartas { let f = cat[cat.indice[l]!]; if f.tipo == .Lugar { tierras += 1 } else { fuera += f.carta.colores.contains { !k.colores.contains($0) } ? 1 : 0; criaturas += f.tipo == .Criatura ? 1 : 0 } }
            }
        }
        let k = Double(n * 7)
        print("each rival deck: \(String(format: "%.1f creatures, %.1f places, %.2f words outside its two colors", Double(criaturas) / k, Double(tierras) / k, Double(fuera) / k))")
        print("colors: " + cuantas.sorted { $0.value > $1.value }.map { "\($0.key) \(Int((100 * Double($0.value) / k).rounded()))%" }.joined(separator: "  "))
        print("never seen: " + col.cartas.filter { Draft.sirve(cat[cat.indice[$0.lema]!]) && vistas[$0.lema] == nil }.map(\.lema).joined(separator: " "))
    case "ensayo":
        // Its answers are not the player's: they go to a folder of their own.
        setenv("BARAJA_DIARIO", NSTemporaryDirectory() + "baraja-ensayo-\(getpid())", 1)
        let r = await ensaya(Int(op["-n"] ?? "20")!), m = await ensaya(Int(op["-n"] ?? "20")! / 4, deMemoria: true), d = await ensayaDraft(max(1, Int(op["-n"] ?? "20")! / 5))
        for q in r.quejas + m.quejas + d { print(q) }
        print("\(r.ganadas) won, \(m.ganadas) by heart, \(r.quejas.count + m.quejas.count) complaints")
        if !r.quejas.isEmpty || !m.quejas.isEmpty || !d.isEmpty { exit(1) }
    case "guiado":
        setenv("BARAJA_DIARIO", NSTemporaryDirectory() + "baraja-guiado-\(getpid())", 1)
        await ensayaGuiado(1...UInt64(op["-n"] ?? "20")!, 20)
    case "gramatica":
        let col = try Coleccion(dir), cat = try Catalogo(col.cartas), n = Int(op["-n"] ?? "20000")!
        for (l, g) in [("everything", Gramatica.todas), ("no dos", [.siempre, .si]), ("no siempre", [.dos, .si]), ("no si", [.dos, .siempre]), ("none of them", [])] as [(String, Gramatica)] {
            let r = Simulacion.corre(cat, n, gramatica: g)
            print("against a rival who has \(l): \(String(format: "%.1f", 100 * Double(r.ganaA) / Double(r.partidas)))% ±\(String(format: "%.1f", 50 / Double(r.partidas).squareRoot()))")
        }
    case "duelo":
        let col = try Coleccion(dir), cat = try Catalogo(col.cartas), pares = Int(op["-n"] ?? "50")!
        let maestro = Rival(.maestro), dificil = Rival(.difícil)
        var ganaM = 0, total = 0, decisionesM = 0, tiempoM = 0.0, maxMs = 0.0
        for s in 1...pares {
            let m0 = Simulacion(cat).mazo(Mana(rawValue: s % 5)!, Mana(rawValue: (s + 2) % 5)!, semilla: UInt64(s * 17))
            let m1 = Simulacion(cat).mazo(Mana(rawValue: (s + 1) % 5)!, Mana(rawValue: (s + 3) % 5)!, semilla: UInt64(s * 31 + 7))
            for lado in 0...1 {
                let rs = lado == 0 ? [maestro, dificil] : [dificil, maestro]
                var p = Partida(cat, lado == 0 ? [m0, m1] : [m1, m0], empieza: lado, semilla: UInt64(s * 97 + lado))
                var pasos = 0
                while pasos < 1500, p.turno < 80 {
                    if case .fin(let g) = p.espera {
                        if let g { total += 1; if g == lado { ganaM += 1 } }
                        break
                    }
                    let d = p.decide
                    if d == lado {
                        let t0 = Date()
                        let a = rs[d].decide(p)
                        let dt = Date().timeIntervalSince(t0) * 1000
                        decisionesM += 1; tiempoM += dt; if dt > maxMs { maxMs = dt }
                        p.haz(a)
                    } else {
                        p.haz(rs[d].decide(p))
                    }
                    pasos += 1
                }
            }
        }
        let wr = 100.0 * Double(ganaM) / Double(max(1, total))
        let err = 50.0 / Double(max(1, total)).squareRoot()
        print("maestro vs difícil: \(ganaM)/\(total) (\(String(format: "%.1f", wr))% ±\(String(format: "%.1f", err))%) · avg \(String(format: "%.2f", tiempoM / Double(max(1, decisionesM)))) ms/decision (max \(String(format: "%.1f", maxMs)) ms)")
    case "voz": try ordenVoz(lemas, op)
    case "web": try Web(Coleccion(dir), dibujos: dir, sale: op["-o"] ?? "out/web").hazTodo()
    default: print(uso)
    }
} catch { FileHandle.standardError.write("\(error)\n".data(using: .utf8)!); exit(1) }
