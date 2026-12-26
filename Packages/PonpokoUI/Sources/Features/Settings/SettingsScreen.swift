import Design
import GitLabAPI
import Kit
import LocalAuthentication
import Markup
import SwiftUI
import Texts
import Vault

public struct SettingsScreen<SignIn: View>: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @State private var updates = Updates.shared
    // `-page code` at launch is for scripts/shots.sh
    private static var asked: String? { UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["page"] as? String }
    @State private var shown = Self.asked != nil
    /// Adding an account is another feature's screen.
    var signIn: (Instance?) -> SignIn

    public init(@ViewBuilder signIn: @escaping (Instance?) -> SignIn) { self.signIn = signIn }

    public var body: some View {
        GlassList {
            AccountsPart(signIn: signIn)
            if let new = updates.newer {
                Section { Link(destination: new.page) { HStack(spacing: 12) { IconTile(.download, Theme.fill); VStack(alignment: .leading, spacing: 2) { Text(T.updateNew(version: new.version)).foregroundStyle(Theme.text).font(Onest.body.weight(.medium)); Text(T.updateHow).font(Onest.caption).foregroundStyle(Theme.text2) } } } }
            }
            Part(T.settingsLook) {
                page(T.settingsAppearance, .palette, 0x6D2FDB) { AppearanceSettings() }
                page(T.settingsTabs, .layoutGrid, 0x1D5FD1) { TabSettings() }
                page(T.settingsCode, .code, 0x0B7285) { CodeSettings() }
                page(T.settingsSwipes, .handFinger, 0xBE185D) { SwipeSettings() }
                page(T.settingsLanguage, .language, 0xC2410C, value: Languages.name(work.preferences.language)) { LanguageSettings() }
            }
            Part(T.settingsSafety) {
                LockToggle()
                page(T.settingsStorage, .deviceFloppy, 0x4F46A5) { StorageSettings() }
            }
            Part(T.settingsAbout) {
                page(T.settingsWhatsNew, .sparkles, 0x9A5B00) { WhatsNewScreen() }
                page(T.settingsAboutApp, .infoCircle, 0x3F3F50, value: AppInfo.version) { AboutScreen() }
            }
        }
        .screen(T.settingsTitle, large: true)
        .task { await updates.check() }
        .navigationDestination(isPresented: $shown) { launched }
    }

    @ViewBuilder private var launched: some View {
        switch Self.asked {
        case "appearance": AppearanceSettings().screen(T.settingsAppearance)
        case "tabs": TabSettings().screen(T.settingsTabs)
        case "code": CodeSettings().screen(T.settingsCode)
        case "swipes": SwipeSettings().screen(T.settingsSwipes)
        case "storage": StorageSettings().screen(T.settingsStorage)
        case "news": WhatsNewScreen().screen(T.settingsWhatsNew)
        default: AboutScreen().screen(T.settingsAboutApp)
        }
    }

    private func page<Page: View>(_ title: String, _ icon: Icon, _ color: UInt32, value: String? = nil, @ViewBuilder _ page: @escaping () -> Page) -> some View {
        NavigationLink { page().screen(title) } label: {
            HStack(spacing: 12) { IconTile(icon, Color(hex: color)); Text(title).foregroundStyle(Theme.text); Spacer(minLength: 0); if let value { Text(value).font(Onest.subheadline).foregroundStyle(Theme.text2) } }
        }
    }
}

