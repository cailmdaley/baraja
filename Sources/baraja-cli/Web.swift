import Baraja
import BarajaVista
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The site's pictures and data: for every card its wall and its figures apart, the pieces that move
/// on one sheet, a picture for link previews, and a page of its own; for all of them, `cartas.json` and a sheet of faces.
/// Pictures are AVIF, written by `avifenc`. One that is newer than its drawing is kept.
struct Web {
    static let sitio = "https://cailmdaley.github.io/baraja/"
    /// `sale` is the site; `cosas` is its folder `_`, which holds everything that isn't a page, so that any word can be an address.
    let col: Coleccion, sale: URL, cosas: URL, dibujos: URL, taller: URL
    let fm = FileManager.default

    init(_ col: Coleccion, dibujos: URL, sale: String) throws {
        self.col = col; self.dibujos = dibujos; self.sale = URL(fileURLWithPath: sale); cosas = self.sale.appendingPathComponent("_")
        taller = fm.temporaryDirectory.appendingPathComponent("baraja-web-\(getpid())")
        for d in ["arte", "piezas", "muros", "enlace"] { try fm.createDirectory(at: cosas.appendingPathComponent(d), withIntermediateDirectories: true) }
        try fm.createDirectory(at: taller, withIntermediateDirectories: true)
    }

    /// The word as it goes in an address: "dragón" is dragon.
    static func ruta(_ c: Carta) -> String { c.lema.folding(options: .diacriticInsensitive, locale: nil) }

    func hazTodo() throws {
        defer { try? fm.removeItem(at: taller) }
        try muros()
        for (i, c) in col.cartas.enumerated() {
            try autoreleasepool { if try pinta(c) { print("\(i + 1)/\(col.cartas.count) \(c.lema)") } }
        }
        try caras()
        try datos()
        try paginas()
    }

    // MARK: pictures

