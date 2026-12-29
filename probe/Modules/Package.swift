// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Modules",
    platforms: [.iOS(.v17)],
    products: [.library(name: "Modules", targets: ["AppIntentsBridge", "app_intents"])],
    targets: [
        .target(name: "AppIntentsBridge", swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "app_intents", swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
