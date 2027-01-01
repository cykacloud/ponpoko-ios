// swift-tools-version: 6.2
import PackageDescription

// Everything that has no screen: the GitLab client, what is kept on the device, reading of markdown, diffs and logs,
// the app's words, and a made-up GitLab for the demo and the tests. It also builds for the Mac, so its tests need no
// simulator: `swift test --package-path Packages/PonpokoCore`.
let strict: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .treatAllWarnings(as: .error),
]

let package = Package(
    name: "PonpokoCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26), .watchOS(.v26)],
    products: [
        // one file for the app, the widgets and the share sheet: linked into each of them it would lie in the download three times
        .library(name: "PonpokoCore", type: .dynamic, targets: ["GitLabAPI", "Vault", "Texts", "Rounds", "Demo", "Folders"]),
        .library(name: "Markup", targets: ["Markup"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-markdown", exact: "0.9.0"),
    ],
    targets: [
        .target(name: "GitLabAPI", swiftSettings: strict),
        .target(name: "Vault", dependencies: ["GitLabAPI"], swiftSettings: strict),
        .target(name: "Markup", dependencies: [.product(name: "Markdown", package: "swift-markdown")], resources: [.process("Resources")], swiftSettings: strict),
        .target(name: "Texts", resources: [.process("Resources")], swiftSettings: strict),
        // what is asked for while the app isn't open: for widgets, for notifications, for a pipeline that is followed
        .target(name: "Rounds", dependencies: ["GitLabAPI", "Vault", "Texts"], swiftSettings: strict),
        // repositories as the system's Files wants them
        .target(name: "Folders", dependencies: ["GitLabAPI", "Vault", "Rounds", "Demo"], swiftSettings: strict),
        .target(name: "Demo", dependencies: ["GitLabAPI"], resources: [.process("Resources"), .copy("Extra")], swiftSettings: strict),
        .testTarget(name: "GitLabAPITests", dependencies: ["GitLabAPI", "Demo"], swiftSettings: strict),
        .testTarget(name: "VaultTests", dependencies: ["Vault", "Demo"], swiftSettings: strict),
        .testTarget(name: "RoundsTests", dependencies: ["Rounds", "Demo"], swiftSettings: strict),
        .testTarget(name: "FoldersTests", dependencies: ["Folders"], swiftSettings: strict),
        .testTarget(name: "MarkupTests", dependencies: ["Markup"], swiftSettings: strict),
        .testTarget(name: "TextsTests", dependencies: ["Texts"], swiftSettings: strict),
    ]
)
