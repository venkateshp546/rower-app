// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RowerApp",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RowerApp", targets: ["RowerApp"])],
    targets: [.target(name: "RowerApp", swiftSettings: [.swiftLanguageMode(.v5)])]
)
