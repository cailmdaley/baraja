// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Baraja",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "Baraja", targets: ["Baraja", "BarajaVista"])],
    targets: [
        // Cards, words and the painter. CoreGraphics only, so a phone can use it.
        .target(name: "Baraja", resources: [.copy("Cartas")]),
        // The card as a SwiftUI view.
        .target(name: "BarajaVista", dependencies: ["Baraja"], resources: [.copy("Letras"), .copy("Voces")]),
        .executableTarget(name: "baraja-cli", dependencies: ["Baraja", "BarajaVista"]),
        .executableTarget(name: "BarajaApp", dependencies: ["Baraja", "BarajaVista"]),
        .testTarget(name: "BarajaTests", dependencies: ["Baraja", "BarajaVista"]),
    ],
    swiftLanguageModes: [.v5]
)
