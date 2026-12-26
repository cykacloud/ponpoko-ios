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
    static let source = URL(string: "https://github.com/cykacloud/ponpoko-ios")!
    static let issues = URL(string: "https://github.com/cykacloud/ponpoko-ios/issues")!
    static let releases = URL(string: "https://github.com/cykacloud/ponpoko-ios/releases/latest")!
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
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(Release.all) { r in
                    Card {
                        HStack(alignment: .firstTextBaseline) {
                            Text(r.version).font(Onest.title2.weight(.bold))
                            if r.version == AppInfo.version { Pill(T.updateYours, color: Theme.accent) }
                            Spacer()
                            Text(Day.words(r.date)).font(Onest.footnote).foregroundStyle(Theme.text2)
                        }
                        VStack(alignment: .leading, spacing: 9) {
                            ForEach(r.lines, id: \.self) { line in
                                HStack(alignment: .firstTextBaseline, spacing: 10) { Circle().fill(Look.shared.accent.gradient).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0.height + 3 }; Text(line).font(Onest.body) }
                            }
                        }
                    }
                }
            }
            .padding(16).page()
        }
        .background { Backdrop() }
        .screen(T.settingsWhatsNew)
    }
}

struct AboutScreen: View {
    @State private var updates = Updates.shared
    @State private var checking = false

    var body: some View {
        GlassList {
            Section {
                VStack(spacing: 12) {
                    Sign(size: 84)
                    Text("Ponpoko").font(Onest.title.weight(.bold))
                    Text(T.aboutText).font(Onest.subheadline).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            Part {
                ValueRow(T.aboutVersion, AppInfo.version)
                if let new = updates.newer { Link(destination: new.page) { Label(T.updateNew(version: new.version), .download) } } else {
                    Button { checking = true; Task { await updates.check(now: true); checking = false } } label: { HStack { Label(T.updateCheck, .refresh); Spacer(); if checking { ProgressView() } } }.disabled(checking)
                }
                Link(destination: AppInfo.source) { Label(T.aboutSource, .brandGithub) }
                Link(destination: AppInfo.issues) { Label(T.aboutIssues, .bug) }
                NavigationLink { LicencesScreen().screen(T.aboutLicences) } label: { Label(T.aboutLicences, .fileText).foregroundStyle(Theme.text) }
            }
            .tint(Theme.accent)
            // the wording GitLab's trademark guidelines ask for; not translated
            Section { Text(verbatim: "Ponpoko is an independent, unofficial client for GitLab™. It is not made, sponsored or endorsed by GitLab Inc. GITLAB is a trademark of GitLab Inc. in the United States and other countries and regions.").font(Onest.caption).foregroundStyle(Theme.text2) }
        }
    }
}

private struct LicencesScreen: View {
    private struct Item: Identifiable { var id: String; var file: String }
    private let items = [Item(id: "swift-markdown · Apache 2.0", file: "swift-markdown-Apache-2.0"), Item(id: "Tabler Icons · MIT", file: "Tabler-MIT"), Item(id: "gemoji · MIT", file: "gemoji-MIT"), Item(id: "Onest · OFL 1.1", file: "Onest-OFL"), Item(id: "JetBrains Mono · OFL 1.1", file: "JetBrainsMono-OFL")]

    var body: some View {
        GlassList {
            ForEach(items) { item in
                NavigationLink {
                    ScrollView { Text((Bundle.main.url(forResource: item.file, withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }) ?? "").font(Mono.caption).padding(18).textSelection(.enabled) }.background { Backdrop() }.screen(item.id)
                } label: { Text(item.id).foregroundStyle(Theme.text) }
            }
        }
    }
}
