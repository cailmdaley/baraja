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

let uso = """
baraja arte  [lema…] [-o out/arte.png] [--dir Cartas]   the pictures alone, as one sheet (SVG files in --dir need no JSON)
baraja cartas [lema…] [-o out/cartas.png]              the finished cards
baraja revisa                                           checks every card: picture, text, forms, sources
baraja fases lema    [-o out/fases.png]                 the motion loop of one picture, frame by frame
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
            let p = try Pintura(col.arte(c), viva: false)
            let r = ImageRenderer(content: CartaView(c, p)); r.scale = 2
            guard let i = r.cgImage else { throw Fallo("\(c.lema): no image") }
            return i
        } }
        try guarda(hoja(im, columnas: im.count == 1 ? 1 : 4, ancho: im.count <= 4 ? 720 : 480), op["-o"] ?? "out/cartas.png")
    case "revisa":
        let col = try Coleccion(dir); var malas = 0
        for c in col.cartas {
            var q: [String] = []
            do { _ = try col.arte(c).pinta(escala: 0.25) } catch { q.append("picture: \(error)") }
            if c.sabor.fuente == nil { q.append("flavor text has no source") }
            if ["nombre", "verbo", "adjetivo"].contains(c.clase), c.formas.count < 2 { q.append("no forms") }
            if (c.tipo == "Criatura") != (c.fuerza != nil && c.resistencia != nil) { q.append("creatures, and only creatures, have strength") }
            malas += q.isEmpty ? 0 : 1; print(q.isEmpty ? "✓" : "✗", c.lema, q.joined(separator: "; "))
        }
        if Set(col.cartas.map(\.numero)).count != col.cartas.count { throw Fallo("two cards share a number") }
        if malas > 0 { exit(1) }
    default: print(uso)
    }
} catch { FileHandle.standardError.write("\(error)\n".data(using: .utf8)!); exit(1) }
