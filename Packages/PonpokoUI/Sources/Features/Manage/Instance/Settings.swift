import CoreImage.CIFilterBuiltins
import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What is set for everybody at once.
struct InstanceSettings: View {
    @State private var desk = Console(.instance)
    private var reach: [(String, String)] { Reach.all.map { ($0, Reach.words($0)) } }

    var body: some View {
        SetupPage(title: T.adminSettings, desk: desk) { _ in
            Part(T.instanceDoor) {
                SetupSwitch(T.instanceSignUp, T.instanceSignUpText, "signup_enabled", desk)
                SetupSwitch(T.instanceApprove, nil, "require_admin_approval_after_user_signup", desk)
                SetupChoice(T.instanceConfirm, "email_confirmation_setting", [("off", T.instanceConfirmOff), ("soft", T.instanceConfirmSoft), ("hard", T.instanceConfirmHard)], desk)
                SetupSwitch(T.instancePassword, T.instancePasswordText, "password_authentication_enabled_for_web", desk)
            }
            Part(T.instanceSafety) {
                SetupSwitch(T.setupTwoFactor, nil, "require_two_factor_authentication", desk)
                SetupText(T.instanceGrace, "48", "two_factor_grace_period", number: true, about: T.instanceGraceText, desk)
                SetupSwitch(T.instanceMode, T.instanceModeText, "admin_mode", desk)
                SetupText(T.instanceSession, "10080", "session_expire_delay", number: true, about: T.instanceSessionText, desk)
            }
            Part(T.instancePeople) {
                SetupSwitch(T.instanceExternal, T.residentExternalText, "user_default_external", desk)
                SetupSwitch(T.instanceGroups, nil, "can_create_group", desk)
                SetupText(T.residentLimit, "100000", "default_projects_limit", number: true, desk)
            }
            Part(T.instanceNew) {
                SetupChoice(T.instanceProjectReach, "default_project_visibility", reach, desk)
                SetupChoice(T.instanceGroupReach, "default_group_visibility", reach, desk)
                SetupText(T.instanceKept, "30", "deletion_adjourned_period", number: true, about: T.instanceKeptText, desk)
            }
            Part("CI/CD") {
                SetupSwitch(T.ciShared, nil, "shared_runners_enabled", desk)
                SetupSwitch("Auto DevOps", nil, "auto_devops_enabled", desk)
                SetupSwitch(T.ciArtifacts, T.ciArtifactsText, "keep_latest_artifact", desk)
                SetupText(T.instanceArtifacts, "100", "max_artifacts_size", number: true, about: T.instanceMegabytes, desk)
                SetupText(T.instanceArtifactsLife, "30 days", "default_artifacts_expire_in", about: T.instanceArtifactsLifeText, desk)
            }
            Section {
                SetupText(T.instanceAttachment, "100", "max_attachment_size", number: true, about: T.instanceMegabytes, desk)
                SetupSwitch("Gravatar", T.instanceGravatar, "gravatar_enabled", desk)
                SetupSwitch(T.instanceVersion, nil, "version_check_enabled", desk)
                SetupSwitch(T.instancePing, T.instancePingText, "usage_ping_enabled", desk)
            }
        }
    }
}

// MARK: looks

