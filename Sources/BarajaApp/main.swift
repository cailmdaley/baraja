import BarajaVista
import SwiftUI

struct BarajaApp: App {
    /// Made once: it starts painting as soon as it exists.
    static let taller = Taller()
    static let entorno = ProcessInfo.processInfo.environment
    init() { NSApplication.shared.setActivationPolicy(.regular); NSApplication.shared.activate() }
    var body: some Scene {
        // The title bar takes 28 points of the window, which the match draws under.
        // BARAJA_VENTANA=393x852 opens straight into a match in a window of that size; see PartidaDePrueba.
        let v = (Self.entorno["BARAJA_VENTANA"] ?? "").split(separator: "x").compactMap { Double($0) }
        return WindowGroup("Baraja") {
            if v.count == 2 { PartidaDePrueba(Self.taller).ignoresSafeArea().frame(width: v[0], height: v[1] - 28) } else { Album(Self.taller) }
        }.defaultSize(width: v.first ?? 1260, height: v.last ?? 880).windowStyle(.hiddenTitleBar).windowResizability(v.count == 2 ? .contentSize : .automatic)
    }
}
BarajaApp.main()
