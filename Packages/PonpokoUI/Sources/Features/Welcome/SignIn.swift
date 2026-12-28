import AuthenticationServices
import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault

/// The first screen, as the system's own apps greet: what it is for, then where to go.
public struct WelcomeScreen: View {
    @Environment(Workspace.self) private var work
    @Environment(\.dynamicTypeSize) private var type
    @State private var path: [Step]

    public init(_ invitation: Invitation? = nil) { _path = State(initialValue: invitation.map { [.enter($0)] } ?? []) }

    public var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 40) {
                    VStack(spacing: 16) {
                        Sign(size: 112).shadow(color: Color(hex: 0x7A3BE8).opacity(0.3), radius: 24, y: 12)
                        VStack(spacing: 4) {
                            Text("Ponpoko").font(.largeTitle.weight(.bold)).accessibilityAddTraits(.isHeader)
                            Text(T.welcomeTagline).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                    }
                    VStack(alignment: .leading, spacing: 24) {
                        point(.gitPullRequest, .indigo, T.welcomeReviews, T.welcomeReviewsText)
                        point(.rocket, .orange, T.welcomePipelines, T.welcomePipelinesText)
                        point(.code, .teal, T.welcomeCode, T.welcomeCodeText)
                    }
                    // large letters need the whole screen for themselves
                    if type.isAccessibilitySize { ways.padding(.horizontal, -32) }
                }
                .padding(.horizontal, 32).padding(.top, 48).padding(.bottom, 24)
                .page(480)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background { Sunset() }
            .safeAreaBar(edge: .bottom) { if !type.isAccessibilitySize { ways } }
            .steps($path)
        }
    }

    private var ways: some View {
        VStack(spacing: 12) {
            Button { path = [.enter(Invitation(instance: .gitlabCom))] } label: { Text(T.welcomeCloud).frame(maxWidth: .infinity) }.buttonStyle(.glassProminent).tint(Theme.accent)
            Button { path = [.address] } label: { Text(T.welcomeOwn).frame(maxWidth: .infinity) }.buttonStyle(.glass)
            Button(T.welcomeDemo) { work.enterDemo() }.buttonStyle(.plain).foregroundStyle(Theme.accent).font(.body).fontWeight(.regular).padding(.vertical, 4)
        }
        .controlSize(.large).fontWeight(.semibold)
        .padding(.horizontal, 32).padding(.bottom, 8)
        .frame(maxWidth: 480)
    }

    private func point(_ icon: Icon, _ color: Color, _ title: String, _ text: String) -> some View {
        HStack(spacing: 16) {
            if !type.isAccessibilitySize { Image(icon: icon).font(.system(size: 30, weight: .medium)).foregroundStyle(color.gradient).frame(width: 48).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 2) { Text(title).font(.headline); Text(text).font(.subheadline).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Another account next to the ones that are here: nobody has to be told again what the app is for.
public struct NewAccountScreen: View {
    @State private var path: [Step] = []
    public init() {}

    public var body: some View {
        NavigationStack(path: $path) {
            Grouped {
                Section {
                    NavigationLink(value: Step.enter(Invitation(instance: .gitlabCom))) { TileLabel("GitLab.com", .cloud, .orange) }
                    NavigationLink(value: Step.address) { TileLabel(T.welcomeOwn, .server, .indigo) }
                } footer: { Text(T.welcomePrivacy) }
            }
            .screen(T.settingsAdd)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .steps($path)
        }
    }
}

private enum Step: Hashable { case address, enter(Invitation) }

private extension View {
    func steps(_ path: Binding<[Step]>) -> some View {
        navigationDestination(for: Step.self) { step in
            switch step {
            case .address: AddressScreen { path.wrappedValue.append(.enter(Invitation(instance: $0))) }
            case let .enter(invitation): SignInScreen(invitation)
            }
        }
    }
}

/// The colours of the app's icon, slowly moving at the top of the first screen.
private struct Sunset: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Color(uiColor: .systemBackground).overlay(alignment: .top) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { time in
                let t = Float(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
                MeshGradient(width: 3, height: 3, points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.5 + 0.22 * sin(t * 0.35), 0.5 + 0.18 * cos(t * 0.28)], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ], colors: [Color(hex: 0xFFA25C), Color(hex: 0xFF7E7E), Color(hex: 0xB65CE8), Color(hex: 0xFFB87A), Color(hex: 0xE46BB0), Color(hex: 0x7A3BE8), Color(hex: 0xFFC99A), Color(hex: 0xC77BE0), Color(hex: 0x5B5BEB)])
            }
            .opacity(scheme == .dark ? 0.55 : 0.42)
            .mask { LinearGradient(colors: [.black, .black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom) }
            .frame(height: 460)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Where somebody's own GitLab lives.
private struct AddressScreen: View {
    var go: (Instance) -> Void
    @State private var address = ""
    @State private var problem: String?
    @FocusState private var focused: Bool

    var body: some View {
        Grouped {
            Section {
                TextField("gitlab.example.org", text: $address).keyboardType(.URL).textContentType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.continue).focused($focused).onSubmit(next)
            } header: { Text(T.welcomeAddress) } footer: { if let problem { Text(problem).foregroundStyle(Theme.bad.ink) } else { Text(T.welcomePrivacy) } }
        }
        .screen(T.welcomeOwn)
        .tells(problem)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T.commonNext, action: next).disabled(address.isEmpty) } }
        .onAppear { focused = true }
    }

    private func next() {
        do { let instance = try Instance(typed: address).root; problem = nil; go(instance) } catch {
            problem = switch error { case .empty: T.welcomeAddressEmpty; case .insecure: T.welcomeAddressInsecure; default: T.welcomeAddressWrong }
            Haptics.failed()
        }
    }
}

