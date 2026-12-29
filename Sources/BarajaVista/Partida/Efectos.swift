import Baraja
import SwiftUI

struct Golpe { let quien: Int?, a: Objetivo, marca: Efectos.Marca }

/// What moves over the table: lunges, teeth, flames, numbers, and creatures that fall to pieces like old plaster.
@MainActor @Observable final class Efectos {
    enum Marca { case dientes, estrella, llamas }
    enum Dibujo { case número(String, Color), marca(Marca), ruina(Pintura?) }
    struct Vivo: Identifiable { let id: Int, dibujo: Dibujo, marco: CGRect, inicio: Date, dura: Double }

    private(set) var vivos: [Vivo] = []
    /// How far each creature has thrown itself.
    private(set) var empuje: [Int: CGSize] = [:]
    /// Counts blows, for the phone to shake with them.
    private(set) var golpes = 0
    /// Creatures making their gesture, and since when.
    private(set) var gestos: [Int: Date] = [:]
    /// Pictures taken apart into the pieces that move, by lemma: wall and figure, back to front.
    private(set) var titeres: [String: [Figurilla]] = [:]
    static let duraGesto = 1.5
    /// Where everything is on the table.
    @ObservationIgnored var marcos: [Objetivo: CGRect] = [:]
    @ObservationIgnored private var n = 0

    private func añade(_ d: Dibujo, _ m: CGRect, _ dura: Double) {
        vivos.removeAll { -$0.inicio.timeIntervalSinceNow > $0.dura }
        n += 1; vivos.append(Vivo(id: n, dibujo: d, marco: m, inicio: .now, dura: dura))
        Task { try? await Task.sleep(for: .seconds(dura + 0.1)); vivos.removeAll { -$0.inicio.timeIntervalSinceNow > $0.dura } }
    }
    /// Has the pieces of a creature's picture ready before it is spoken of.
    func prepara(_ c: Carta, _ taller: Taller) {
        guard titeres[c.lema] == nil, let col = taller.coleccion else { return }
        titeres[c.lema] = []
        let desgaste = taller.memoria.desgaste(c.lema)
        Task.detached(priority: .utility) {
            guard let a = try? col.arte(c), let f = try? a.figurillas(.fondo, escala: 1.25, desgaste: desgaste) + a.figurillas(.figura, escala: 1.25, desgaste: desgaste) else { return }
            await MainActor.run { self.titeres[c.lema] = f }
        }
    }
    /// The creatures a sentence is about move while it is said.
    func gesticulan(_ ids: some Sequence<Int>) {
        let t = Date.now; for i in ids { gestos[i] = t }
        Task { try? await Task.sleep(for: .seconds(Self.duraGesto)); gestos = gestos.filter { $0.value != t } }
    }
    func numero(_ s: String, _ o: Objetivo, _ c: Color) {
        guard let m = marcos[o] else { return }
        let ya = vivos.filter { if case .número = $0.dibujo, $0.marco == m, -$0.inicio.timeIntervalSinceNow < 0.2 { return true }; return false }.count
        añade(.número(s, c), ya == 0 ? m : m.offsetBy(dx: CGFloat(ya) * 42, dy: 0), 1.5)
    }
    func arruina(_ id: Int, _ p: Pintura?) { if let m = marcos[.criatura(id)] { añade(.ruina(p), m, 1.5) } }

    func embisten(_ g: [Golpe], _ e: Encuentro) async {
        guard e.ritmo > 0 else { return }
        var van: [Int: CGSize] = [:]
        for x in g { if let q = x.quien, let a = marcos[.criatura(q)], let b = marcos[x.a] { van[q] = CGSize(width: (b.midX - a.midX) * 0.72, height: (b.midY - a.midY) * 0.72) } }
        // A step back, then the leap.
        withAnimation(.easeOut(duration: 0.16)) { empuje = van.mapValues { CGSize(width: -$0.width * 0.12, height: -$0.height * 0.12) } }
        await e.pausa(0.16)
        withAnimation(.easeIn(duration: 0.17)) { empuje = van }
        for x in g { if let m = marcos[x.a] { let l = max(70, min(m.width, m.height) * 1.1); añade(.marca(x.marca), CGRect(x: m.midX - l / 2, y: m.midY - l / 2, width: l, height: l), x.marca == .llamas ? 0.9 : 0.6) } }
        await e.pausa(0.2); golpes += 1
    }
    func vuelven(_ e: Encuentro) async { if !empuje.isEmpty { await e.pausa(0.08); withAnimation(.spring(duration: 0.4, bounce: 0.3)) { empuje = [:] } } }
}

