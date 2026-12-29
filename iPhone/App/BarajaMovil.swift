import BarajaVista
import SwiftUI

@main struct BarajaMovil: App {
    /// Made once: it starts painting as soon as it exists.
    static let taller = Taller()
    var body: some Scene { WindowGroup { Album(Self.taller).onAppear { Medida.una.empieza() } } }
}