struct AppearanceScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var desk = Console(looksOf: .instance)

    var body: some View {
        SetupPage(title: T.adminAppearance, desk: desk) { look in
            Part(T.lookSignIn) {
                SetupText(T.commonName, "GitLab", "title", long: true, desk)
                SetupText(T.issueDescription, "", "description", long: true, about: T.lookMarkdown, desk)
            }
            Section {
                SetupText(T.lookHeader, "", "header_message", long: true, desk)
                SetupText(T.lookFooter, "", "footer_message", long: true, desk)
                colour(T.lookGround, "message_background_color", look)
                colour(T.lookInk, "message_font_color", look)
                SetupSwitch(T.lookLetters, nil, "email_header_and_footer_enabled", desk)
            } header: { Text(T.lookBars) } footer: {
                if let words = [look.text("header_message"), look.text("footer_message")].compactMap(\.self).first(where: { !$0.isEmpty }) {
                    Text(words).font(.footnote.weight(.medium)).foregroundStyle(Color(css: look.text("message_font_color") ?? "") ?? .white).padding(8).frame(maxWidth: .infinity).background(Color(css: look.text("message_background_color") ?? "") ?? .orange, in: .rect(cornerRadius: 8)).padding(.top, 8)
                }
            }
            Part(T.lookHints, footer: T.lookMarkdown) {
                SetupText(T.lookNewProject, "", "new_project_guidelines", long: true, desk)
                SetupText(T.membersTitle, "", "member_guidelines", long: true, desk)
                SetupText(T.lookPicture, "", "profile_image_guidelines", long: true, desk)
            }
        }
    }

    private func colour(_ title: String, _ key: String, _ look: Setup) -> some View {
        ColorPicker(title, selection: Binding { Color(css: look.text(key) ?? "") ?? .gray } set: { new in desk.loaded.value?[key] = .string(new.css) }, supportsOpacity: false)
            // the wheel sends a colour for every step of the finger: the server is told the last
            .task(id: look.text(key)) { [was = look.text(key)] in
                guard (try? await Task.sleep(for: .seconds(1))) != nil, let was, was != saved[key], saved[key] != nil else { saved[key] = saved[key] ?? was; return }
                saved[key] = was
                await desk.set([key: .string(was)], session, work)
            }
    }
    @State private var saved: [String: String] = [:]
}

extension Color {
    /// `#1D5FD1`
    var css: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: nil)
        return String(format: "#%02X%02X%02X", Int((min(max(r, 0), 1) * 255).rounded()), Int((min(max(g, 0), 1) * 255).rounded()), Int((min(max(b, 0), 1) * 255).rounded()))
    }
}

// MARK: words for everybody

extension Announcement {
    static func ground(_ theme: String?) -> Color {
        let css = switch theme { case "light-indigo": "#6666C4"; case "blue": "#2261A1"; case "light-blue": "#5490CA"; case "green": "#1D6B3F"; case "light-green": "#3A9A5F"; case "red": "#AE1800"; case "light-red": "#DB3B21"; case "dark": "#3A383F"; case "light": "#DCDCDE"; default: "#41419F" }
        return Color(css: css) ?? .indigo
    }
    static func ink(_ theme: String?) -> Color { theme == "light" ? .black : .white }
}

struct AnnouncementsScreen: View {
    var body: some View {
        Things(title: T.adminAnnouncements, icon: .megaphone, empty: T.announcementsNone, about: T.announcementsAbout, adds: T.announcementNew,
               removal: .init(ask: { _ in T.announcementDeleteAsk }) { Calls.delete(announcement: $0.id) },
               ask: { try await $0.page(Calls.announcements, 1, size: 100).items }) { a in
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Announcement.ground(a.theme)).frame(width: 30, height: 30).overlay { Image(icon: a.isNotice ? .message : .megaphone).font(.footnote.weight(.semibold)).foregroundStyle(Announcement.ink(a.theme)) }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(a.message).lineLimit(3)
                    HStack(spacing: 8) {
                        if a.active == true { Mark(T.announcementShown, .eye, Theme.ok) }
                        if let from = a.startsAt, let to = a.endsAt { Text((from..<max(from, to)).formatted(to.timeIntervalSince(from) < 129_600 ? .interval.day().month(.abbreviated).hour().minute().locale(T.locale) : .interval.day().month(.abbreviated).locale(T.locale))).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                    }
                }
            }
            .accessibilityElement(children: .combine)
        } sheet: { AnnouncementEditor(announcement: $0) }
    }
}

