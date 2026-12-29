import CoreGraphics
import Foundation

/// The painter of the first set: Romanesque wall painting. Flat earth colors, a thick
/// uneven outline, one band of shade and one of light per shape, worn plaster over all.
final class Fresco {
    static let paleta: [String: UInt32] = [
        "tinta": 0x2a1c17, "negro": 0x332b2a, "blanco": 0xf1e7d0, "yeso": 0xe6d8b8, "gris": 0x8f887b, "piedra": 0xb9ad94,
        "rojo": 0xad3b2a, "granate": 0x6f2523, "rosa": 0xd18e74, "carne": 0xe9c6a0,
        "ocre": 0xcf9436, "amarillo": 0xe8c05c, "pardo": 0x8b5a34, "tierra": 0x5f3d28,
        "azul": 0x3d6488, "celeste": 0x93b4b8, "noche": 0x22344f, "verde": 0x5f7e58, "oliva": 0x8c8a48,
    ]
    private(set) var ctx: CGContext
    let t: Double
    private var n = 0
    init(ctx: CGContext, t: Double) { self.ctx = ctx; self.t = t }

    static func rgb(_ s: String) throws -> (CGFloat, CGFloat, CGFloat) {
        guard let v = paleta[s] else { throw Fallo("unknown pigment \"\(s)\"; have \(paleta.keys.sorted().joined(separator: " "))") }
        return (CGFloat(v >> 16 & 255) / 255, CGFloat(v >> 8 & 255) / 255, CGFloat(v & 255) / 255)
    }
    static func color(_ s: String, _ alfa: CGFloat = 1, luz: CGFloat = 0) throws -> CGColor {
        let c = try rgb(s)
        func f(_ x: CGFloat) -> CGFloat { luz >= 0 ? x + (1 - x) * luz : x * (1 + luz) }
        return CGColor(srgbRed: f(c.0), green: f(c.1), blue: f(c.2), alpha: alfa)
    }

    /// Attributes a group hands down to what it holds.
    private static let hereda = ["fill", "stroke", "stroke-width", "patron", "tono", "sombra", "paso"]

    /// When set, nothing is moved: each run of shapes that swing together goes to its own sheet, asked for here.
    var hoja: (([Vaiven]) -> CGContext)?
    private var enHoja: [Vaiven]?

    func nodo(_ nd: Arte.Nodo, _ m0: CGAffineTransform, _ h0: [String: String], _ v0: [Vaiven] = []) throws {
        let a = h0.merging(nd.a.filter { Self.hereda.contains($0.key) }) { $1 }
        var m = m0, vs = v0
        if let s = nd.a["transform"] { m = try transforma(s).concatenating(m) }
        if let s = nd.a["mueve"] {
            // mueve="dx dy giro cx cy [fase]": swings once per loop about its drawn position.
            let v = Trazo.numeros(s)
            guard v.count >= 5 else { throw Fallo("mueve wants \"dx dy giro cx cy [fase]\", got \"\(s)\"") }
            let local = Vaiven(dx: v[0], dy: v[1], giro: v[2], cx: v[3], cy: v[4], fase: v.count > 5 ? v[5] : 0)
            if hoja != nil { vs.append(local.en(m)) } else { m = local.transforma(t).concatenating(m) }
        }
        if let hoja, nd.tag != "g", enHoja != vs { ctx = hoja(vs); enHoja = vs }
        func x(_ k: String) -> CGFloat { nd.a[k].flatMap(Double.init).map { CGFloat($0) } ?? 0 }
        switch nd.tag {
        case "g":
            for h in nd.hijos { try nodo(h, m, a, vs) }
        case "path":
            try forma(Trazo.camino(nd.a["d"] ?? ""), m, a, nd.a)
        case "circle":
            try forma(CGPath(ellipseIn: CGRect(x: x("cx") - x("r"), y: x("cy") - x("r"), width: 2 * x("r"), height: 2 * x("r")), transform: nil), m, a, nd.a)
        case "ellipse":
            try forma(CGPath(ellipseIn: CGRect(x: x("cx") - x("rx"), y: x("cy") - x("ry"), width: 2 * x("rx"), height: 2 * x("ry")), transform: nil), m, a, nd.a)
        case "rect":
            let r = CGRect(x: x("x"), y: x("y"), width: x("width"), height: x("height")), rx = min(x("rx"), r.width / 2, r.height / 2)
            try forma(rx > 0 ? CGPath(roundedRect: r, cornerWidth: rx, cornerHeight: rx, transform: nil) : CGPath(rect: r, transform: nil), m, a, nd.a)
        case "polygon", "polyline":
            let v = Trazo.numeros(nd.a["points"] ?? ""), p = CGMutablePath()
            p.addLines(between: stride(from: 0, to: v.count - 1, by: 2).map { CGPoint(x: v[$0], y: v[$0 + 1]) })
            if nd.tag == "polygon" { p.closeSubpath() }
            try forma(p, m, a, nd.a)
        case "line":
            let p = CGMutablePath(); p.move(to: CGPoint(x: x("x1"), y: x("y1"))); p.addLine(to: CGPoint(x: x("x2"), y: x("y2")))
            try forma(p, m, a, nd.a)
        case "banda": try banda(y: x("y"), alto: x("h"), a["fill"] ?? "ocre")
        case "ojo": try ojo(CGPoint(x: x("x"), y: x("y")), x("r"), mira: Trazo.numeros(nd.a["mira"] ?? "0 0"), iris: nd.a["iris"], m)
        default: throw Fallo("unknown element <\(nd.tag)>")
        }
    }

