// swift-tools-version: 6.0
import PackageDescription

// Used by the local xtool build. scripts/xtool-build.sh builds the Rust library first.
let coreLibraries = Context.packageDirectory + "/../core/target/aarch64-apple-ios/release"

let package = Package(
    name: "RowerApp",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RowerApp", targets: ["RowerApp"])],
    targets: [
        .systemLibrary(name: "CRower", path: "CRower"),
        .target(
            name: "RowerApp",
            dependencies: ["CRower"],
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [.unsafeFlags(["-L" + coreLibraries]), .linkedLibrary("rower_core")]
        ),
    ]
)
