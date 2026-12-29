import CoreGraphics
import Foundation

/// A swing: out and back once per loop, by `dx`, `dy` and `giro` degrees about (`cx`, `cy`), on the 400 × 300 canvas.
public struct Vaiven: Sendable, Hashable, Codable {
    public var dx: CGFloat, dy: CGFloat, giro: CGFloat, cx: CGFloat, cy: CGFloat, fase: CGFloat
    /// Where it has carried things at phase `t` of the loop. `fuerza` runs from 0, at rest, to 1, the full swing.
    public func transforma(_ t: Double, fuerza: CGFloat = 1) -> CGAffineTransform {
        let k = fuerza * CGFloat(sin(2 * .pi * (t + Double(fase))))
        return CGAffineTransform(translationX: -cx, y: -cy).concatenating(.init(rotationAngle: k * giro * .pi / 180)).concatenating(.init(translationX: cx + k * dx, y: cy + k * dy))
    }
    /// The same swing seen from outside a transformed group.
    func en(_ m: CGAffineTransform) -> Vaiven {
        let c = CGPoint(x: cx, y: cy).applying(m), d = CGSize(width: dx, height: dy).applying(m)
        return Vaiven(dx: d.width, dy: d.height, giro: m.a * m.d - m.b * m.c < 0 ? -giro : giro, cx: c.x, cy: c.y, fase: fase)
    }
}

/// A piece of a picture that moves as one, like a part of a paper puppet: painted once, at rest.
public struct Figurilla: Sendable {
    public let imagen: CGImage
    /// Where it lies on the 400 × 300 canvas.
    public let marco: CGRect
    /// The swings that carry it, the innermost last. None if it stays still.
    public let vaivenes: [Vaiven]
    public func transforma(_ t: Double, fuerza: CGFloat = 1) -> CGAffineTransform {
        vaivenes.reversed().reduce(.identity) { $0.concatenating($1.transforma(t, fuerza: fuerza)) }
    }
}

/// A picture: a small SVG dialect, drawn by the set's painter. See ARTE.md.
public struct Arte: Sendable {
    public static let ancho: CGFloat = 400, alto: CGFloat = 300
    public enum Capa: String, CaseIterable, Sendable { case fondo, figura }

    struct Nodo: Sendable { var tag: String; var a: [String: String]; var hijos: [Nodo] = [] }
    let raiz: Nodo

    public init(_ datos: Data) throws {
        let l = Lector(), x = XMLParser(data: datos)
        x.delegate = l
        guard x.parse(), let r = l.raiz else { throw Fallo("bad SVG, line \(x.lineNumber): \(x.parserError?.localizedDescription ?? "empty")") }
        raiz = r
        for h in r.hijos where h.tag != "g" || Capa(rawValue: h.a["id"] ?? "") == nil {
            throw Fallo("top level holds only <g id=\"fondo\"> and <g id=\"figura\">, found <\(h.tag)>")
        }
    }

    /// Whether anything in the layer moves.
    public func seMueve(_ capa: Capa) -> Bool {
        func mueve(_ n: Nodo) -> Bool { n.a["mueve"] != nil || n.hijos.contains(where: mueve) }
        return raiz.hijos.contains { $0.a["id"] == capa.rawValue && mueve($0) }
    }

    private final class Lector: NSObject, XMLParserDelegate {
        var pila: [Nodo] = [], raiz: Nodo?
        func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) { pila.append(Nodo(tag: e, a: a)) }
        func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
            let n = pila.removeLast(); if pila.isEmpty { raiz = n } else { pila[pila.count - 1].hijos.append(n) }
        }
    }

    /// Paints one layer, or both. `t` in [0, 1) is the phase of the motion loop.
    public func pinta(_ capa: Capa? = nil, escala: CGFloat = 2, t: Double = 0, desgaste: Double = 0.3) throws -> CGImage {
        let ctx = try Self.hoja(escala), pintor = Fresco(ctx: ctx, t: t)
        for n in raiz.hijos where capa == nil || n.a["id"] == capa!.rawValue { try pintor.nodo(n, .identity, [:]) }
        Fresco.envejece(ctx, escala: escala, desgaste: desgaste)
        return ctx.makeImage()!
    }

    /// The layer taken apart into the pieces that move, from back to front. Putting them back at any moment of the
    /// loop gives what `pinta` paints then, so a screen can move them as often as it can draw.
    public func figurillas(_ capa: Capa, escala: CGFloat = 2, desgaste: Double = 0.3) throws -> [Figurilla] {
        var hojas: [(CGContext, [Vaiven])] = []
        let pintor = Fresco(ctx: try Self.hoja(1), t: 0)
        pintor.hoja = { v in let c = try! Self.hoja(escala); hojas.append((c, v)); return c }
        for n in raiz.hijos where n.a["id"] == capa.rawValue { try pintor.nodo(n, .identity, [:]) }
        return hojas.compactMap { ctx, v in
            Fresco.envejece(ctx, escala: escala, desgaste: desgaste)
            guard let r = Self.ocupado(ctx) else { return nil }
            return Figurilla(imagen: Self.recorta(ctx, r), marco: CGRect(x: r.minX / escala, y: r.minY / escala, width: r.width / escala, height: r.height / escala), vaivenes: v)
        }
    }
    /// A copy of part of a sheet. `CGImage.cropping` would keep the whole sheet in memory.
    private static func recorta(_ ctx: CGContext, _ r: CGRect) -> CGImage {
        let c = CGContext(data: nil, width: Int(r.width), height: Int(r.height), bitsPerComponent: 8, bytesPerRow: 0, space: ctx.colorSpace!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(ctx.makeImage()!.cropping(to: r)!, in: CGRect(origin: .zero, size: r.size))
        return c.makeImage()!
    }
    /// The smallest rectangle of pixels that holds everything painted.
    private static func ocupado(_ ctx: CGContext) -> CGRect? {
        let w = ctx.width, h = ctx.height, fila = ctx.bytesPerRow, p = ctx.data!.assumingMemoryBound(to: UInt8.self)
        var x0 = w, x1 = -1, y0 = h, y1 = -1
        for y in 0..<h { for x in 0..<w where p[y * fila + x * 4 + 3] != 0 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        return x1 < 0 ? nil : CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
    private static func hoja(_ escala: CGFloat) throws -> CGContext {
        let w = Int(Self.ancho * escala), h = Int(Self.alto * escala)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw Fallo("no bitmap") }
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: escala, y: -escala)
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        return ctx
    }
}