private struct AccountsPart<SignIn: View>: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    var signIn: (Instance?) -> SignIn
    @State private var adding = false
    @State private var again: Instance?
    @State private var leaving: Account?

    var body: some View {
        Part(T.settingsAccounts) {
            ForEach(work.book.accounts) { a in
                Button { if a.id != session.id { Haptics.tap(); work.open(a) } } label: {
                    HStack(spacing: 12) {
                        Avatar(a.user, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.user.name).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text)
                            Text(a.demo ? T.settingsDemo : "@\(a.user.username) · \(a.instance.name)").font(Onest.caption).foregroundStyle(Theme.text2).lineLimit(1)
                            if a.id == session.id, let expires = a.server.expires { Text(T.settingsTokenUntil(day: Day.words(expires))).font(Onest.caption).foregroundStyle(soon(expires) ? Theme.warn : Theme.text3) }
                            if a.id == session.id, !a.server.canWrite { Text(T.settingsReadOnly).font(Onest.caption).foregroundStyle(Theme.text3) }
                        }
                        Spacer(minLength: 0)
                        if a.id == session.id { IconView(.check, size: 20).foregroundStyle(Theme.accent) }
                    }
                }
                .accessibilityAddTraits(a.id == session.id ? .isSelected : [])
                .swipeActions { Button(role: .destructive) { leaving = a } label: { Image(icon: .logout) }.accessibilityLabel(T.settingsLeave) }
                .contextMenu { Button(role: .destructive) { leaving = a } label: { MenuLabel(T.settingsLeave, .logout, bad: true) } }
            }
            if session.signedOut { Button { again = session.instance } label: { Label(T.homeSignInAgain, .key) }.tint(Theme.warn) }
            Button { adding = true } label: { Label(T.settingsAdd, .plus) }.tint(Theme.accent)
            Button(role: .destructive) { leaving = session.account } label: { Label(T.settingsLeave, .logout).foregroundStyle(Theme.bad) }
        }
        .sheet(isPresented: $adding) { signIn(nil) }
        .sheet(item: $again) { signIn($0) }
        .confirmationDialog(leaving.map { T.settingsLeaveAsk(name: $0.user.name) } ?? "", isPresented: Binding { leaving != nil } set: { if !$0 { leaving = nil } }, titleVisibility: .visible, presenting: leaving) { a in
            Button(T.settingsLeave, role: .destructive) { work.leave(a) }
        } message: { _ in Text(T.settingsLeaveText) }
    }

    private func soon(_ day: String) -> Bool { Day.date(day).map { $0.timeIntervalSinceNow < 14 * 86400 } ?? false }
}

extension Instance: @retroactive Identifiable { public var id: URL { url } }

private struct LockToggle: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        Toggle(isOn: Binding { work.preferences.locked } set: { on in Task { await set(on) } }) {
            HStack(spacing: 12) { IconTile(.fingerprint, Color(hex: 0x15803D)); Text(T.settingsLock).foregroundStyle(Theme.text) }
        }
        .tint(Theme.accent)
    }
    /// Asked both ways: nobody turns it off on an unlocked phone, or on where it can't work.
    private func set(_ on: Bool) async {
        if (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T.lockReason)) == true { work.preferences.locked = on }
    }
}

struct AppearanceSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        GlassList {
            Part {
                Picker(T.settingsTheme, selection: $work.preferences.look) { Text(T.settingsSystem).tag(Preferences.Look.system); Text(T.settingsLight).tag(Preferences.Look.light); Text(T.settingsDark).tag(Preferences.Look.dark) }.pickerStyle(.segmented)
            }
            Part(T.settingsAccent) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 14) {
                    ForEach(Accent.all) { a in
                        let on = work.preferences.accent == a.id
                        Button { Haptics.tap(); withAnimation(.snappy) { work.preferences.accent = a.id } } label: {
                            VStack(spacing: 6) {
                                Circle().fill(a.gradient).frame(width: 46, height: 46)
                                    .overlay { if on { IconView(.check, size: 22).foregroundStyle(.white) } }
                                    .padding(3).overlay { Circle().strokeBorder(on ? a.tint : .clear, lineWidth: 2) }
                                Text(a.title).font(Onest.caption).foregroundStyle(on ? Theme.text : Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.vertical, 8)
            }
            Part {
                Toggle(T.settingsBackdrop, isOn: $work.preferences.backdrop)
                Toggle(T.settingsCompact, isOn: Binding { work.preferences.density == .compact } set: { work.preferences.density = $0 ? .compact : .roomy })
                Toggle(T.settingsHaptics, isOn: $work.preferences.haptics)
            }
            .tint(Theme.accent)
        }
    }
}

extension Accent {
    var title: String {
        switch id { case "ember": T.accentEmber; case "rose": T.accentRose; case "violet": T.accentViolet; case "ocean": T.accentOcean; case "lagoon": T.accentLagoon; case "moss": T.accentMoss; case "graphite": T.accentGraphite; default: T.accentSunset }
    }
}

