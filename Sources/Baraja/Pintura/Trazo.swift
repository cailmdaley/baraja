import CoreGraphics
import Foundation

/// Smooth value noise in [0, 1].
enum Ruido {
    @inline(__always) static func celda(_ x: Int, _ y: Int, _ s: Int) -> Double {
        var h = UInt64(bitPattern: Int64(x &* 374761393 &+ y &* 668265263 &+ s &* 982451653))
        h = (h ^ (h >> 13)) &* 1274126177
        h ^= h >> 16
        return Double(h & 0xffff) / 65535
    }
    @inline(__always) static func valor(_ x: Double, _ y: Double, _ s: Int) -> Double {
        let fx = floor(x), fy = floor(y), ix = Int(fx), iy = Int(fy)
        var u = x - fx, v = y - fy
        u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
        let a = celda(ix, iy, s), b = celda(ix + 1, iy, s), c = celda(ix, iy + 1, s), d = celda(ix + 1, iy + 1, s)
        return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
    }
    static func fbm(_ x: Double, _ y: Double, _ s: Int, _ octavas: Int = 4) -> Double {
        var t = 0.0, amp = 0.5, f = 1.0, n = 0.0
        for o in 0..<octavas { t += amp * valor(x * f, y * f, s + o); n += amp; amp *= 0.5; f *= 2.03 }
        return t / n
    }
}

/// SVG path data and the hand that redraws it.
enum Trazo {
    static func numeros(_ s: String) -> [CGFloat] {
        s.split(whereSeparator: { " ,\n\t".contains($0) }).compactMap { Double($0).map { CGFloat($0) } }
    }

    /// Parses the `d` attribute of an SVG path.
    static func camino(_ d: String) throws -> CGPath {
        let p = CGMutablePath(), u = Array(d.utf8)
        var i = 0
        func salta() { while i < u.count, u[i] == 32 || u[i] == 44 || u[i] == 10 || u[i] == 9 || u[i] == 13 { i += 1 } }
        func hayNumero() -> Bool { salta(); return i < u.count && (u[i] == 45 || u[i] == 43 || u[i] == 46 || (48...57).contains(u[i])) }
        func num() throws -> CGFloat {
            salta(); let ini = i; var punto = false
            if i < u.count, u[i] == 45 || u[i] == 43 { i += 1 }
            while i < u.count {
                if (48...57).contains(u[i]) { i += 1 } else if u[i] == 46, !punto { punto = true; i += 1 } else { break }
            }
            guard let v = Double(String(decoding: u[ini..<i], as: UTF8.self)) else { throw Fallo("bad number at \(ini) in path \(d.prefix(60))") }
            return CGFloat(v)
        }
        func bandera() throws -> Bool { salta(); guard i < u.count else { throw Fallo("bad arc flag") }; i += 1; return u[i - 1] == 49 }
        var c = CGPoint.zero, ini = CGPoint.zero, ctl: CGPoint? = nil, orden: UInt8 = 0
        while true {
            salta(); if i >= u.count { break }
            if !hayNumero() { orden = u[i]; i += 1 } else if orden == 77 { orden = 76 } else if orden == 109 { orden = 108 }
            let rel = orden >= 97, o = rel ? c : .zero
            func pt() throws -> CGPoint { let x = try num(), y = try num(); return CGPoint(x: o.x + x, y: o.y + y) }
            let refl = ctl.map { CGPoint(x: 2 * c.x - $0.x, y: 2 * c.y - $0.y) } ?? c
            ctl = nil
            switch orden & 0xDF {
            case 77: c = try pt(); ini = c; p.move(to: c)
            case 76: c = try pt(); p.addLine(to: c)
            case 72: c.x = o.x + (try num()); p.addLine(to: c)
            case 86: c.y = o.y + (try num()); p.addLine(to: c)
            case 67: let a = try pt(), b = try pt(), e = try pt(); p.addCurve(to: e, control1: a, control2: b); ctl = b; c = e
            case 83: let b = try pt(), e = try pt(); p.addCurve(to: e, control1: refl, control2: b); ctl = b; c = e
            case 81: let a = try pt(), e = try pt(); p.addQuadCurve(to: e, control: a); ctl = a; c = e
            case 84: let e = try pt(); p.addQuadCurve(to: e, control: refl); ctl = refl; c = e
            case 65:
                let rx = try num(), ry = try num(), giro = try num(), grande = try bandera(), barre = try bandera(), e = try pt()
                arco(p, c, e, rx, ry, giro * .pi / 180, grande, barre); c = e
            case 90: p.closeSubpath(); c = ini
            default: throw Fallo("unknown path command \(UnicodeScalar(orden))")
            }
        }
        return p
    }

