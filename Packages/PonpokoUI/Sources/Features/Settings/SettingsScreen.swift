import Design
import GitLabAPI
import Glance
import Kit
import LocalAuthentication
import Markup
import Rounds
import SwiftUI
import Texts
import UniformTypeIdentifiers
import Vault

public extension SettingsPage {
    /// Those that have a row and a name; the rest are inside of them.
    static let named: [SettingsPage] = [.account, .appearance, .home, .filters, .questions, .tabs, .swipes, .code, .behaviour, .language, .thoughts, .notices, .outside, .storage, .news, .about]
    var id: String { "\(self)" }

    var title: String {
        switch self { case .account: T.profileTitle; case .appearance: T.settingsAppearance; case .home: T.settingsHome; case .filters: T.filtersTitle; case .questions: T.questionsTitle; case .tabs: T.settingsTabs; case .swipes: T.settingsSwipes; case .code: T.settingsCode; case .behaviour: T.behaviourTitle; case .language: T.settingsLanguage; case .thoughts: T.pocketTitle; case .notices: T.noticesTitle; case .outside: T.outsideTitle; case .storage: T.settingsStorage; case .news: T.settingsWhatsNew; case .about: T.settingsAboutApp; case .licences: T.aboutLicences; case let .licence(id): id }
    }
    var icon: Icon {
        switch self { case .account: .userFilled; case .appearance: .appearance; case .home: .home; case .filters: .filter; case .questions: .question; case .tabs: .tabs; case .swipes: .swipe; case .code: .code; case .behaviour: .adjustments; case .language: .language; case .thoughts, .news: .sparkles; case .notices: .bell; case .outside: .widget; case .storage: .deviceFloppy; case .about: .infoCircle; case .licences, .licence: .file }
    }
    var color: Color {
        switch self { case .account, .tabs: .indigo; case .appearance, .language, .outside, .filters: .blue; case .home: .orange; case .questions: .cyan; case .swipes: .pink; case .code: .teal; case .thoughts, .news: .purple; case .notices: .red; default: .gray }
    }
}

