import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What the app may do on this GitLab, until when, and a longer life for the token without a visit to the site.
struct AccessScreen: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @State private var token = Loaded<TokenInfo>()
    @State private var day: String? = Day.text(Calendar.current.date(byAdding: .day, value: 90, to: .now) ?? .now)
    @State private var asks = false
    @State private var busy = false

    private var byBrowser: Bool { work.signsInByBrowser(session.account) }
    private var scopes: [String] { token.value?.scopes ?? session.server.scopes ?? (byBrowser ? ["api"] : []) }

    var body: some View {
        Grouped {
            Section {
                ValueRow(T.accessWay, byBrowser ? T.accessBrowser : token.value?.name ?? T.tokenWord)
                if let made = token.value?.createdAt { ValueRow(T.tokenMade, Ago.words(made)) }
                if let used = token.value?.lastUsedAt { ValueRow(T.accessUsed, Ago.words(used)) }
                if !byBrowser, let ends = token.value?.expiresAt ?? session.server.expires {
                    LabeledContent(T.tokenEnds) { Text(Day.words(ends)).foregroundStyle((Day.left(ends) ?? 99) < 14 ? Theme.warn : .secondary) }
                }
            } footer: { if byBrowser { Text(T.accessBrowserText) } }
            if !scopes.isEmpty {
                Part(T.tokenScopes, footer: session.server.canWrite ? nil : T.errorScopeText) {
                    ForEach(scopes, id: \.self) { scope in Label { Text(Scope.words(scope)) } icon: { Image(icon: .check).foregroundStyle(Theme.ok) } }
                }
            }
            if token.value != nil, !byBrowser, session.server.canWrite || scopes.contains("self_rotate") {
                Section {
                    DayRow(T.tokenNewEnd, .calendar, .pink, none: T.mrChoose, day: $day)
                    Button { asks = true } label: { HStack { Text(T.accessLonger); Spacer(); if busy { ProgressView() } } }.disabled(day == nil || busy)
                } footer: { Text(T.accessLongerText) }
                    .confirmationDialog(T.accessLongerAsk, isPresented: $asks, titleVisibility: .visible) { Button(T.accessLonger) { longer() } } message: { Text(T.accessLongerNote) }
            }
            if let failure = token.failure, !byBrowser { Section { Text(failure.words).foregroundStyle(.secondary) } }
        }
        .screen(T.settingsAccess)
        .navigationSubtitle(session.instance.name)
        .task(id: session.server.expires) { if !byBrowser { await token.load(nil, session) { try await $0.get(Calls.token) } } }
    }

    private func longer() {
        guard let day else { return }
        busy = true
        Task { await work.act(T.accessLongerDone(day: Day.words(day))) { try await work.lengthen(until: day) }; busy = false }
    }
}