    private static func arco(_ p: CGMutablePath, _ a: CGPoint, _ b: CGPoint, _ rx0: CGFloat, _ ry0: CGFloat, _ g: CGFloat, _ grande: Bool, _ barre: Bool) {
        var rx = abs(rx0), ry = abs(ry0)
        if rx == 0 || ry == 0 || a == b { p.addLine(to: b); return }
        let dx = (a.x - b.x) / 2, dy = (a.y - b.y) / 2
        let x = cos(g) * dx + sin(g) * dy, y = -sin(g) * dx + cos(g) * dy
        let l = x * x / (rx * rx) + y * y / (ry * ry)
        if l > 1 { rx *= sqrt(l); ry *= sqrt(l) }
        let n = max(0, rx * rx * ry * ry - rx * rx * y * y - ry * ry * x * x) / (rx * rx * y * y + ry * ry * x * x)
        let k = (grande == barre ? -1 : 1) * sqrt(n), cx = k * rx * y / ry, cy = -k * ry * x / rx
        let c = CGPoint(x: cos(g) * cx - sin(g) * cy + (a.x + b.x) / 2, y: sin(g) * cx + cos(g) * cy + (a.y + b.y) / 2)
        let t0 = atan2((y - cy) / ry, (x - cx) / rx)
        var dt = atan2((-y - cy) / ry, (-x - cx) / rx) - t0
        if barre, dt < 0 { dt += 2 * .pi } else if !barre, dt > 0 { dt -= 2 * .pi }
        let pasos = max(8, Int(abs(dt) * max(rx, ry) / 4))
        for s in 1...pasos {
            let t = t0 + dt * CGFloat(s) / CGFloat(pasos), ex = rx * cos(t), ey = ry * sin(t)
            p.addLine(to: CGPoint(x: c.x + cos(g) * ex - sin(g) * ey, y: c.y + sin(g) * ex + cos(g) * ey))
        }
    }

    struct Linea { var puntos: [CGPoint]; var cerrada: Bool }

    /// Flattens a path into evenly spaced points, keeping its corners.
    static func lineas(_ p: CGPath, paso: CGFloat = 3) -> [Linea] {
        var r: [Linea] = [], act: [CGPoint] = []
        func cierra(_ c: Bool) { if act.count > 1 { r.append(Linea(puntos: act, cerrada: c)) }; act = [] }
        func curva(_ largo: CGFloat, _ f: (CGFloat) -> CGPoint) {
            let n = max(1, Int(largo / paso)); for s in 1...n { act.append(f(CGFloat(s) / CGFloat(n))) }
        }
        func d(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
        p.applyWithBlock { e in
            let q = e.pointee.points, a = act.last ?? .zero
            switch e.pointee.type {
            case .moveToPoint: cierra(false); act = [q[0]]
            case .addLineToPoint: let b = q[0]; curva(d(a, b)) { CGPoint(x: a.x + (b.x - a.x) * $0, y: a.y + (b.y - a.y) * $0) }
            case .addQuadCurveToPoint:
                let c = q[0], b = q[1]
                curva(d(a, c) + d(c, b)) { t in let m = 1 - t
                    return CGPoint(x: m * m * a.x + 2 * m * t * c.x + t * t * b.x, y: m * m * a.y + 2 * m * t * c.y + t * t * b.y) }
            case .addCurveToPoint:
                let c = q[0], e = q[1], b = q[2]
                curva(d(a, c) + d(c, e) + d(e, b)) { t in let m = 1 - t
                    let k0 = m * m * m, k1 = 3 * m * m * t, k2 = 3 * m * t * t, k3 = t * t * t
                    return CGPoint(x: k0 * a.x + k1 * c.x + k2 * e.x + k3 * b.x, y: k0 * a.y + k1 * c.y + k2 * e.y + k3 * b.y) }
            case .closeSubpath:
                if let i = act.first, let u = act.last, d(i, u) > 0.5 { curva(d(u, i)) { CGPoint(x: u.x + (i.x - u.x) * $0, y: u.y + (i.y - u.y) * $0) } }
                cierra(true)
            @unknown default: break
            }
        }
        cierra(false)
        return r
    }

    /// Redraws a line with an unsteady hand. The wobble is a field over the wall, so shapes that touch stay touching.
    static func tiembla(_ l: [Linea], _ fuerza: CGFloat, _ semilla: Int) -> [Linea] {
        l.map { li in
            Linea(puntos: li.puntos.map { p in
                let x = Double(p.x) / 26, y = Double(p.y) / 26
                return CGPoint(x: p.x + fuerza * CGFloat(Ruido.fbm(x, y, semilla, 2) - 0.5) * 2, y: p.y + fuerza * CGFloat(Ruido.fbm(x, y, semilla + 50, 2) - 0.5) * 2)
            }, cerrada: li.cerrada)
        }
    }

    static func camino(_ l: [Linea]) -> CGPath {
        let p = CGMutablePath()
        for li in l { p.addLines(between: li.puntos); if li.cerrada { p.closeSubpath() } }
        return p
    }
}
