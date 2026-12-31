import Design
import GitLabAPI
import Kit
import Signs
import SwiftUI
import Texts

/// Whose word a change needs by the project's CODEOWNERS, and because of which files.
struct OwnersPage: View {
    var review: Review

    var body: some View {
        Showing(review.owners, retry: review.loadOwners) { found in
            let rules = found ?? []
            Grouped {
                if rules.isEmpty { Section { Blank(.shieldLock, T.ownersNone) }.listRowBackground(Color.clear) }
                ForEach(rules.map(\.section).once, id: \.self) { name in
                    Part(name.isEmpty ? T.ownersSection : name) { ForEach(rules.filter { $0.section == name }) { RuleRow(rule: $0) } }
                }
                if !rules.isEmpty { Section {} footer: { Text(T.ownersAbout(branch: review.mr?.targetBranch ?? "")) } }
            }
            .refreshable { await review.load(); await review.loadOwners() }
        }
        .screen(T.ownersTitle)
        .task { if review.files.value == nil { await review.loadFiles() }; await review.loadOwners() }
    }
}

private struct RuleRow: View {
    var rule: CodeOwners.Rule
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(icon: rule.isDone ? .approved : .circleDashed).foregroundStyle(rule.isDone ? AnyShapeStyle(Theme.ok) : rule.optional ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Theme.warn))
                Text(rule.pattern).font(Mono.body).lineLimit(3)
                Spacer(minLength: 0)
                if rule.optional { Mark(T.ownersOptional, .circleDashed, .gray) } else if !rule.isDone || rule.approvals > 1 { Text(T.ownersNeed(all: String(rule.approvals), done: String(min(rule.given.count, rule.approvals)))).font(.subheadline).foregroundStyle(.secondary).monospacedDigit() }
            }
            .accessibilityElement(children: .combine).accessibilityValue(rule.isDone ? T.mrApproved : "")
            Flow(spacing: 8) { ForEach(rule.owners, id: \.self) { OwnerChip(owner: $0, given: rule.given) } }
        }
        .padding(.vertical, 2)
        DisclosureGroup(isExpanded: $open) {
            ForEach(rule.files, id: \.self) { Text($0).font(Mono.footnote).foregroundStyle(.secondary).lineLimit(3).truncationMode(.middle).textSelection(.enabled) }
        } label: { Text(T.ownersFiles(count: rule.files.count)).font(.subheadline) }
    }
}

/// A person, a group, a role or an address, as the file names it.
private struct OwnerChip: View {
    @Environment(Router.self) private var router
    var owner: String
    var given: [User]

    private var user: User? { given.first { "@" + $0.username.lowercased() == owner.lowercased() } }
    private var name: String { owner.hasPrefix("@@") ? T.ownersRole(name: String(owner.dropFirst(2))) : owner }

    var body: some View {
        let chip = HStack(spacing: 6) {
            if let user { Avatar(user, size: 20) }
            Text(name).font(.subheadline.weight(.medium)).lineLimit(1)
            if user != nil { Image(icon: .check).font(.caption.weight(.bold)).foregroundStyle(Theme.ok).accessibilityLabel(T.mrApproved) }
        }
        .padding(.horizontal, 10).frame(minHeight: 32).background(Color(uiColor: .tertiarySystemFill), in: .capsule).contentShape(.capsule)
        // an address leads nowhere, and a role is nobody in particular
        if owner.hasPrefix("@"), !owner.hasPrefix("@@") {
            Button { let path = String(owner.dropFirst()); router.open(path.contains("/") ? .group(path) : .owner(path)) } label: { chip }.buttonStyle(Pressed()).foregroundStyle(.primary)
        } else { chip }
    }
}
