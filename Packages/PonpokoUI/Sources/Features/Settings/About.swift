import Design
import Foundation
import GitLabAPI
import Kit
import Markup
import Observation
import SwiftUI
import Texts

public enum AppInfo {
    public static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    /// From TestFlight or the App Store: updates come from there, and GitHub isn't asked.
    static let isFromApple = Bundle.main.object(forInfoDictionaryKey: "PonpokoStore") as? String == "YES"
    static let source = URL(string: "https://github.com/cykacloud/ponpoko-ios")!
    static let issues = URL(string: "https://github.com/cykacloud/ponpoko-ios/issues")!
    static let releases = URL(string: "https://github.com/cykacloud/ponpoko-ios/releases/latest")!
    static var privacy: URL { URL(string: "https://ponpoko.cyka.cloud/\(T.language == "ru" ? "" : "en/")privacy")! }
    /// The list AltStore and SideStore read. The app looks in the same one, so there is one place that says what is newest.
    static let feed = URL(string: "https://github.com/cykacloud/ponpoko-ios/releases/latest/download/source.json")!
}

/// Is there a newer version. Asked at most every six hours; nothing about the person is sent.
@Observable
public final class Updates {
    public static let shared = Updates()
    public struct New: Equatable { public var version: String; public var page: URL }
    public private(set) var newer: New?
    @ObservationIgnored private var asked: Date?

    private struct Feed: Decodable { var apps: [App]; struct App: Decodable { var versions: [Version] }; struct Version: Decodable { var version: String } }

    public func check(now: Bool = false) async {
        if AppInfo.isFromApple { return }
        if !now, let asked, asked.timeIntervalSinceNow > -6 * 3600 { return }
        var request = URLRequest(url: AppInfo.feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("Ponpoko", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200,
              let version = (try? JSONDecoder().decode(Feed.self, from: data))?.apps.first?.versions.first?.version else { return }
        asked = .now
        newer = Version(version) > Version(AppInfo.version) ? New(version: version, page: AppInfo.releases) : nil
    }
}

/// What each version brought, from the file that also makes the release notes.
public struct Release: Decodable, Identifiable {
    public var version: String
    public var date: String
    public var notes: [String: [String]]
    public var id: String { version }

    static let all: [Release] = {
        guard let url = Bundle.main.url(forResource: "release-notes", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Release].self, from: data)) ?? []
    }()
    var lines: [String] { notes[T.language] ?? notes["en"] ?? [] }
}

public struct WhatsNewScreen: View {
    public init() {}
    public var body: some View {
        Grouped {
            ForEach(Release.all) { r in
                Section {
                    ForEach(r.lines, id: \.self) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 12) { Image(icon: .circleCheckFilled).foregroundStyle(Theme.accent).imageScale(.small).accessibilityHidden(true); Text(line) }
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(r.version).font(.title2.weight(.bold)).foregroundStyle(.primary)
                        if r.version == AppInfo.version { Text(T.updateYours).foregroundStyle(Theme.accent) }
                        Spacer()
                        Text(Day.words(r.date))
                    }
                }
                .headerProminence(.increased)
            }
        }
        .screen(T.settingsWhatsNew)
    }
}

struct AboutScreen: View {
    @State private var updates = Updates.shared
    @State private var checking = false

    var body: some View {
        Grouped {
            Section {
                VStack(spacing: 8) {
                    Sign(size: 96).shadow(color: .black.opacity(0.12), radius: 16, y: 8).padding(.bottom, 8)
                    Text("Ponpoko").font(.title.weight(.bold))
                    Text(T.aboutText).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                ValueRow(T.aboutVersion, AppInfo.version)
                if let new = updates.newer { Link(T.updateNew(version: new.version), destination: new.page) } else if !AppInfo.isFromApple {
                    Button { checking = true; Task { await updates.check(now: true); checking = false } } label: { HStack { Text(T.updateCheck); Spacer(); if checking { ProgressView() } } }.disabled(checking)
                }
            }
            Section {
                link(T.aboutSource, .code, .black, AppInfo.source)
                link(T.aboutIssues, .bug, .red, AppInfo.issues)
                link(T.aboutPrivacy, .shieldCheck, .blue, AppInfo.privacy)
                NavigationLink(value: SettingsPage.licences) { TileLabel(T.aboutLicences, .fileText, .gray) }
            } footer: {
                // the wording GitLab's trademark guidelines ask for; not translated
                Text(verbatim: "Ponpoko is an independent, unofficial client for GitLab™. It is not made, sponsored or endorsed by GitLab Inc. GITLAB is a trademark of GitLab Inc. in the United States and other countries and regions.").padding(.top, 8)
            }
        }
    }

    private func link(_ title: String, _ icon: Icon, _ color: Color, _ url: URL) -> some View {
        Link(destination: url) { HStack { TileLabel(title, icon, color); Image(icon: .externalLink).foregroundStyle(.tertiary) } }.foregroundStyle(.primary)
    }
}

private struct Licence: Identifiable {
    var id: String
    var name: String
    var file: String
    static let all = [
        Licence(id: "swift-markdown", name: "Apache 2.0", file: "swift-markdown-Apache-2.0"),
        Licence(id: "Runestone", name: "MIT", file: "Runestone-MIT"),
        Licence(id: "TreeSitterLanguages", name: "MIT", file: "TreeSitterLanguages-MIT"),
        Licence(id: "tree-sitter", name: "MIT", file: "tree-sitter-MIT"),
        Licence(id: "tree-sitter grammars", name: "MIT, ISC", file: "tree-sitter-grammars-MIT"),
        Licence(id: "gemoji", name: "MIT", file: "gemoji-MIT"),
        Licence(id: "JetBrains Mono", name: "OFL 1.1", file: "JetBrainsMono-OFL"),
    ]
}

struct LicencesScreen: View {
    var body: some View {
        Grouped { ForEach(Licence.all) { l in NavigationLink(value: SettingsPage.licence(l.id)) { LabeledContent(l.id, value: l.name) } } }
    }
}

struct LicenceScreen: View {
    var id: String
    private var text: String {
        let file = Licence.all.first { $0.id == id }?.file
        return Bundle.main.url(forResource: file, withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }
    var body: some View {
        ScrollView { Text(text).font(Mono.caption).padding(16).textSelection(.enabled) }.background { Backdrop() }
    }
}
