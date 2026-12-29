import BarajaVista
import SwiftUI

struct BarajaApp: App {
    /// Made once: it starts painting as soon as it exists.
    static let taller = Taller()
    init() { NSApplication.shared.setActivationPolicy(.regular); NSApplication.shared.activate() }
    var body: some Scene { WindowGroup("Baraja") { Album(Self.taller) }.defaultSize(width: 1260, height: 880).windowStyle(.hiddenTitleBar) }
}
BarajaApp.main()