/// Laid out as the system's own Settings: who is here, then rows with tiles, in groups without names.
public struct SettingsScreen<SignIn: View>: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @State private var updates = Updates.shared
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.pushed) private var pushed
    /// Adding an account is another feature's screen.
    var signIn: (Instance?) -> SignIn

    public init(@ViewBuilder signIn: @escaping (Instance?) -> SignIn) { self.signIn = signIn }

    public var body: some View {
        Grouped {
            // from the person's own page the way back leads there
            if !pushed { Section {
                NavigationLink(value: SettingsPage.account) { me }
                if session.signedOut { NavigationLink(value: SettingsPage.account) { Label(T.homeSignInAgain, .key).foregroundStyle(Theme.warn) } }
            } }
            if let new = updates.newer {
                Section {
                    Link(destination: new.page) {
                        HStack(spacing: 16) {
                            Sign(size: 44)
                            VStack(alignment: .leading, spacing: 2) { Text(T.updateNew(version: new.version)).foregroundStyle(.primary); Text(T.updateHow).font(.subheadline).foregroundStyle(.secondary) }
                            Spacer(minLength: 0)
                            Image(icon: .externalLink).foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            Section {
                page(.appearance)
                page(.home)
                page(.filters, value: session.sieves.isEmpty ? nil : String(session.sieves.count))
                if session.server.has(.glql) { page(.questions, value: session.questions.isEmpty ? nil : String(session.questions.count)) }
                page(.tabs)
                page(.swipes)
            }
            Section {
                page(.code, value: Look.shared.code.name)
                page(.behaviour)
                page(.language, value: Speech.name(T.language))
                if Pocket.state != .never { page(.thoughts, value: work.thinks ? T.settingsOn : nil) }
            }
            Section {
                page(.notices, value: work.preferences.notifies ? T.settingsOn : nil)
                page(.outside)
            }
            Section {
                LockToggle()
                if work.preferences.locked { Toggle(isOn: Binding { work.preferences.shows } set: { work.preferences.shows = $0 }) { TileLabel(T.outsideShows, .eye, .gray) } }
            } footer: { if work.preferences.locked { Text(T.outsideShowsAbout) } }
            Section {
                page(.storage)
            }
            Section {
                page(.news)
                page(.about, value: AppInfo.version)
            }
        }
        .screen(T.settingsTitle, large: true)
        .task { await updates.check() }
    }

    private var me: some View {
        HStack(spacing: 16) {
            Avatar(session.me, size: type.isAccessibilitySize ? 40 : 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.me.name).font(.title3.weight(.semibold)).lineLimit(type.isAccessibilitySize ? 2 : 1)
                Text(session.account.demo ? T.settingsDemo : "@\(session.me.username) · \(session.instance.name)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize { Faces(work.book.accounts.filter { $0.id != session.id }.map(\.user), size: 26) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func page(_ page: SettingsPage, value: String? = nil) -> some View {
        NavigationLink(value: page) { TileLabel(page.title, page.icon, page.color, value: value) }
    }
}

/// What a page of the settings shows.
public struct SettingsPageScreen<SignIn: View>: View {
    var page: SettingsPage
    var signIn: (Instance?) -> SignIn
    public init(_ page: SettingsPage, @ViewBuilder signIn: @escaping (Instance?) -> SignIn) { self.page = page; self.signIn = signIn }

    public var body: some View {
        switch page {
        case .account: ProfileScreen(showsSettings: false, signIn: signIn)
        case .appearance: AppearanceSettings().screen(page.title)
        case .home: ArrangeCards().screen(page.title)
        case .tabs: TabSettings().screen(page.title)
        case .thoughts: PocketSettings().screen(page.title)
        case .swipes: SwipeSettings().screen(page.title)
        case .filters: SievesScreen()
        case .questions: QuestionsScreen()
        case .code: CodeSettings().screen(page.title)
        case .behaviour: BehaviourSettings().screen(page.title)
        case .language: LanguageSettings().screen(page.title)
        case .notices: NoticeSettings().screen(page.title)
        case .outside: OutsideSettings().screen(page.title)
        case .storage: StorageSettings().screen(page.title)
        case .news: WhatsNewScreen()
        case .about: AboutScreen().screen(page.title)
        case .licences: LicencesScreen().screen(page.title)
        case let .licence(id): LicenceScreen(id: id).screen(page.title)
        }
    }
}

/// The person: who they are and what they have been doing, their accounts one tap apart, and the way to the settings.
public struct ProfileScreen<SignIn: View>: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @Environment(\.sections) private var sections
    var signIn: (Instance?) -> SignIn
    /// The settings have their own way here, and needn't be offered again.
    var showsSettings: Bool
    @State private var days = Loaded<Days>()
    @State private var mood = Loaded<Mood>()
    @State private var minding = false
    @State private var adding = false
    @State private var again: Instance?
    @State private var leaving: Account?
    /// As many as there is room for.
    @State private var weeks = 0

    public init(showsSettings: Bool = true, @ViewBuilder signIn: @escaping (Instance?) -> SignIn) { self.showsSettings = showsSettings; self.signIn = signIn }

    public var body: some View {
        let account = session.account
        Grouped {
            Section { head(account) }.listRowBackground(Color.clear).listRowInsets(.init(top: 4, leading: 4, bottom: 4, trailing: 4))
            if session.signedOut { Section { Button(T.homeSignInAgain) { again = session.instance } } footer: { Text(T.errorSignedOutText) } }
            Section(T.profileAccounts) {
                ForEach(work.book.accounts) { a in
                    Button { if a.id != session.id { Haptics.tap(); work.open(a) } } label: {
                        NamedRow(a.user.name, a.demo ? T.settingsDemo : "@\(a.user.username) · \(a.instance.name)") { Avatar(a.user, size: 32) } trail: { if a.id == session.id { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) } }
                    }
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(a.id == session.id ? .isSelected : [])
                    .swipeActions { Button(T.settingsLeave, role: .destructive) { leaving = a } }
                    .contextMenu { Button(role: .destructive) { leaving = a } label: { Label(T.settingsLeave, .logout) } }
                }
                Button { adding = true } label: { Label(T.settingsAdd, .plus) }
            }
            Section {
                NavigationLink(value: Place.user(account.user.username)) { TileLabel(T.profilePage, .user, .blue) }
                NavigationLink(value: Place.digest) { TileLabel(T.digestTitle, .stand, .green) }
                NavigationLink(value: Preferences.Place.activity) { TileLabel(T.homeActivity, .activity, .pink) }
                if showsSettings { NavigationLink(value: Preferences.Place.settings) { TileLabel(T.settingsTitle, .settings, .gray) } }
            }
            Part(T.ownTitle) {
                NavigationLink(value: Place.own(.keys)) { TileLabel(T.accountKeys, .key, .gray) }
                NavigationLink(value: Place.own(.gpg)) { TileLabel(T.ownGpg, .shieldLock, .teal) }
                NavigationLink(value: Place.own(.emails)) { TileLabel(T.accountEmails, .at, .indigo) }
            }
            Section {
                ValueRow(T.settingsServer, account.instance.name)
                ValueRow(T.settingsVersion, "GitLab \(account.server.version)")
                NavigationLink { AccessScreen() } label: {
                    LabeledContent(T.settingsAccess) {
                        if let expires = account.server.expires, soon(expires) { Text(T.tokenUntil(day: Day.words(expires))).foregroundStyle(Theme.warn.ink) } else { Text(account.server.canWrite ? T.settingsFull : T.settingsReadOnly) }
                    }
                }
            }
            if !account.demo {
                Part(T.accountWeb, footer: T.accountWebText) {
                    web(T.accountPassword, .key, .orange, "user_settings/password/edit")
                    web(T.accountTwoFactor, .shieldLock, .green, "profile/two_factor_auth")
                    web(T.accountSessions, .window, .blue, "user_settings/active_sessions")
                }
            }
            Section { Button(T.settingsLeave, role: .destructive) { leaving = session.account }.frame(maxWidth: .infinity) }
        }
        .screen(T.profileTitle)
        .task(id: session.changes) { await mood.load("mood", session) { try await $0.get(Calls.mood) } }
        .sheet(isPresented: $minding) { MoodSheet(mood.value ?? Mood()) { mood.value = $0 } }
        .task(id: weeks) {
            // months of a busy person are counted in a few goes, the newest first
            guard weeks > 0 else { return }
            for _ in 0..<5 {
                await days.load("profile days", session) { try await $0.days(of: account.user.id, weeks * 7, known: days.value) }
                if Task.isCancelled || days.failure != nil || days.value?.knows(weeks * 7) == true { break }
            }
        }
        .sheet(isPresented: $adding) { signIn(nil) }
        .sheet(item: $again) { signIn($0) }
        .confirmationDialog(leaving.map { T.settingsLeaveAsk(name: $0.user.name) } ?? "", isPresented: Binding { leaving != nil } set: { if !$0 { leaving = nil } }, titleVisibility: .visible, presenting: leaving) { a in
            Button(T.settingsLeave, role: .destructive) { work.leave(a) }
        } message: { _ in Text(T.settingsLeaveText) }
    }

    /// A page only the server itself has. It asks to sign in there: the app's token opens no web pages.
    private func web(_ title: String, _ icon: Icon, _ color: Color, _ page: String) -> some View {
        Link(destination: session.instance.url.appending(path: "-/" + page)) { TileRow(title, icon, color) { Image(icon: .externalLink).font(.footnote).foregroundStyle(.tertiary) } }.foregroundStyle(.primary)
    }

    private func head(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTop(account.user.name) { OwnAvatar(size: 72) } under: { Text(account.demo ? T.settingsDemo : "@\(account.user.username)").font(.subheadline).foregroundStyle(.secondary) }
            status
            if days.value != nil || days.failure == nil {
                VStack(alignment: .leading, spacing: 8) {
                    DaysGrid(days.value ?? Days(), tint: Theme.accent).frame(height: 116).frame(maxWidth: 680, alignment: .leading)
                        .onGeometryChange(for: Int.self) { DaysGrid.weeks($0.size) } action: { weeks = $0 }
                    Text(days.value.flatMap { $0.knows(weeks * 7) ? T.profileActions(count: $0.total(weeks * 7), weeks: String(weeks)) : nil } ?? " ").font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// What others see next to the name; a tap changes it.
    @ViewBuilder private var status: some View {
        if let now = mood.value {
            let line = HStack(spacing: 12) {
                if now.isEmpty { Label(T.moodSet, .smile).font(.subheadline.weight(.medium)).foregroundStyle(Theme.accent) } else {
                    VStack(alignment: .leading, spacing: 2) { MoodLine(now); if let end = now.clearStatusAt { Text(T.moodUntil(time: Ago.exact(end))).font(.footnote).foregroundStyle(.secondary) } }
                }
                Spacer(minLength: 0)
                if session.canWrite, !now.isEmpty { Image(icon: .pencil).font(.subheadline).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 44).background(Theme.surface, in: .rect(cornerRadius: 16, style: .continuous)).contentShape(.rect)
            if session.canWrite { Button { minding = true } label: { line }.buttonStyle(Pressed()).foregroundStyle(.primary).accessibilityHint(T.moodTitle).opens("mood") { minding = true } } else if !now.isEmpty { line }
        }
    }

    private func soon(_ day: String) -> Bool { Day.date(day).map { $0.timeIntervalSinceNow < 14 * 86400 } ?? false }
}

extension Instance: @retroactive Identifiable { public var id: URL { url } }

private struct LockToggle: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        Toggle(isOn: Binding { work.preferences.locked } set: { on in Task { await set(on) } }) { TileLabel(T.settingsLock, .faceid, .green) }
    }
    /// Asked both ways: nobody turns it off on an unlocked phone, or on where it can't work.
    private func set(_ on: Bool) async {
        if (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T.lockReason)) == true { work.preferences.locked = on; if work.preferences.hides { Finder.forgetAll() } }
    }
}

// MARK: appearance

struct AppearanceSettings: View {
    @Environment(Workspace.self) private var work
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var work = work
        Grouped {
            Part(T.settingsTheme) {
                HStack(spacing: 0) {
                    phone(.light, T.settingsLight)
                    phone(.dark, T.settingsDark)
                }
                .padding(.vertical, 8)
                Toggle(T.settingsAutomatic, isOn: Binding { work.preferences.look == .system } set: { work.preferences.look = $0 ? .system : scheme == .dark ? .dark : .light })
            }
            Part(T.settingsAccent) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 4)], spacing: 8) {
                    ForEach(Accent.all) { a in
                        let on = work.preferences.accent == a.id
                        Button { Haptics.tap(); withAnimation(.snappy) { work.preferences.accent = a.id } } label: {
                            Circle().fill(a.color.gradient).frame(width: 36, height: 36)
                                .overlay { if on { Image(icon: .check).font(.headline).foregroundStyle(.white) } }
                                .padding(4).overlay { Circle().strokeBorder(on ? a.color : .clear, lineWidth: 2.5) }
                        }
                        .buttonStyle(.plain).accessibilityLabel(a.title).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            AppIconPart()
            Section {
                Toggle(T.settingsGlow, isOn: $work.preferences.glow)
                Toggle(T.settingsCompact, isOn: Binding { work.preferences.density == .compact } set: { work.preferences.density = $0 ? .compact : .roomy })
                Toggle(T.settingsHaptics, isOn: $work.preferences.haptics)
            } footer: { Text(T.settingsGlowText) }
        }
    }

    private func phone(_ look: Preferences.Look, _ title: String) -> some View {
        let on = work.preferences.look == look || work.preferences.look == .system && (scheme == .dark) == (look == .dark)
        return Button { Haptics.tap(); withAnimation { work.preferences.look = look } } label: {
            VStack(spacing: 12) {
                PhonePicture().environment(\.colorScheme, look == .dark ? .dark : .light)
                Text(title).font(.subheadline)
                Image(icon: on ? .circleCheckFilled : .circle).font(.title2).foregroundStyle(on ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.tertiary)).contentTransition(.symbolEffect(.replace))
            }
            .frame(maxWidth: .infinity).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}

/// A small phone with the app's home screen on it.
private struct PhonePicture: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack { Capsule().fill(.primary).frame(width: 30, height: 6); Spacer(); Circle().fill(Theme.accent.gradient).frame(width: 9, height: 9) }.padding(.bottom, 1)
            HStack(spacing: 5) { tile(.indigo); tile(.blue) }
            HStack(spacing: 5) { tile(.red); tile(.green) }
            VStack(alignment: .leading, spacing: 5) {
                ForEach([28.0, 38, 22], id: \.self) { w in HStack(spacing: 4) { Circle().fill(Theme.accent.opacity(0.7)).frame(width: 8, height: 8); Capsule().fill(.secondary).opacity(0.5).frame(width: w, height: 4) } }
            }
            .padding(6).frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface, in: .rect(cornerRadius: 7))
            Spacer(minLength: 0)
            Capsule().fill(Theme.surface).frame(height: 13).overlay { HStack(spacing: 8) { ForEach(0..<4, id: \.self) { Circle().fill($0 == 0 ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.tertiary)).frame(width: 5, height: 5) } } }
        }
        .padding(9)
        .frame(width: 84, height: 166)
        .background(Theme.bg, in: .rect(cornerRadius: 18, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(uiColor: .separator), lineWidth: 1) }
    }
    private func tile(_ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) { Circle().fill(color).frame(width: 9, height: 9); Capsule().fill(.secondary).opacity(0.5).frame(width: 16, height: 3) }
            .padding(5).frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface, in: .rect(cornerRadius: 7))
    }
}