/// A picture whose pieces swing out and come back to rest.
struct TitereView: View {
    let piezas: [Figurilla], desde: Date
    var body: some View {
        TimelineView(.animation) { t in
            Canvas { g, s in
                let k = min(1, max(0, t.date.timeIntervalSince(desde) / Efectos.duraGesto)), fuerza = 1.7 * sin(.pi * k)
                let z = max(s.width / Arte.ancho, s.height / Arte.alto)
                g.translateBy(x: (s.width - Arte.ancho * z) / 2, y: (s.height - Arte.alto * z) / 2); g.scaleBy(x: z, y: z)
                for p in piezas { var h = g; h.concatenate(p.transforma(k * 2, fuerza: fuerza)); h.draw(Image(decorative: p.imagen, scale: 1), in: p.marco) }
            }
        }
    }
}

struct EfectosView: View {
    let e: Efectos
    var body: some View {
        TimelineView(.animation(paused: e.vivos.isEmpty)) { t in
            Canvas { g, _ in
                for v in e.vivos {
                    let s = t.date.timeIntervalSince(v.inicio), k = s / v.dura
                    guard k >= 0, k < 1 else { continue }
                    switch v.dibujo {
                    case .número(let x, let c): numero(&g, v.marco, x, c, k)
                    case .marca(.dientes): dientes(&g, v.marco, k)
                    case .marca(.estrella): estrella(&g, v.marco, k)
                    case .marca(.llamas): llamas(&g, v.marco, k)
                    case .ruina(let p): ruina(&g, v.marco, p, v.id, k)
                    }
                }
            }
        }.allowsHitTesting(false)
    }
    private var tinta: Color { Color(pigmento: "tinta") }

