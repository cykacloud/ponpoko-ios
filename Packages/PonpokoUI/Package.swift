// swift-tools-version: 6.2
import PackageDescription

// The screens. `Signs` is the icons, colours and words of states, and `Glance` what stands outside the app: widgets and the
// lock screen. `Design` knows no data, `Kit` is what every screen shares (the open account, loading, navigation, rows,
// Markdown and diffs drawn), and each feature is a module that knows nothing of the others: they meet only in `Route`.
let ui: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .defaultIsolation(MainActor.self),
    .treatAllWarnings(as: .error),
]

func core(_ name: String) -> Target.Dependency { .product(name: name, package: "PonpokoCore") }

let features = ["Welcome", "Home", "Inbox", "Reviews", "Issues", "Projects", "Code", "Pipelines", "Planning", "Wiki", "Snippets", "Delivery", "Manage", "Search", "Settings"]
/// Those that show or change code as an editor does.
let coders: Set = ["Code", "Reviews", "Snippets"]

/// The editor's grammars. One that isn't here is still coloured when read, and plain when edited.
let grammars = ["Bash", "C", "CPP", "CSharp", "CSS", "Go", "HTML", "Java", "JavaScript", "JSON", "Lua", "Markdown", "MarkdownInline", "PHP", "Python", "Ruby", "Rust", "SCSS", "SQL", "Svelte", "Swift", "TOML", "TSX", "TypeScript", "YAML"]

let package = Package(
    name: "PonpokoUI",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "PonpokoUI", targets: ["Design", "Kit", "Glance"] + features),
        // for the parts of the app that run apart from it and have little memory
        .library(name: "Glance", targets: ["Signs", "Glance"]),
    ],
    dependencies: [
        .package(path: "../PonpokoCore"),
        .package(url: "https://github.com/simonbs/Runestone", exact: "0.5.2"),
        .package(url: "https://github.com/simonbs/TreeSitterLanguages", exact: "0.1.10"),
    ],
    targets: [
        .target(name: "Signs", dependencies: [core("GitLabAPI"), core("Texts")], swiftSettings: ui),
        .target(name: "Glance", dependencies: ["Signs", core("GitLabAPI"), core("Vault"), core("Rounds"), core("Texts")], swiftSettings: ui),
        .target(name: "Design", dependencies: ["Signs", core("Texts"), core("Markup")], resources: [.process("Resources")], swiftSettings: ui),
        .target(name: "Kit", dependencies: ["Design", core("GitLabAPI"), core("Vault"), core("Markup"), core("Texts"), core("Rounds"), core("Demo")], swiftSettings: ui),
        .target(name: "Editor", dependencies: ["Design", core("Texts"), .product(name: "Runestone", package: "Runestone")] + grammars.map { .product(name: "TreeSitter\($0)Runestone", package: "TreeSitterLanguages") }, swiftSettings: ui),
    ] + features.map {
        .target(name: $0, dependencies: ["Design", "Kit", core("GitLabAPI"), core("Vault"), core("Rounds"), core("Markup"), core("Texts")] + (coders.contains($0) ? ["Editor"] : []) + ($0 == "Settings" ? ["Glance"] : []), path: "Sources/Features/\($0)", swiftSettings: ui)
    }
)