    private func transforma(_ s: String) throws -> CGAffineTransform {
        var m = CGAffineTransform.identity
        for parte in s.split(separator: ")") {
            let q = parte.split(separator: "(")
            guard q.count == 2 else { throw Fallo("bad transform \(s)") }
            let v = Trazo.numeros(String(q[1])), f: CGAffineTransform
            switch q[0].trimmingCharacters(in: .whitespaces) {
            case "translate": f = .init(translationX: v[0], y: v.count > 1 ? v[1] : 0)
            case "scale": f = .init(scaleX: v[0], y: v.count > 1 ? v[1] : v[0])
            case "rotate":
                let c = v.count > 2 ? CGPoint(x: v[1], y: v[2]) : .zero
                f = CGAffineTransform(translationX: -c.x, y: -c.y).concatenating(.init(rotationAngle: v[0] * .pi / 180)).concatenating(.init(translationX: c.x, y: c.y))
            default: throw Fallo("unknown transform \(q[0])")
            }
            m = f.concatenating(m)
        }
        return m
    }

    // MARK: shapes

    private func forma(_ p0: CGPath, _ m: CGAffineTransform, _ a: [String: String], _ propio: [String: String]) throws {
        n += 1
        var mm = m
        guard let p = p0.copy(using: &mm) else { return }
        let ls = Trazo.tiembla(Trazo.lineas(p), 2.2, 7), cam = Trazo.camino(ls), caja = cam.boundingBox
        let relleno = a["fill"] ?? "none"
        if relleno != "none" {
            let varia = CGFloat(Ruido.celda(n, 3, 11) - 0.5) * 0.08
            ctx.addPath(cam); ctx.setFillColor(try Self.color(relleno, luz: varia)); ctx.fillPath()
            ctx.saveGState(); ctx.addPath(cam); ctx.clip()
            if let pat = a["patron"], pat != "none" { try patron(pat, caja, a["tono"], CGFloat(Double(a["paso"] ?? "") ?? 0)) }
            let s = CGFloat(Double(a["sombra"] ?? "") ?? Double(min(9, min(caja.width, caja.height) * 0.13)))
            if s > 0.5 {
                func media(_ d: CGFloat, _ c: CGColor) {
                    var tr = CGAffineTransform(translationX: -d, y: -d * 0.9)
                    ctx.addRect(caja.insetBy(dx: -40, dy: -40)); ctx.addPath(cam.copy(using: &tr)!); ctx.setFillColor(c); ctx.fillPath(using: .evenOdd)
                }
                media(s, try Self.color("tierra", 0.34)); media(-s * 0.55, try Self.color("blanco", 0.38))
            }
            ctx.restoreGState()
        }
        let raya = a["stroke"] ?? "tinta", g = CGFloat(Double(a["stroke-width"] ?? "") ?? 3.2)
        if raya != "none" { try contorno(ls, raya, g) }
        if let c = propio["perlas"] { try perlas(ls, c, CGFloat(Double(propio["perla"] ?? "") ?? 2)) }
    }

