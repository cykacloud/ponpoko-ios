import AuthenticationServices
import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault

/// The first screen: which GitLab, and how to get in.
public struct WelcomeScreen: View {
    @Environment(Workspace.self) private var work
    @State private var path: [Invitation]
    @State private var address = ""
    @State private var problem: String?
    @FocusState private var focused: Bool

    public init(_ invitation: Invitation? = nil) { _path = State(initialValue: invitation.map { [$0] } ?? []) }

    public var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 26) {
                    VStack(spacing: 14) {
                        Sign(size: 104).shadow(color: Color(hex: 0x7A3BE8).opacity(0.35), radius: 28, y: 12)
                        Text("Ponpoko").font(Onest.largeTitle.weight(.bold))
                        Text(T.welcomeTagline).font(Onest.body).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                    }
                    .padding(.top, 46)

                    Card {
                        NavigationLink(value: Invitation(instance: .gitlabCom)) {
                            HStack(spacing: 13) {
                                IconTile(.cloud, Color(hex: 0xC2410C), size: 38)
                                VStack(alignment: .leading, spacing: 2) { Text("gitlab.com").font(Onest.headline).foregroundStyle(Theme.text); Text(T.welcomeCloud).font(Onest.footnote).foregroundStyle(Theme.text2) }
                                Spacer()
                                IconView(.chevronRight, size: 18).foregroundStyle(Theme.text3)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        Theme.border.frame(height: 0.5)
                        HStack(spacing: 13) {
                            IconTile(.server2, Theme.fill, size: 38)
                            TextField(T.welcomeOwn, text: $address)
                                .font(Onest.body).keyboardType(.URL).textContentType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.go).focused($focused).onSubmit(go)
                                .frame(minHeight: 44)
                            if !address.isEmpty { Button(action: go) { IconView(.arrowRight, size: 19).foregroundStyle(.white).frame(width: 38, height: 38).background(Theme.fill, in: .circle) }.buttonStyle(.plain).accessibilityLabel(T.commonNext) }
                        }
                        if let problem { Text(problem).font(Onest.footnote).foregroundStyle(Theme.bad) }
                    }

                    Button { work.enterDemo() } label: { Label(T.welcomeDemo, .eye, size: 18) }.glassButton(.large)
                    Text(T.welcomePrivacy).font(Onest.footnote).foregroundStyle(Theme.text2).multilineTextAlignment(.center).padding(.horizontal, 20)
                }
                .padding(20)
                .page(520)
            }
            .background { Backdrop() }
            .navigationDestination(for: Invitation.self) { SignInScreen($0) }
        }
    }

    private func go() {
        focused = false
        do {
            path = [Invitation(instance: try Instance(typed: address).root)]
            problem = nil
        } catch {
            problem = switch error { case .empty: T.welcomeAddressEmpty; case .insecure: T.welcomeAddressInsecure; default: T.welcomeAddressWrong }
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
        ScrollView {
            VStack(spacing: 16) {
                if client != nil {
                    Card {
                        Text(T.signInBrowser).font(Onest.headline)
                        Text(T.signInBrowserText).font(Onest.subheadline).foregroundStyle(Theme.text2)
                        Button { Task { await oauth() } } label: { Label(T.signInContinue, .browser, size: 20).frame(maxWidth: .infinity) }.mainButton().disabled(busy)
                    }
                }
                Card {
                    Text(T.signInToken).font(Onest.headline)
                    Text(T.signInTokenText).font(Onest.subheadline).foregroundStyle(Theme.text2)
                    Toggle(isOn: $readOnly) {
                        VStack(alignment: .leading, spacing: 2) { Text(T.signInReadOnly).font(Onest.subheadline.weight(.medium)); Text(T.signInReadOnlyText).font(Onest.footnote).foregroundStyle(Theme.text2) }
                    }
                    .tint(Theme.accent)
                    Button { UIApplication.shared.open(instance.tokenPage(name: "Ponpoko", scopes: [readOnly ? "read_api" : "api"])) } label: { Label(T.signInCreate, .externalLink, size: 18).frame(maxWidth: .infinity) }.glassButton(.large)
                    HStack(spacing: 10) {
                        SecureField("glpat-…", text: $token).font(Mono.body).textInputAutocapitalization(.never).autocorrectionDisabled().focused($focused).submitLabel(.go).onSubmit { Task { await enter(token) } }
                        PasteButton(payloadType: String.self) { if let first = $0.first { Task { @MainActor in token = first.trimmingCharacters(in: .whitespacesAndNewlines) } } }.labelStyle(.iconOnly).buttonBorderShape(.capsule).tint(Theme.fill)
                    }
                    .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 50).background(Theme.text.opacity(0.06), in: .rect(cornerRadius: 16))
                    if let problem { Text(problem).font(Onest.footnote).foregroundStyle(Theme.bad) }
                    Button { Task { await enter(token) } } label: { if busy { ProgressView().frame(maxWidth: .infinity) } else { Text(T.signInEnter).frame(maxWidth: .infinity) } }
                        .mainButton().disabled(busy || token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if !instance.isGitLabCom {
                    Button(client == nil ? T.signInSetClient : T.signInChangeClient) { typedClient = client ?? ""; asksClient = true }.font(Onest.footnote.weight(.medium)).tint(Theme.accent).frame(minHeight: 38)
                }
            }
            .padding(20)
            .page(520)
        }
        .background { Backdrop() }
        .screen(instance.name)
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