private struct AppIconPart: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        if UIApplication.shared.supportsAlternateIcons {
            Part(T.settingsIcon) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 4)], spacing: 16) {
                    ForEach(AppIcon.all) { icon in
                        let on = work.preferences.icon == icon.id
                        Button { choose(icon) } label: {
                            VStack(spacing: 8) {
                                Sign(size: 60, icon).overlay { RoundedRectangle(cornerRadius: 15.6, style: .continuous).strokeBorder(Color(uiColor: .separator), lineWidth: 0.5) }
                                    .padding(4).overlay { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(on ? Theme.accent : .clear, lineWidth: 2.5) }
                                Text(icon.title).font(.caption).foregroundStyle(on ? .primary : .secondary).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
    private func choose(_ icon: AppIcon) {
        Haptics.tap()
        Task {
            do { try await UIApplication.shared.setAlternateIconName(icon.id); withAnimation(.snappy) { work.preferences.icon = icon.id } } catch { work.notice = Notice(error.localizedDescription, .alertTriangle, .bad) }
        }
    }
}

extension AppIcon {
    var title: String { switch id { case "Ember": T.iconEmber; case "Rose": T.iconRose; case "Violet": T.iconViolet; case "Ocean": T.iconOcean; case "Moss": T.iconMoss; case "Night": T.iconNight; case "Paper": T.iconPaper; default: T.iconSunset } }
}
extension Accent {
    var title: String {
        switch id { case "blue": T.accentBlue; case "purple": T.accentPurple; case "pink": T.accentPink; case "red": T.accentRed; case "orange": T.accentOrange; case "green": T.accentGreen; case "teal": T.accentTeal; case "graphite": T.accentGraphite; default: T.accentIndigo }
    }
}

// MARK: code

struct CodeSettings: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(Workspace.self) private var work
    @State private var brings = false
    private static let sample = """
    struct Branch: Codable {
        let name: String
        var ahead = 12

        // fast-forward only
        func merge(into target: Branch) -> Bool {
            name != target.name && ahead >= 0
        }
    }
    """
    var body: some View {
        @Bindable var work = work
        Grouped {
            Section {
                CodeSample(Self.sample, language: "swift").listRowInsets(EdgeInsets()).listRowBackground(Look.shared.code.paper)
            }
            Part(T.settingsCodeTheme) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) { ForEach(CodeTheme.all) { theme($0) }; ForEach(work.preferences.ownThemes) { own in theme(CodeTheme(own)).contextMenu { Button(role: .destructive) { remove(own) } label: { Label(T.commonDelete, .trash) } } } }.padding(.horizontal, 16).padding(.vertical, 12)
                }
                .listRowInsets(EdgeInsets())
            }
            Section { Button { brings = true } label: { Label(T.codeBringTheme, .download) } } footer: { Text(T.codeBringThemeText) }
            Part(T.settingsFont) {
                Picker(T.settingsFont, selection: $work.preferences.codeFace) { ForEach(CodeFace.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) } }.pickerStyle(.segmented).labelsHidden()
                HStack(spacing: 12) {
                    Text("A").font(.footnote)
                    Slider(value: $work.preferences.codeSize, in: 9...20, step: 1).accessibilityLabel(T.settingsCodeSize)
                    Text("A").font(.title2)
                }
                .foregroundStyle(.secondary)
            }
            Section {
                Toggle(T.settingsCodeWraps, isOn: $work.preferences.codeWraps)
                Toggle(T.settingsLigatures, isOn: $work.preferences.ligatures).disabled(work.preferences.codeFace != CodeFace.jetbrains.rawValue)
            }
            Part(T.codeChanges, footer: T.diffSplitsText) {
                Toggle(T.diffSplits, isOn: $work.preferences.splits)
                Toggle(isOn: $work.preferences.distinct) {
                    HStack(spacing: 12) {
                        Text(T.codeDistinct)
                        Spacer(minLength: 0)
                        let look = Look.shared.code
                        Text("+").foregroundStyle(look.plus).frame(width: 28, height: 28).background(look.addedStrong, in: .rect(cornerRadius: 8)).accessibilityHidden(true)
                        Text("−").foregroundStyle(look.minus).frame(width: 28, height: 28).background(look.removedStrong, in: .rect(cornerRadius: 8)).accessibilityHidden(true)
                    }
                    .font(.body)
                }
            }
            Part(T.codeEditor) {
                Picker(T.codeIndent, selection: $work.preferences.indent) {
                    Text(T.codeIndentFile).tag(Preferences.Indent.file)
                    Text(T.codeIndentSpaces(count: 2)).tag(Preferences.Indent.two)
                    Text(T.codeIndentSpaces(count: 4)).tag(Preferences.Indent.four)
                    Text(T.codeIndentSpaces(count: 8)).tag(Preferences.Indent.eight)
                    Text(T.codeIndentTab).tag(Preferences.Indent.tab)
                }
                Toggle(T.codeNumbers, isOn: $work.preferences.numbers)
                Toggle(T.codeInvisibles, isOn: $work.preferences.invisibles)
            }
        }
        .fileImporter(isPresented: $brings, allowedContentTypes: [.json, .text], allowsMultipleSelection: true) { if case let .success(files) = $0 { bring(files) } }
    }

    /// Files of themes: the last one is put on at once.
    private func bring(_ files: [URL]) {
        for file in files {
            let open = file.startAccessingSecurityScopedResource()
            defer { if open { file.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: file), let theme = try? OwnTheme(vscode: data, name: file.deletingPathExtension().lastPathComponent) else {
                work.notice = Notice(T.codeNotTheme(file: file.lastPathComponent), .alertTriangle, .bad)
                continue
            }
            withAnimation(.snappy) {
                work.preferences.ownThemes.removeAll { $0.id == theme.id }
                work.preferences.ownThemes.append(theme)
                work.preferences.codeTheme = theme.id
            }
        }
    }
    private func remove(_ own: OwnTheme) {
        withAnimation(.snappy) {
            work.preferences.ownThemes.removeAll { $0.id == own.id }
            if work.preferences.codeTheme == own.id { work.preferences.codeTheme = Preferences().codeTheme }
        }
    }

    private func theme(_ t: CodeTheme) -> some View {
        let on = work.preferences.codeTheme == t.id
        return Button { Haptics.tap(); withAnimation(.snappy) { work.preferences.codeTheme = t.id } } label: {
            VStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    line([(.word, 16), (.type, 24)]); line([(.function, 20), (.string, 18)], 8); line([(.number, 12), (.comment, 26)], 8); line([(.string, 30)])
                }
                .padding(10).frame(width: 92, height: 64, alignment: .leading)
                .background(t.paper, in: .rect(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(on ? Theme.accent : Color(uiColor: .separator), lineWidth: on ? 2.5 : 0.5) }
                Text(t.name).font(.caption).lineLimit(2).multilineTextAlignment(.center).frame(width: type.isAccessibilitySize ? 156 : 92).foregroundStyle(on ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
        func line(_ parts: [(Highlight.Mark, CGFloat)], _ indent: CGFloat = 0) -> some View {
            HStack(spacing: 4) { ForEach(parts.indices, id: \.self) { Capsule().fill(Color(uiColor: t.color(parts[$0].0))).frame(width: parts[$0].1, height: 4) } }.padding(.leading, indent)
        }
    }
}

// MARK: the rest

struct TabSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        let sieves = work.session?.sieves ?? [], offers = (work.session?.offers ?? Preferences.Place.allCases).map(Preferences.Spot.place) + sieves.map { .filter($0.id) }
        // a filter of another account keeps its tab there, though it isn't seen here
        Arranging(T.tabsShown, T.tabsHidden, note: T.tabsText(count: Preferences.mostTabs), all: offers, most: Preferences.mostTabs, least: 1, shown: Binding { work.preferences.tabs.filter(offers.contains) } set: { work.preferences.tabs = $0 }) { spot in
            switch spot { case let .place(p): (p.title, p.icon, p.color); case let .filter(id): (sieves.first { $0.id == id }?.name ?? "", .filter, .blue) }
        } extra: {
            Section { Toggle(T.tabsFolds, isOn: $work.preferences.folds) } footer: { Text(T.tabsFoldsText) }
        }
    }
}

