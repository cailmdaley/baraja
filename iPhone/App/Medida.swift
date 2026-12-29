import SwiftUI
import UIKit

/// Scrolls the album from end to end, or swipes through twelve open cards, and prints memory and late frames.
/// Runs only when asked, on a real phone:
///
///     xcrun devicectl device process launch --console --terminate-existing -d <phone> \
///         --environment-variables '{"BARAJA_MIDE":"1"}' net.cailmdaley.baraja      (add "BARAJA_ABRE":"perro" for the open cards)
@MainActor final class Medida: NSObject {
    static let una = Medida()
    private var antes = 0.0, tarde = 0.0, peor = 0.0, cuadros = 0, pico = 0

    func empieza() {
        let e = ProcessInfo.processInfo.environment
        guard e["BARAJA_MIDE"] != nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(cuadro))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        Task {
            try? await Task.sleep(for: .seconds(2)); print("at rest: \(memoria()) MB"); l.add(to: .main, forMode: .common)
            let r = rollos(in: UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows))
            if e["BARAJA_ABRE"] == nil, let r = r.max(by: { $0.contentSize.height < $1.contentSize.height }) {
                for _ in 1...2 {
                    r.contentOffset.y = 0; reinicia(); let t = CACurrentMediaTime()
                    // 2500 points a second, a brisk flick kept up.
                    while r.contentOffset.y < r.contentSize.height - r.bounds.height { r.contentOffset.y = (CACurrentMediaTime() - t) * 2500; try? await Task.sleep(for: .milliseconds(8)) }
                    informa("whole album")
                }
            } else if let r = r.max(by: { $0.contentSize.width < $1.contentSize.width }) {
                reinicia()
                for _ in 1...12 { r.setContentOffset(CGPoint(x: r.contentOffset.x + r.bounds.width, y: 0), animated: true); try? await Task.sleep(for: .milliseconds(1200)) }
                informa("twelve cards")
            }
            try? await Task.sleep(for: .seconds(3)); print("after: \(memoria()) MB"); exit(0)
        }
    }

    private func reinicia() { antes = 0; tarde = 0; peor = 0; cuadros = 0; pico = 0 }
    private func informa(_ s: String) { print("\(s): peak \(pico) MB, \(cuadros) frames, \(Int(tarde * 1000)) ms late in all, longest gap \(Int(peor * 1000)) ms") }
    @objc private func cuadro(_ l: CADisplayLink) {
        let d = antes == 0 ? 0 : l.timestamp - antes; antes = l.timestamp; cuadros += 1; peor = max(peor, d); pico = max(pico, memoria())
        if d > l.duration * 1.6 { tarde += d - l.duration }
    }
    private func rollos(in v: [UIView]) -> [UIScrollView] { v.flatMap { ($0 as? UIScrollView).map { [$0] } ?? [] } + v.flatMap { $0.subviews.isEmpty ? [] : rollos(in: $0.subviews) } }
    private func memoria() -> Int {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4)
        _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return Int(i.phys_footprint / 1_000_000)
    }
}
