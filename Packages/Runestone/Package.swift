// swift-tools-version:5.5
import PackageDescription

// Runestone 0.5.2 by Simon B. Støvring (MIT, see LICENSE), with folding added: README.md says what is changed.
let package = Package(
    name: "Runestone",
    defaultLocalization: "en",
    platforms: [.iOS(.v15)],
    products: [.library(name: "Runestone", targets: ["Runestone"])],
    dependencies: [.package(url: "https://github.com/tree-sitter/tree-sitter", .upToNextMinor(from: "0.20.9"))],
    targets: [
        .target(
            name: "Runestone",
            dependencies: [.product(name: "TreeSitter", package: "tree-sitter")],
            resources: [.copy("PrivacyInfo.xcprivacy"), .process("TextView/Appearance/Theme.xcassets")]
        ),
        .testTarget(name: "RunestoneTests", dependencies: ["Runestone"]),
    ]
)