    private func numero(_ g: inout GraphicsContext, _ m: CGRect, _ s: String, _ c: Color, _ k: Double) {
        var h = g; h.opacity = k > 0.7 ? (1 - k) / 0.3 : 1
        let t = Text(s).font(Letra.titulo(30 + 12 * max(0, 1 - k * 6))), mitad = h.resolve(t).measure(in: CGSize(width: 400, height: 100)).width / 2, en = CGPoint(x: max(m.midX, mitad + 8), y: m.midY - 26 * k)
        for (dx, dy) in [(-1.6, 0.0), (1.6, 0), (0, -1.6), (0, 1.6), (1.2, 1.2), (-1.2, 1.2), (1.2, -1.2), (-1.2, -1.2)] { h.draw(t.foregroundStyle(Color(pigmento: "blanco")), at: CGPoint(x: en.x + dx, y: en.y + dy)) }
        h.draw(t.foregroundStyle(c), at: en)
    }
    /// Two rows of teeth that shut.
    private func dientes(_ g: inout GraphicsContext, _ m: CGRect, _ k: Double) {
        let cierre = k < 0.35 ? k / 0.35 : max(0, 1 - (k - 0.55) / 0.45), w = m.width, n = 6
        g.opacity = min(1, (1 - k) * 4)
        for arriba in [true, false] {
            let s: CGFloat = arriba ? -1 : 1, base = m.midY + s * w * (0.62 - 0.36 * cierre)
            var p = Path(); p.move(to: CGPoint(x: m.minX, y: base + s * w * 0.02))
            for i in 0..<n {
                let x0 = m.minX + w * CGFloat(i) / CGFloat(n), l = w / CGFloat(n), alto = w * (i == 1 || i == n - 2 ? 0.34 : 0.22)
                p.addLine(to: CGPoint(x: x0 + l / 2, y: base - s * alto)); p.addLine(to: CGPoint(x: x0 + l, y: base + s * w * 0.02))
            }
            p.addQuadCurve(to: CGPoint(x: m.minX, y: base + s * w * 0.02), control: CGPoint(x: m.midX, y: base + s * w * 0.3)); p.closeSubpath()
            var encía = Path(); encía.move(to: CGPoint(x: m.minX - 4, y: base)); encía.addQuadCurve(to: CGPoint(x: m.maxX + 4, y: base), control: CGPoint(x: m.midX, y: base + s * w * 0.12)); encía.addQuadCurve(to: CGPoint(x: m.minX - 4, y: base), control: CGPoint(x: m.midX, y: base + s * w * 0.46)); encía.closeSubpath()
            g.fill(p, with: .color(Color(pigmento: "blanco"))); g.stroke(p, with: .color(tinta), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
            g.fill(encía, with: .color(Color(pigmento: "rojo"))); g.stroke(encía, with: .color(tinta), lineWidth: 2.6)
        }
        g.opacity = 1
    }
    private func estrella(_ g: inout GraphicsContext, _ m: CGRect, _ k: Double) {
        let r = m.width / 2 * CGFloat(k < 0.25 ? k / 0.25 : 1 + (k - 0.25) * 0.2)
        func puntas(_ r: CGFloat, _ giro: Double) -> Path {
            Path { p in for i in 0..<20 { let a = Double(i) * .pi / 10 + giro, q = i % 2 == 0 ? r * (i % 4 == 0 ? 1 : 0.8) : r * 0.45, z = CGPoint(x: m.midX + cos(a) * q, y: m.midY + sin(a) * q); if i == 0 { p.move(to: z) } else { p.addLine(to: z) } }; p.closeSubpath() }
        }
        g.opacity = min(1, (1 - k) * 2.5)
        let a = puntas(r, 0.1); g.fill(a, with: .color(Color(pigmento: "rojo"))); g.stroke(a, with: .color(tinta), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
        g.fill(puntas(r * 0.68, 0.25), with: .color(Color(pigmento: "amarillo"))); g.fill(puntas(r * 0.36, 0.1), with: .color(Color(pigmento: "blanco")))
        g.opacity = 1
    }
    private func llamas(_ g: inout GraphicsContext, _ m: CGRect, _ k: Double) {
        g.opacity = min(1, min(k * 8, (1 - k) * 3))
        for (c, z) in [("rojo", 1.0), ("ocre", 0.72), ("amarillo", 0.42)] {
            for i in 0..<5 {
                let f = sin(k * 16 + Double(i) * 1.9), alto = m.height * z * (0.7 + 0.25 * f) * (i % 2 == 0 ? 0.8 : 1.05), w = m.width * 0.3 * z, x = m.minX + m.width * (0.1 + 0.2 * Double(i)), y = m.maxY
                var p = Path(); p.move(to: CGPoint(x: x + f * 4, y: y - alto))
                p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x + w * 0.2, y: y - alto * 0.6), control2: CGPoint(x: x + w * 1.1, y: y))
                p.addCurve(to: CGPoint(x: x + f * 4, y: y - alto), control1: CGPoint(x: x - w * 1.1, y: y), control2: CGPoint(x: x - w * 0.3, y: y - alto * 0.5)); p.closeSubpath()
                g.fill(p, with: .color(Color(pigmento: c))); if c == "rojo" { g.stroke(p, with: .color(tinta), lineWidth: 2) }
            }
        }
        g.opacity = 1
    }
    /// The picture whitens, cracks, and comes off the wall in pieces.
    private func ruina(_ g: inout GraphicsContext, _ m: CGRect, _ p: Pintura?, _ semilla: Int, _ k: Double) {
        guard let p else { return }
        let nx = 5, ny = 5, t = max(0, k - 0.16) * 1.35
        func az(_ i: Int, _ j: Int, _ s: Int) -> CGFloat { let x = sin(Double(i * 127 + j * 311 + s * 74 + semilla * 53)) * 43758.5; return CGFloat(x - floor(x)) }
        func nudo(_ i: Int, _ j: Int) -> CGPoint {
            let dx = i == 0 || i == nx ? 0 : (az(i, j, 1) - 0.5) * 0.7, dy = j == 0 || j == ny ? 0 : (az(i, j, 2) - 0.5) * 0.7
            return CGPoint(x: m.minX + (CGFloat(i) + dx) * m.width / CGFloat(nx), y: m.minY + (CGFloat(j) + dy) * m.height / CGFloat(ny))
        }
        let lado = max(m.width, m.height * 4 / 3), caja = CGRect(x: m.midX - lado / 2, y: m.midY - lado * 3 / 8, width: lado, height: lado * 3 / 4)
        let fondo = g.resolve(Image(decorative: p.fondo[0], scale: 1)), figura = g.resolve(Image(decorative: p.figura[0], scale: 1))
        for i in 0..<nx { for j in 0..<ny {
            let c = CGPoint(x: m.minX + (CGFloat(i) + 0.5) * m.width / CGFloat(nx), y: m.minY + (CGFloat(j) + 0.5) * m.height / CGFloat(ny))
            // The lower pieces go first.
            let s = max(0, t - Double(ny - 1 - j) * 0.05 - Double(az(i, j, 3)) * 0.12)
            var h = g
            h.opacity = max(0, 1 - s * 1.5)
            h.translateBy(x: c.x + (az(i, j, 4) - 0.5) * 70 * s, y: c.y + 330 * s * s - 20 * s); h.rotate(by: .degrees(Double(az(i, j, 5) - 0.5) * 260 * s)); h.translateBy(x: -c.x, y: -c.y)
            let trozo = Path { q in q.addLines([nudo(i, j), nudo(i + 1, j), nudo(i + 1, j + 1), nudo(i, j + 1)]); q.closeSubpath() }
            h.clip(to: trozo); h.draw(fondo, in: caja); h.draw(figura, in: caja)
            h.fill(trozo, with: .color(Color(pigmento: "yeso").opacity(min(0.7, k * 4)))); h.stroke(trozo, with: .color(tinta.opacity(0.6)), lineWidth: 1)
        } }
    }
}