/// What the model of the device does here, and the switch for it.
struct PocketSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        Grouped {
            if Pocket.state == .later { Section { Label { Text(T.pocketLater) } icon: { Image(icon: .infoCircle).foregroundStyle(Theme.warn) } } }
            Section { Toggle(T.pocketHelps, isOn: $work.preferences.thinks) } footer: { Text(T.pocketAbout) }
            Section {
                TileLabel(T.pocketDoesJobs, .terminal2, .red)
                TileLabel(T.pocketDoesTalks, .message, .green)
                TileLabel(T.pocketDoesCommits, .gitCommit, .indigo)
                TileLabel(T.pocketDoesMerges, .gitPullRequest, .purple)
            }
        }
    }
}

struct SwipeSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        Grouped {
            Part(footer: T.swipesText) {
                picker(T.swipesRight, $work.preferences.leading)
                picker(T.swipesLeft, $work.preferences.trailing)
            }
        }
    }
    private func picker(_ title: String, _ value: Binding<Preferences.Swipe>) -> some View {
        Picker(title, selection: value) {
            Label(T.inboxMarkDone, .check).tag(Preferences.Swipe.done)
            Label(T.commonCopyLink, .link).tag(Preferences.Swipe.copyLink)
            Label(T.commonBrowser, .browser).tag(Preferences.Swipe.browser)
            Label(T.commonShare, .share).tag(Preferences.Swipe.share)
            Text(T.swipesNothing).tag(Preferences.Swipe.none)
        }
    }
}