/// An instance to sign in to. A link `ponpoko://add?url=…&client=…` from its administrator fills it in.
public struct Invitation: Hashable, Sendable {
    public var instance: Instance
    public var client: String?
    public init(instance: Instance, client: String? = nil) { self.instance = instance; self.client = client }

    public init?(_ url: URL) {
        guard url.scheme == "ponpoko", url.host() == "add", let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let address = items.first(where: { $0.name == "url" })?.value, let instance = try? Instance(typed: address) else { return nil }
        self.init(instance: instance.root, client: items.first { $0.name == "client" }?.value)
    }
}

/// Which application signs people in on which server. The one for gitlab.com is ours; another server's is made by its
/// administrator, and its number is no secret.
enum Clients {
    static func client(for instance: Instance) -> String? {
        let own = UserDefaults.standard.string(forKey: "client " + instance.origin)
        if let own, !own.isEmpty { return own }
        guard instance.isGitLabCom, let ours = Bundle.main.object(forInfoDictionaryKey: "PonpokoClient") as? String, !ours.isEmpty else { return nil }
        return ours
    }
    static func set(_ client: String?, for instance: Instance) { UserDefaults.standard.set(client, forKey: "client " + instance.origin) }
    static let redirect = "ponpoko://oauth"
}

public struct SignInScreen: View {
    @Environment(\.webAuthenticationSession) private var browser
    @Environment(\.dismiss) private var dismiss
    @Environment(Workspace.self) private var work
    var instance: Instance
    @State private var client: String?
    @State private var token = ""
    @State private var readOnly = false
    @State private var busy = false
    @State private var problem: String?
    @State private var asksClient = false
    @State private var typedClient = ""
    @FocusState private var focused: Bool
    /// Called after the account is in: closes the sheet this stands in.
    var done: (() -> Void)?

    public init(_ invitation: Invitation, done: (() -> Void)? = nil) {
        instance = invitation.instance
        self.done = done
        if let client = invitation.client { Clients.set(client, for: invitation.instance) }
        _client = State(initialValue: Clients.client(for: invitation.instance))
    }