    private func png(_ i: CGImage, _ n: String) throws -> String {
        let u = taller.appendingPathComponent(n)
        guard let d = CGImageDestinationCreateWithURL(u as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw Fallo("cannot write \(n)") }
        CGImageDestinationAddImage(d, i, nil)
        guard CGImageDestinationFinalize(d) else { throw Fallo("cannot write \(n)") }
        return u.path
    }
    private func avif(_ i: CGImage, _ n: String, q: Int) throws {
        let p = Process(), nada = FileHandle.nullDevice
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["avifenc", "-j", "4", "-s", "4", "-y", "420", "-q", "\(q)", "--qalpha", "\(q)", try png(i, "i.png"), cosas.appendingPathComponent(n).path]
        p.standardOutput = nada; p.standardError = nada
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Fallo("avifenc failed on \(n); is it installed? brew install libavif") }
    }
    private func fresco(_ n: String, que u: URL) -> Bool {
        func f(_ u: URL) -> Date? { try? fm.attributesOfItem(atPath: u.path)[.modificationDate] as? Date }
        guard let a = f(cosas.appendingPathComponent(n)), let b = f(u) else { return false }
        return a > b
    }

    private func pinta(_ c: Carta) throws -> Bool {
        let r = Self.ruta(c), ultimo = "enlace/\(r).jpg"
        if fresco(ultimo, que: dibujos.appendingPathComponent("\(c.lema).svg")) { return false }
        let a = try col.arte(c), (fondo, figura) = (try a.pinta(.fondo), try a.pinta(.figura))
        try avif(fondo, "arte/\(r)-fondo.avif", q: 52)
        try avif(figura, "arte/\(r)-figura.avif", q: 52)
        try piezas(a, r)
        try jpeg(junta([fondo, figura], 800, 600), ultimo)
        return true
    }

    /// One moving piece: where it is on the sheet, in pixels, where it goes on the 400 × 300 picture, and its swings, outermost first.
    private struct Pieza: Encodable { let hoja: [Int], marco: [Double], vaivenes: [[Double]] }
    /// The pieces of the layers that move, laid in rows on one sheet, with a list that says how to put them back.
    private func piezas(_ a: Arte, _ r: String) throws {
        let capas = try Arte.Capa.allCases.filter(a.seMueve).map { ($0, try a.figurillas($0, escala: 2)) }
        let todas = capas.flatMap(\.1), ancho = max(800, todas.map(\.imagen.width).max() ?? 0) + 2
        var sitio = [CGPoint](repeating: .zero, count: todas.count), x = 0, y = 0, fila = 0
        for i in todas.indices.sorted(by: { todas[$0].imagen.height > todas[$1].imagen.height }) {
            let m = todas[i].imagen
            if x + m.width + 2 > ancho { x = 0; y += fila; fila = 0 }
            sitio[i] = CGPoint(x: x, y: y); x += m.width + 2; fila = max(fila, m.height + 2)
        }
        let alto = y + fila, c = CGContext(data: nil, width: ancho, height: alto, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for (f, p) in zip(todas, sitio) { c.draw(f.imagen, in: CGRect(x: p.x, y: CGFloat(alto - f.imagen.height) - p.y, width: CGFloat(f.imagen.width), height: CGFloat(f.imagen.height))) }
        try avif(c.makeImage()!, "piezas/\(r).avif", q: 50)
        func n(_ v: CGFloat) -> Double { (Double(v) * 100).rounded() / 100 }
        var k = 0, lista: [String: [Pieza]] = [:]
        for (capa, fs) in capas { lista[capa.rawValue] = fs.map { f in
            defer { k += 1 }
            return Pieza(hoja: [Int(sitio[k].x), Int(sitio[k].y), f.imagen.width, f.imagen.height], marco: [f.marco.minX, f.marco.minY, f.marco.width, f.marco.height].map(n), vaivenes: f.vaivenes.map { [$0.dx, $0.dy, $0.giro, $0.cx, $0.cy, $0.fase].map(n) })
        } }
        try JSONEncoder().encode(lista).write(to: cosas.appendingPathComponent("piezas/\(r).json"))
    }
    private func junta(_ capas: [CGImage], _ w: Int, _ h: Int) -> CGImage {
        let x = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        x.interpolationQuality = .high
        let ancho = CGFloat(h) * 4 / 3, r = CGRect(x: (CGFloat(w) - ancho) / 2, y: 0, width: ancho, height: CGFloat(h))
        for i in capas { x.draw(i, in: r) }
        return x.makeImage()!
    }
    private func jpeg(_ i: CGImage, _ n: String) throws {
        guard let d = CGImageDestinationCreateWithURL(cosas.appendingPathComponent(n) as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { throw Fallo("cannot write \(n)") }
        CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: 0.72] as CFDictionary)
        guard CGImageDestinationFinalize(d) else { throw Fallo("cannot write \(n)") }
    }

    /// The painted walls behind the cards, and those of the page, whose edges meet.
    private func muros() throws {
        for m in ["blanco", "azul", "negro", "rojo", "verde", "granate", "ocre", "piedra"] where !fm.fileExists(atPath: cosas.appendingPathComponent("muros/\(m).avif").path) {
            try avif(Muro.pinta(m, ancho: 360, alto: 520, semilla: 5), "muros/\(m).avif", q: 45)
        }
        for m in ["yeso", "noche", "granate", "ocre", "azul", "verde"] where !fm.fileExists(atPath: cosas.appendingPathComponent("muros/pared-\(m).avif").path) {
            try avif(sinJunta(Muro.pinta(m, ancho: 760, alto: 760, escala: 1.5, semilla: 9, desgaste: 0), 160), "muros/pared-\(m).avif", q: 40)
        }
    }
    /// Fades the last `m` pixels of each side into the first, so that copies laid side by side show no seam.
    private func sinJunta(_ i: CGImage, _ m: Int) -> CGImage {
        let w = i.width, n = w - m, fila = w * 4, x = CGContext(data: nil, width: w, height: w, bitsPerComponent: 8, bytesPerRow: fila, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        x.draw(i, in: CGRect(x: 0, y: 0, width: w, height: w))
        let d = x.data!.assumingMemoryBound(to: UInt8.self)
        func funde(_ a: Int, _ b: Int, _ k: Int) { for c in 0..<3 { d[a + c] = UInt8((Int(d[a + c]) * k + Int(d[b + c]) * (m - k)) / m) } }
        for y in 0..<w { for k in 0..<m { funde(y * fila + k * 4, y * fila + (k + n) * 4, k) } }
        for k in 0..<m { for q in 0..<w { funde(k * fila + q * 4, (k + n) * fila + q * 4, k) } }
        return x.makeImage()!.cropping(to: CGRect(x: 0, y: 0, width: n, height: n))!
    }

    /// Every picture in small and square, ten to a row in the order of `cartas.json`.
    private func caras() throws {
        let l = 88, filas = (col.cartas.count + 9) / 10
        let x = CGContext(data: nil, width: l * 10, height: l * filas, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        x.interpolationQuality = .high
        for (i, c) in col.cartas.enumerated() {
            let a = try col.arte(c)
            x.draw(junta([try a.pinta(escala: 0.6)], l, l), in: CGRect(x: i % 10 * l, y: (filas - 1 - i / 10) * l, width: l, height: l))
        }
        try avif(x.makeImage()!, "caras.avif", q: 55)
        // One word as it is forgotten.
        let m = col.cartas.first { $0.lema == "abuela" }!
        for (i, w) in [0, 0.45, 0.75, 1].enumerated() {
            try jpeg(junta([col.arte(m).pinta(escala: 1.5, desgaste: w)], 600, 450), "enlace/olvido-\(i).jpg")
        }
    }

    // MARK: words

    private struct Ficha: Encodable {
        let lema, ruta, titulo, clase, tipo, lineaTipo, en, coste, color, rareza, estante: String
        let subtipo, da: String?
        let rapida: Bool
        let numero, rango: Int
        let fuerza, resistencia: Int?
        let formas: [String]
        let regla, sabor: Texto
        let historia: String?
        let medida, error: Double?
    }
    private func datos() throws {
        let historias = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: URL(fileURLWithPath: "web/historias.json")))
        let errores = Dictionary(uniqueKeysWithValues: try String(contentsOf: dibujos.appendingPathComponent("medidas.tsv"), encoding: .utf8).split(separator: "\n").map { l in let c = l.split(separator: "\t"); return (String(c[0]), Double(c[2])!) })
        let fs = col.cartas.map { c -> Ficha in
            if c.sabor.contexto != nil, historias[c.lema] == nil { print("\(c.lema): no story in Spanish in web/historias.json") }
            return Ficha(lema: c.lema, ruta: Self.ruta(c), titulo: c.titulo, clase: c.clase, tipo: c.tipo, lineaTipo: c.lineaTipo, en: c.en, coste: c.coste.description, color: Marco.color(c),
                         rareza: c.rareza.nombre, estante: c.ficha == true ? "fichas" : c.tipo == "Gramática" ? "gramática" : c.esLugar ? "lugares" : c.colores.first?.nombre ?? "cosas",
                         subtipo: c.subtipo, da: c.da, rapida: c.rapida == true, numero: c.numero, rango: c.rango, fuerza: c.fuerza, resistencia: c.resistencia, formas: c.formas,
                         regla: c.regla, sabor: c.sabor, historia: historias[c.lema], medida: col.medidas[c.lema], error: errores[c.lema])
        }
        let e = JSONEncoder(); e.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
        try e.encode(fs).write(to: cosas.appendingPathComponent("cartas.json"))
    }

    /// `web/index.html` is the whole site. Each card gets a copy whose link preview shows that card; the script opens it.
    private func paginas() throws {
        let molde = try String(contentsOf: URL(fileURLWithPath: "web/index.html"), encoding: .utf8)
        func limpia(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\"", with: "&quot;") }
        func pagina(_ raiz: String, _ ruta: String, _ titulo: String, _ que: String, _ imagen: String) throws {
            var h = molde
            for (k, v) in ["raiz": raiz, "url": Self.sitio + ruta, "titulo": limpia(titulo), "descripcion": limpia(que), "imagen": Self.sitio + imagen] { h = h.replacingOccurrences(of: "{{\(k)}}", with: v) }
            let d = sale.appendingPathComponent(ruta); try fm.createDirectory(at: d, withIntermediateDirectories: true)
            try h.write(to: d.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        }
        try pagina("", "", "Baraja", "Un juego de cartas para aprender español. Una carta es una palabra, una jugada es una frase, y lo que dices, pasa.", "_/portada.jpg")
        for c in col.cartas { try pagina("../", Self.ruta(c) + "/", "\(c.titulo) · Baraja", c.regla.es, "_/enlace/\(Self.ruta(c)).jpg") }
    }
}