    /// A brush line whose width swells and thins.
    private func contorno(_ ls: [Trazo.Linea], _ c: String, _ g: CGFloat) throws {
        ctx.setStrokeColor(try Self.color(c))
        for l in ls {
            let q = l.puntos, total = q.count
            for i in 1..<total {
                let p = q[i], v = Ruido.valor(Double(p.x) / 17, Double(p.y) / 17, 90)
                var w = g * CGFloat(0.65 + 0.7 * v)
                if !l.cerrada, total > 6 { let e = CGFloat(min(i, total - i)) / 5; w *= min(1, 0.45 + 0.55 * e) }
                ctx.setLineWidth(w); ctx.move(to: q[i - 1]); ctx.addLine(to: p); ctx.strokePath()
            }
        }
    }

    private func perlas(_ ls: [Trazo.Linea], _ c: String, _ r: CGFloat) throws {
        ctx.setFillColor(try Self.color(c))
        for l in ls {
            var falta: CGFloat = 0
            for i in 1..<l.puntos.count {
                let p = l.puntos[i], o = l.puntos[i - 1]; falta -= hypot(p.x - o.x, p.y - o.y)
                if falta <= 0 { ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)); falta = r * 3.6 }
            }
        }
    }

    /// A horizontal zone of color across the wall, with a white fillet on top.
    private func banda(y: CGFloat, alto: CGFloat, _ c: String) throws {
        let p = CGPath(rect: CGRect(x: -10, y: y, width: Arte.ancho + 20, height: alto), transform: nil)
        ctx.addPath(Trazo.camino(Trazo.tiembla(Trazo.lineas(p), 3, 7))); ctx.setFillColor(try Self.color(c)); ctx.fillPath()
        guard y > 0 else { return }
        let l = CGMutablePath(); l.move(to: CGPoint(x: -10, y: y)); l.addLine(to: CGPoint(x: Arte.ancho + 10, y: y))
        let ls = Trazo.tiembla(Trazo.lineas(l), 3, 7)
        try contorno(ls, "tinta", 4.5); try contorno(ls, "blanco", 2)
    }

    /// The staring Romanesque eye.
    private func ojo(_ c: CGPoint, _ r: CGFloat, mira: [CGFloat], iris: String?, _ m: CGAffineTransform) throws {
        func o(_ d: String, _ f: String, _ g: CGFloat) throws {
            try forma(Trazo.camino(d), m, ["fill": f, "stroke": g > 0 ? "tinta" : "none", "stroke-width": "\(g)", "sombra": "0"], [:])
        }
        func d(_ k: CGFloat, _ px: CGFloat = 0, _ py: CGFloat = 0) -> String { "M\(c.x + px - k) \(c.y + py)a\(k) \(k) 0 1 1 \(2 * k) 0a\(k) \(k) 0 1 1 \(-2 * k) 0z" }
        try o("M\(c.x - 1.5 * r) \(c.y)Q\(c.x) \(c.y - 1.55 * r) \(c.x + 1.5 * r) \(c.y)Q\(c.x) \(c.y + 1.35 * r) \(c.x - 1.5 * r) \(c.y)z", "blanco", max(1.4, r * 0.28))
        let px = (mira.first ?? 0) * r * 0.6, py = (mira.count > 1 ? mira[1] : 0) * r * 0.35
        if let iris { try o(d(r * 0.62, px, py), iris, 0.8) }
        try o(d(r * (iris == nil ? 0.5 : 0.32), px, py), "tinta", 0)
    }

    // MARK: brush patterns

    private func patron(_ s: String, _ b: CGRect, _ tono: String?, _ paso0: CGFloat) throws {
        func raya(_ c: String, _ g: CGFloat, _ alfa: CGFloat = 0.6) throws { ctx.setStrokeColor(try Self.color(tono ?? c, alfa)); ctx.setLineWidth(g) }
        func az(_ i: Int, _ j: Int, _ k: Int) -> CGFloat { CGFloat(Ruido.celda(i, j, k)) - 0.5 }
        func rejilla(_ dx: CGFloat, _ dy: CGFloat, _ f: (CGFloat, CGFloat, Int, Int) -> Void) {
            var j = 0, y = b.minY
            while y < b.maxY + dy { var i = 0, x = b.minX - (j % 2 == 0 ? 0 : dx / 2); while x < b.maxX + dx { f(x, y, i, j); x += dx; i += 1 }; y += dy; j += 1 }
        }
        let p = paso0
        switch s {
        case "pelo":
            let k = p > 0 ? p : 9; try raya("tinta", 1.3)
            rejilla(k, k * 0.8) { x, y, i, j in let u = x + az(i, j, 1) * k * 0.6, v = y + az(i, j, 2) * k * 0.5
                ctx.move(to: CGPoint(x: u, y: v)); ctx.addQuadCurve(to: CGPoint(x: u + k * 0.65, y: v + k * 0.35), control: CGPoint(x: u + k * 0.4, y: v - k * 0.05)) }
            ctx.strokePath()
        case "escamas", "plumas":
            let k = p > 0 ? p : 12, largo = s == "plumas" ? k * 1.5 : k * 0.8; try raya("tinta", 1.4, 0.7)
            rejilla(k, largo * 0.62) { x, y, _, _ in ctx.move(to: CGPoint(x: x - k / 2, y: y)); ctx.addCurve(to: CGPoint(x: x + k / 2, y: y), control1: CGPoint(x: x - k / 2, y: y + largo), control2: CGPoint(x: x + k / 2, y: y + largo)) }
            ctx.strokePath()
        case "pliegues":
            let k = p > 0 ? p : 13; try raya("tinta", 1.9, 0.6); var x = b.minX + k * 0.6, i = 0
            while x < b.maxX { let c = az(i, 0, 4) * k; ctx.move(to: CGPoint(x: x, y: b.minY + b.height * (0.1 + 0.2 * (az(i, 1, 4) + 0.5)))); ctx.addQuadCurve(to: CGPoint(x: x + c * 0.8, y: b.maxY), control: CGPoint(x: x - c, y: b.midY)); x += k; i += 1 }
            ctx.strokePath()
        case "rayas", "agua":
            let k = p > 0 ? p : 10; try raya(s == "agua" ? "blanco" : "tinta", 1.7, 0.65); var y = b.minY + k * 0.7, j = 0
            while y < b.maxY { ctx.move(to: CGPoint(x: b.minX, y: y)); var x = b.minX, arriba = j % 2 == 0
                if s == "rayas" { ctx.addLine(to: CGPoint(x: b.maxX, y: y)) } else { while x < b.maxX { ctx.addQuadCurve(to: CGPoint(x: x + 14, y: y), control: CGPoint(x: x + 7, y: y + (arriba ? -7 : 7))); x += 14; arriba.toggle() } }
                y += k; j += 1 }
            ctx.strokePath()
        case "ladrillo":
            let k = p > 0 ? p : 14; try raya("tinta", 1.5, 0.55); var y = b.minY, j = 0
            while y < b.maxY { ctx.move(to: CGPoint(x: b.minX, y: y)); ctx.addLine(to: CGPoint(x: b.maxX, y: y)); var x = b.minX + (j % 2 == 0 ? k : 0) + az(j, 0, 6) * 4
                while x < b.maxX { ctx.move(to: CGPoint(x: x, y: y)); ctx.addLine(to: CGPoint(x: x, y: y + k)); x += k * 2 }; y += k; j += 1 }
            ctx.strokePath()
        case "puntos":
            let k = p > 0 ? p : 15; ctx.setFillColor(try Self.color(tono ?? "blanco", 0.9))
            rejilla(k, k) { x, y, _, _ in for (dx, dy) in [(0.0, -2.3), (-2.3, 1.7), (2.3, 1.7)] { ctx.fillEllipse(in: CGRect(x: x + dx - 1.2, y: y + dy - 1.2, width: 2.4, height: 2.4)) } }
        default: throw Fallo("unknown patron \"\(s)\"; have pelo escamas plumas pliegues rayas agua ladrillo puntos")
        }
    }

    // MARK: eight hundred years

    /// Uneven pigment, plaster grain, wear and hairline cracks. The same place on the wall
    /// ages the same way in every layer.
    /// `desgaste` runs from 0 (just restored) to 1 (nearly lost); 0.3 is a well-kept church.
    static func envejece(_ ctx: CGContext, escala: CGFloat, semilla: Int = 0, grietas: Double = 1, desgaste: Double = 0.3) {
        let umbral = 0.86 - 0.2 * desgaste, pierde = 0.55 + 0.45 * max(0, desgaste - 0.3), apaga = 0.45 * max(0, desgaste - 0.3)
        let w = ctx.width, h = ctx.height, fila = ctx.bytesPerRow, d = ctx.data!.assumingMemoryBound(to: UInt8.self), e = Double(escala)
        nonisolated(unsafe) let px = d
        DispatchQueue.concurrentPerform(iterations: h) { y in
            for x in 0..<w {
                let i = y * fila + x * 4, alfa = Double(px[i + 3]) / 255
                if alfa == 0 { continue }
                let u = Double(x) / e, v = Double(y) / e
                let nube = Ruido.fbm(u / 60, v / 60, 20 + semilla, 3) - 0.5
                let grano = Ruido.valor(u * 1.1, v * 1.1, 31) - 0.5
                let cerda = Ruido.valor(u / 22, v / 1.6, 35) - 0.5
                let g = Ruido.fbm(u / 11, v / 11, 40 + semilla, 4), z = Ruido.valor(u / 75, v / 75, 44 + semilla)
                let gasto = min(1, max(0, (g + z * 0.22 - umbral) * 9)) * pierde
                let grieta = max(0, 1 - abs(Ruido.fbm(u / 95, v / 95, 60 + semilla, 5) - 0.5) * 260) * 0.35 * grietas
                let k = 1 + nube * 0.34 + grano * 0.11 + cerda * 0.1
                let gris = (0.3 * Double(px[i]) + 0.59 * Double(px[i + 1]) + 0.11 * Double(px[i + 2])) / 255 / alfa
                for (c, yeso) in [(0, 0.90), (1, 0.84), (2, 0.71)] {
                    var q = (Double(px[i + c]) / 255 / alfa * 0.86 + gris * 0.14) * k
                    q += (yeso - q) * (gasto + (1 - gasto) * apaga)
                    q *= 1 - grieta
                    px[i + c] = UInt8(max(0, min(1, q)) * alfa * 255)
                }
            }
        }
    }

    /// A blank stretch of painted wall, for frames and tables.
    static func muro(_ color: String, _ w: Int, _ h: Int, escala: CGFloat, semilla: Int, desgaste: Double) throws -> CGImage {
        let ctx = CGContext(data: nil, width: Int(CGFloat(w) * escala), height: Int(CGFloat(h) * escala), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(try Self.color(color)); ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
        envejece(ctx, escala: escala, semilla: semilla, grietas: color == "yeso" ? 0.2 : 1, desgaste: desgaste)
        return ctx.makeImage()!
    }
}