    public var body: some View {
        Grouped {
            Section {
                VStack(spacing: 8) {
                    Image(icon: instance.isGitLabCom ? .cloud : .server).font(.system(size: 44)).foregroundStyle(Theme.accent.gradient).accessibilityHidden(true)
                    Text(instance.name).font(.title2.weight(.bold)).lineLimit(2).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            if client != nil {
                Section {
                    Button { Task { await oauth() } } label: { SwiftUI.Group { if busy { ProgressView().tint(.white) } else { Text(T.signInBrowser) } }.frame(maxWidth: .infinity) }
                        .buttonStyle(.glassProminent).controlSize(.large).fontWeight(.semibold).tint(Theme.accent).disabled(busy)
                        .listRowInsets(.init()).listRowBackground(Color.clear)
                } footer: { Text(T.signInBrowserText).frame(maxWidth: .infinity).multilineTextAlignment(.center) }
            }
            Section {
                HStack {
                    SecureField("glpat-…", text: $token).font(Mono.body).textInputAutocapitalization(.never).autocorrectionDisabled().focused($focused).submitLabel(.go).onSubmit { Task { await enter(token) } }
                    if token.isEmpty {
                        PasteButton(payloadType: String.self) { if let first = $0.first { Task { @MainActor in token = first.trimmingCharacters(in: .whitespacesAndNewlines) } } }.labelStyle(.titleOnly).buttonBorderShape(.capsule).controlSize(.small).tint(Theme.accent)
                    }
                }
                if !token.isEmpty { Button { Task { await enter(token) } } label: { HStack { Text(T.signInEnter).fontWeight(.semibold); Spacer(); if busy { ProgressView() } } }.disabled(busy) }
            } header: { Text(T.signInToken) } footer: { if let problem { Text(problem).foregroundStyle(Theme.bad.ink) } }
            Section {
                Toggle(T.signInReadOnly, isOn: $readOnly)
                Button { UIApplication.shared.open(instance.tokenPage(name: "Ponpoko", scopes: [readOnly ? "read_api" : "api"])) } label: { HStack { Text(T.signInCreate); Spacer(); Image(icon: .externalLink).foregroundStyle(.secondary) } }
            } footer: { Text(readOnly ? T.signInReadOnlyText : T.signInTokenText) }
            if !instance.isGitLabCom {
                Section { Button(client == nil ? T.signInSetClient : T.signInChangeClient) { typedClient = client ?? ""; asksClient = true } }
            }
        }
        .page(named: instance.name)
        .tells(problem)
        .alert(T.signInSetClient, isPresented: $asksClient) {
            TextField(T.signInClientID, text: $typedClient)
            Button(T.commonSave) { client = typedClient.isEmpty ? nil : typedClient; Clients.set(client, for: instance) }
            Button(T.commonCancel, role: .cancel) {}
        } message: { Text(T.signInClientText(redirect: Clients.redirect)) }
    }

    private func enter(_ typed: String) async {
        let token = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        await enter { .token(token) }
    }

    private func oauth() async {
        guard let client else { return }
        let attempt = OAuth.Attempt(instance: instance, client: client, redirect: Clients.redirect, scopes: ["api"])
        await enter {
            let back = try await browser.authenticate(using: attempt.page, callback: .customScheme("ponpoko"), preferredBrowserSession: nil, additionalHeaderFields: [:])
            return .oauth(try await attempt.finish(back))
        }
    }

    private func enter(_ credential: () async throws -> Credential) async {
        focused = false
        busy = true
        problem = nil
        defer { busy = false }
        do {
            try await work.enter(instance, credential())
            Haptics.done()
            done?()
        } catch let e as ASWebAuthenticationSessionError where e.code == .canceledLogin {} catch is CancellationError {} catch let Keychain.Problem.refused(code) {
            problem = T.signInKeychain(code: String(code))
            Haptics.failed()
        } catch {
            problem = error as? Failure == .signedOut ? T.signInWrongToken : (error as? Failure)?.words ?? error.localizedDescription
            Haptics.failed()
        }
    }
}
