// swift-tools-version: 6.2
import PackageDescription

// The screens. `Design` knows no data, `Kit` is what every screen shares (the open account, loading, navigation, rows,
// Markdown and diffs drawn), and each feature is a module that knows nothing of the others: they meet only in `Route`.
let ui: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .defaultIsolation(MainActor.self),
    .treatAllWarnings(as: .error),
]

func core(_ name: String) -> Target.Dependency { .product(name: name, package: "PonpokoCore") }

let features = ["Welcome", "Home", "Inbox", "Reviews", "Issues", "Projects", "Pipelines", "Search", "Settings"]

let package = Package(
    name: "PonpokoUI",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [.library(name: "PonpokoUI", targets: ["Design", "Kit"] + features)],
    dependencies: [.package(path: "../PonpokoCore")],
    targets: [
        .target(name: "Design", dependencies: [core("Texts"), core("Markup")], resources: [.process("Resources")], swiftSettings: ui),
        .target(name: "Kit", dependencies: ["Design", core("GitLabAPI"), core("Vault"), core("Markup"), core("Texts"), core("Demo")], swiftSettings: ui),
    ] + features.map {
        .target(name: $0, dependencies: ["Design", "Kit", core("GitLabAPI"), core("Vault"), core("Markup"), core("Texts")], path: "Sources/Features/\($0)", swiftSettings: ui)
    }
)