public enum Muro {
    public static func pinta(_ color: String, ancho: Int, alto: Int, escala: CGFloat = 2, semilla: Int = 0, desgaste: Double = 0.3) throws -> CGImage {
        try Fresco.muro(color, ancho, alto, escala: escala, semilla: semilla, desgaste: desgaste)
    }
    /// A place where the plaster has come off, with a ragged edge and crumbs around it: the bare wall in `color` shows through.
    public static func desconchado(_ color: String, ancho: Int, alto: Int, escala: CGFloat = 2, semilla: Int = 0) -> CGImage {
        let w = Int(CGFloat(ancho) * escala), h = Int(CGFloat(alto) * escala), e = Double(escala)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let px = ctx.data!.assumingMemoryBound(to: UInt8.self), c = (try? Fresco.rgb(color)) ?? (0, 0, 0)
        /// How far inside the hole a point is; below zero the plaster still holds.
        func hondo(_ u: Double, _ v: Double) -> Double {
            let borde = min(min(u, Double(ancho) - u) / min(9, Double(ancho) / 7), min(v, Double(alto) - v) / min(7, Double(alto) / 7))
            return min(borde, 1.6) - 0.35 - 1.9 * (Ruido.fbm(u / 9, v / 9, 70 + semilla, 4) - 0.38)
        }
        for y in 0..<h { for x in 0..<w {
            let u = Double(x) / e, v = Double(y) / e, d = hondo(u, v), alfa = min(1, max(0, d * 5))
            guard alfa > 0 else { continue }
            // The broken edge catches the light below and throws a shadow above.
            let canto = hondo(u, v - 1.6) < 0 ? -0.3 : hondo(u, v + 1.6) < 0 ? 0.22 : 0
            let k = 1 + 0.3 * (Ruido.fbm(u / 14, v / 14, 80 + semilla, 3) - 0.5) + 0.16 * (Ruido.valor(u * 1.1, v * 1.1, 31) - 0.5) + canto
            for (i, q) in [c.0, c.1, c.2].enumerated() { px[(y * w + x) * 4 + i] = UInt8(max(0, min(1, Double(q) * k)) * alfa * 255) }
            px[(y * w + x) * 4 + 3] = UInt8(alfa * 255)
        } }
        return ctx.makeImage()!
    }
    public static func color(_ s: String) -> CGColor { (try? Fresco.color(s)) ?? CGColor(gray: 0, alpha: 1) }
}