private struct AnnouncementEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var announcement: Announcement?
    @State private var text: String
    @State private var kind: String
    @State private var theme: String
    @State private var from: Date
    @State private var to: Date
    @State private var closes: Bool
    @State private var path: String

    init(announcement a: Announcement?) {
        announcement = a
        _text = State(initialValue: a?.message ?? "")
        _kind = State(initialValue: a?.broadcastType ?? "banner")
        _theme = State(initialValue: a?.theme ?? "indigo")
        _from = State(initialValue: a?.startsAt ?? .now)
        _to = State(initialValue: a?.endsAt ?? .now.addingTimeInterval(86400))
        _closes = State(initialValue: a?.dismissable ?? true)
        _path = State(initialValue: a?.targetPath ?? "")
    }

    var body: some View {
        EditSheet(announcement == nil ? T.announcementNew : T.commonEdit, confirm: announcement == nil ? T.commonCreate : T.commonSave, ready: !text.allSatisfy(\.isWhitespace) && to > from,
                  removal: announcement.map { a in .init(ask: T.announcementDeleteAsk, nil, work, session) { Calls.delete(announcement: a.id) } }, save: save) {
            Section { TextField(T.announcementText, text: $text, axis: .vertical).lineLimit(2...8) } footer: { Text(T.lookMarkdown) }
            Section {
                Picker(T.typeTitle, selection: $kind) { Text(T.announcementBanner).tag("banner"); Text(T.announcementNotice).tag("notification") }
                if kind == "banner", session.server.has(.bannerColours) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(T.announcementColour)
                        Flow(spacing: 12) {
                            ForEach(Announcement.themes, id: \.self) { t in
                                Button { Haptics.tap(); theme = t } label: { Circle().fill(Announcement.ground(t)).frame(width: 32, height: 32).overlay { if t == theme { Image(icon: .check).font(.footnote.weight(.bold)).foregroundStyle(Announcement.ink(t)) } }.reach() }
                                    .buttonStyle(.plain).accessibilityLabel(t).accessibilityAddTraits(t == theme ? .isSelected : []).room(32, 32)
                            }
                        }
                    }
                }
            }
            Section {
                DatePicker(T.announcementFrom, selection: $from)
                DatePicker(T.announcementTo, selection: $to, in: from...)
                Switch(T.announcementCloses, nil, $closes)
                CodeField(T.announcementPath, "/hoshi/*", text: $path)
            } footer: { Text(T.announcementPathText) }
        }
    }

    private func save() async -> Bool {
        let fields: [String: JSON] = ["message": .string(text), "broadcast_type": .string(kind), "theme": .string(theme), "starts_at": .string(from.formatted(.iso8601)), "ends_at": .string(to.formatted(.iso8601)), "dismissable": .bool(closes), "target_path": .string(path)]
        guard await work.act(nil, { _ = try await session.gitlab.get(announcement.map { Calls.update(announcement: $0.id, fields) } ?? Calls.createAnnouncement(fields)) }) else { return false }
        session.changes += 1
        return true
    }
}

// MARK: applications

/// What signs people in with this GitLab. This app too: once it is registered here, a colleague needs a picture of a few
/// squares and no token.
struct ClientsScreen: View {
    private static let callback = "ponpoko://oauth"
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var pages = Pages<Client>()
    @State private var making = false
    @State private var showing: Client?
    @State private var removing: Client?
    @State private var busy = false

    var body: some View {
        let ours = pages.items.first { $0.callbackUrl.contains(Self.callback) }
        Grouped {
            Section {
                if let ours {
                    Button { showing = ours } label: { HStack { TileLabel(T.clientsInvite, .qr, .indigo); Image(icon: .chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }.contentShape(.rect) }.foregroundStyle(.primary)
                } else if pages.asked, pages.failure == nil, session.canWrite, !session.instance.isGitLabCom {
                    Button { busy = true; Task { await register(); busy = false } } label: { HStack { TileLabel(T.clientsRegister, .plus, .indigo); if busy { ProgressView() } }.contentShape(.rect) }.foregroundStyle(.primary).disabled(busy)
                }
            } footer: { Text(ours == nil ? T.clientsRegisterText : T.clientsInviteText) }
            Section {
                ForEach(pages.items) { c in
                    NamedRow(c.applicationName, URL(string: c.callbackUrl.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? "")?.host() ?? c.callbackUrl) { IconTile(.apps, .teal) } trail: { if c.confidential == true { Image(icon: .lock).foregroundStyle(.secondary).accessibilityLabel(T.clientConfidential) } }
                        .accessibilityElement(children: .combine)
                        .contextMenu {
                            Button { UIPasteboard.general.string = c.applicationId; Haptics.tap() } label: { Label(T.clientCopy, .copy) }
                            if session.canWrite { Button(role: .destructive) { removing = c } label: { Label(T.commonDelete, .trash) } }
                        }
                        .swipeActions { if session.canWrite { Button { removing = c } label: { Label(T.commonDelete, .trash) }.tint(Theme.bad) } }
                }
                ListEnd(pages, retry: load) { Text(T.clientsNone).foregroundStyle(.secondary) }
            }
        }
        .refreshable { await load() }
        .screen(T.adminApplications)
        .toolbar { if session.canWrite { ToolbarItem { Button { making = true } label: { Image(icon: .plus) }.accessibilityLabel(T.clientNew) } } }
        .sheet(isPresented: $making) { ClientEditor() }
        .sheet(item: $showing) { InviteSheet(client: $0) }
        .confirmationDialog(T.clientDeleteAsk(name: removing?.applicationName ?? ""), isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } }, titleVisibility: .visible, presenting: removing) { c in
            Button(T.commonDelete, role: .destructive) { Task { if await work.act(nil, { try await session.gitlab.run(Calls.delete(client: c.id)) }) { session.changes += 1 } } }
        } message: { _ in Text(T.clientDeleteText) }
        .task(id: session.changes) { await load() }
    }

    private func load() async { await pages.load(nil, session) { gitlab, _ in try await Slice(gitlab.all(Calls.clients)) } }
    private func register() async {
        var made: Client?
        guard await work.act(T.clientsRegistered, { made = try await session.gitlab.get(Calls.createClient(name: "Ponpoko", address: Self.callback, scopes: ["api"], confidential: false)) }) else { return }
        session.changes += 1
        showing = made
    }
}