struct CodeSettings: View {
    @Environment(Workspace.self) private var work
    private static let sample = """
    // \u{1F342} ponpoko
    struct Branch: Codable {
        let name: String
        var ahead = 12

        func merge(into target: Branch) async throws -> Bool {
            guard name != target.name else { return false }
            return ahead >= 0 && target.ahead == 0
        }
    }
    """
    var body: some View {
        @Bindable var work = work
        GlassList {
            Section { CodeBlock(Self.sample, language: "swift").padding(.vertical, 6) }
            Part(T.settingsCodeTheme) {
                Picker(T.settingsCodeTheme, selection: $work.preferences.codeTheme) { ForEach(CodeTheme.all) { Text($0.name).tag($0.id) } }.pickerStyle(.inline).labelsHidden()
            }
            Part {
                Stepper(value: $work.preferences.codeSize, in: 8...24, step: 1) { ValueRow(T.settingsCodeSize, String(Int(work.preferences.codeSize))) }
                Toggle(T.settingsCodeWraps, isOn: $work.preferences.codeWraps)
                Toggle(T.settingsLigatures, isOn: $work.preferences.ligatures)
            }
            .tint(Theme.accent)
        }
    }
}

struct TabSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        let shown = work.preferences.tabs
        GlassList {
            Part(T.tabsShown, footer: T.tabsText(count: Preferences.mostTabs)) {
                ForEach(shown, id: \.self) { p in Label(p.title, p.icon) }
                    .onMove { work.preferences.tabs.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { i in if work.preferences.tabs.count > 1 { work.preferences.tabs.remove(atOffsets: i) } }
            }
            Part(T.tabsHidden) {
                ForEach(Preferences.Place.allCases.filter { !shown.contains($0) }, id: \.self) { p in
                    Button { withAnimation { work.preferences.tabs.append(p) } } label: { HStack { Label(p.title, p.icon).foregroundStyle(Theme.text); Spacer(); IconView(.plus, size: 18).foregroundStyle(Theme.accent) } }
                        .disabled(shown.count >= Preferences.mostTabs)
                }
            }
        }
        .environment(\.editMode, .constant(.active))
    }
}

struct SwipeSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        GlassList {
            Part(footer: T.swipesText) {
                picker(T.swipesRight, $work.preferences.leading)
                picker(T.swipesLeft, $work.preferences.trailing)
            }
        }
    }
    private func picker(_ title: String, _ value: Binding<Preferences.Swipe>) -> some View {
        Picker(title, selection: value) {
            Text(T.inboxMarkDone).tag(Preferences.Swipe.done)
            Text(T.commonCopyLink).tag(Preferences.Swipe.copyLink)
            Text(T.commonBrowser).tag(Preferences.Swipe.browser)
            Text(T.commonShare).tag(Preferences.Swipe.share)
            Text(T.swipesNothing).tag(Preferences.Swipe.none)
        }
    }
}

enum Languages {
    static func name(_ code: String?) -> String {
        guard let code else { return T.settingsSystem }
        let l = Locale(identifier: code)
        return (l.localizedString(forLanguageCode: code) ?? code).capitalized(with: l)
    }
}

struct LanguageSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        GlassList {
            Part {
                Picker(T.settingsLanguage, selection: $work.preferences.language) {
                    Text(T.settingsSystem).tag(String?.none)
                    ForEach(Lexicon.builtIn, id: \.self) { Text(Languages.name($0)).tag(String?.some($0)) }
                }
                .pickerStyle(.inline).labelsHidden()
            }
        }
    }
}

struct StorageSettings: View {
    @Environment(Workspace.self) private var work
    @State private var size: Int?
    var body: some View {
        GlassList {
            Part(footer: T.storageText) {
                ValueRow(T.storageKept, size.map(bytes) ?? "…")
                Button(T.storageClear, role: .destructive) { Task { await work.cache?.forgetAll(); Pictures.forget(); size = await work.cache?.size; Haptics.done() } }.tint(Theme.bad)
            }
        }
        .task { size = await work.cache?.size ?? 0 }
    }
}

public extension Preferences.Place {
    var title: String {
        switch self { case .home: T.homeTitle; case .inbox: T.inboxTitle; case .reviews: T.reviewsTab; case .issues: T.issuesTitle; case .projects: T.projectsTitle; case .pipelines: T.pipelinesTab; case .activity: T.homeActivity; case .settings: T.settingsTitle }
    }
    var icon: Icon {
        switch self { case .home: .home; case .inbox: .inbox; case .reviews: .gitPullRequest; case .issues: .circleDot; case .projects: .folders; case .pipelines: .rocket; case .activity: .activity; case .settings: .settings }
    }
}
