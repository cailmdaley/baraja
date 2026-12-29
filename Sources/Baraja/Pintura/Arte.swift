import CoreGraphics
import Foundation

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
        let w = Int(Self.ancho * escala), h = Int(Self.alto * escala)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw Fallo("no bitmap") }
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: escala, y: -escala)
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        let pintor = Fresco(ctx: ctx, t: t)
        for n in raiz.hijos where capa == nil || n.a["id"] == capa!.rawValue { try pintor.nodo(n, .identity, [:]) }
        Fresco.envejece(ctx, escala: escala, desgaste: desgaste)
        return ctx.makeImage()!
    }
}