/// All the settings in a file, to be sent to another device or put away. Accounts and tokens are not among them.
nonisolated struct SettingsFile: Transferable {
    var preferences: Preferences
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { file in
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            return try encoder.encode(file.preferences)
        }
        .suggestedFileName("Ponpoko settings.json")
    }
}

/// What the app does by itself until it is told otherwise.
struct BehaviourSettings: View {
    @Environment(Workspace.self) private var work
    var body: some View {
        @Bindable var work = work
        Grouped {
            Part(T.behaviourDates) {
                choice(Ago.words(.now.addingTimeInterval(-10800)), !work.preferences.exactDates) { work.preferences.exactDates = false }
                choice(Date.now.addingTimeInterval(-10800).formatted(Date.FormatStyle(locale: T.locale).day().month().hour().minute()), work.preferences.exactDates) { work.preferences.exactDates = true }
            }
            Section {
                Picker(T.behaviourPictures, selection: $work.preferences.pictures) {
                    Text(T.behaviourAlways).tag(Preferences.Pictures.always)
                    Text(T.behaviourWifi).tag(Preferences.Pictures.wifi)
                    Text(T.behaviourNever).tag(Preferences.Pictures.never)
                }
            } footer: { Text(T.behaviourPicturesText) }
            Section { Toggle(T.behaviourInside, isOn: $work.preferences.staysInside) } footer: { Text(T.behaviourInsideText) }
            Part(T.behaviourMerging, footer: T.behaviourMergingText) {
                habit(T.mrSquash, $work.preferences.squash)
                habit(T.mrRemoveBranch, $work.preferences.removesBranch)
            }
        }
    }
    private func habit(_ title: String, _ value: Binding<Preferences.Habit>) -> some View {
        Picker(title, selection: value) {
            Text(T.behaviourAsked).tag(Preferences.Habit.asked)
            Text(T.behaviourAlways).tag(Preferences.Habit.always)
            Text(T.behaviourNever).tag(Preferences.Habit.never)
        }
    }
    private func choice(_ title: String, _ on: Bool, _ set: @escaping () -> Void) -> some View {
        Button(action: set) { HStack { Text(title).foregroundStyle(Color.primary); Spacer(); if on { Image(icon: .check).fontWeight(.semibold) } }.contentShape(.rect) }.accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct StorageSettings: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @State private var size: Int?
    @State private var brings = false
    @State private var asksReset = false
    var body: some View {
        Grouped {
            Section {
                ForEach(session.offline.copies) { copy in
                    NavigationLink(value: Place.taken(ProjectID(path: copy.project))) { NamedRow(copy.project.split(separator: "/").last.map(String.init) ?? copy.project, "\(copy.ref) · \(Ago.words(copy.at))") { Avatar(copy.project.split(separator: "/").last.map(String.init) ?? "", nil, size: 36, square: true) } trail: { Text(bytes(copy.bytes)).foregroundStyle(.secondary) } }
                        .swipeActions { Button(role: .destructive) { withAnimation { session.offline.remove(copy) } } label: { Label(T.commonDelete, .trash) } }
                }
                if session.offline.copies.isEmpty { Text(T.offlineNone).foregroundStyle(.secondary) }
            } header: { Text(T.offlineTitle) } footer: { Text(T.offlineWhat(issues: String(Offline.mostIssues), reviews: String(Offline.mostReviews))) }
            Part(footer: T.storageText) { ValueRow(T.storageKept, size.map(bytes) ?? "…") }
            if work.cloud.isThere {
                Section { Toggle(T.storageCloud, isOn: Binding { work.preferences.syncs } set: { on in withAnimation { if on { work.cloud.begin() } else { work.preferences.syncs = false } } }) } footer: { Text(T.storageCloudText) }
            }
            Section {
                ShareLink(item: SettingsFile(preferences: work.preferences), preview: SharePreview(T.storageFile)) { Label(T.storageExport, .share) }
                Button { brings = true } label: { Label(T.storageImport, .download) }
                Button(role: .destructive) { asksReset = true } label: { Label(T.storageReset, .undo) }.tint(Theme.bad).listItemTint(Theme.bad)
                    .confirmationDialog(T.storageResetAsk, isPresented: $asksReset, titleVisibility: .visible) { Button(T.storageReset, role: .destructive) { withAnimation { work.preferences = work.preferences.brought(from: Preferences()) }; Haptics.done() } }
            } header: { Text(T.settingsTitle) } footer: { Text(T.storageExportText) }
            Section { Button(T.storageClear, role: .destructive) { Task { await work.cache?.forgetAll(); Pictures.forget(); size = await work.cache?.size; Haptics.done() } }.frame(maxWidth: .infinity) }
        }
        .task { size = await work.cache?.size ?? 0 }
        .fileImporter(isPresented: $brings, allowedContentTypes: [.json]) { if case let .success(file) = $0 { bring(file) } }
    }

    private func bring(_ file: URL) {
        let open = file.startAccessingSecurityScopedResource()
        defer { if open { file.stopAccessingSecurityScopedResource() } }
        // any JSON would do for a tolerant reader: a file of ours says at least how the app looks
        guard let data = try? Data(contentsOf: file), let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any], raw["look"] != nil, raw["accent"] != nil, let theirs = try? JSONDecoder().decode(Preferences.self, from: data) else {
            work.notice = Notice(T.storageNotFile, .alertTriangle, .bad)
            return
        }
        withAnimation { work.preferences = work.preferences.brought(from: theirs) }
        work.notice = Notice(T.storageImported, .check, .good)
        Haptics.done()
    }
}