/// The way in for a colleague: the camera reads it, and the app opens with the address and the application filled in.
private struct InviteSheet: View {
    @Environment(Session.self) private var session
    var client: Client
    private var link: URL {
        var parts = URLComponents()
        (parts.scheme, parts.host) = ("ponpoko", "add")
        parts.queryItems = [URLQueryItem(name: "url", value: session.instance.origin), URLQueryItem(name: "client", value: client.applicationId)]
        return parts.url ?? session.instance.url
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    if let code = Self.code(link.absoluteString) {
                        Image(decorative: code, scale: 1).interpolation(.none).resizable().scaledToFit().frame(maxWidth: 260).padding(16).background(.white, in: .rect(cornerRadius: 24, style: .continuous))
                            .accessibilityElement().accessibilityLabel(T.inviteCode)
                    }
                    VStack(spacing: 8) {
                        Text(session.instance.name).font(.title2.weight(.bold))
                        Text(T.inviteText).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    ShareLink(item: link) { Label(T.inviteShare, .share).frame(maxWidth: .infinity) }.mainButton()
                }
                .padding(24).page(480)
            }
            .background { Backdrop(.indigo) }
            .screen(T.clientsInvite)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
    }

    private static func code(_ text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        return filter.outputImage.flatMap { CIContext().createCGImage($0, from: $0.extent) }
    }
}

private struct ClientEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    private static let scopes = ["api", "read_api", "read_user", "read_repository", "write_repository", "openid", "profile", "email"]
    @State private var name = ""
    @State private var address = ""
    @State private var chosen: Set<String> = ["openid", "profile", "email"]
    @State private var confidential = true
    @State private var secret: Secret?

    var body: some View {
        EditSheet(T.clientNew, confirm: T.commonCreate, ready: !name.isEmpty && address.contains("://") && !chosen.isEmpty, secret: secret, save: save) {
            Section {
                TextField(T.commonName, text: $name)
                CodeField(T.clientCallback, "https://example.org/callback", text: $address, lines: 1...4)
            } footer: { Text(T.clientCallbackText) }
            Section { Switch(T.clientConfidential, T.clientConfidentialText, $confidential) }
            Part(T.tokenScopes) {
                ForEach(Self.scopes, id: \.self) { s in
                    let on = chosen.contains(s)
                    Button { Haptics.tap(); if on { chosen.remove(s) } else { chosen.insert(s) } } label: { HStack { Text(s).font(Mono.body); Spacer(); Tick(on) }.contentShape(.rect) }.foregroundStyle(.primary).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private func save() async -> Bool {
        var made: Client?
        guard await work.act(nil, { made = try await session.gitlab.get(Calls.createClient(name: name, address: address, scopes: Self.scopes.filter(chosen.contains), confidential: confidential)) }), let made else { return false }
        session.changes += 1
        guard let word = made.secret else { return true }
        secret = Secret(.init(T.clientId, made.applicationId), .init(T.clientSecret, word))
        return false
    }
}
