import Foundation

/// `/assign @sora`: a line of a comment that does something instead of saying it.
public struct QuickAction: Codable, Sendable, Hashable, Identifiable {
    /// What is written after the name: a person, labels, a milestone. The rest a person writes in their own words.
    public enum Value: Sendable, Hashable { case person, label, milestone, iteration, status }
    public var name: String
    public var aliases: [String]
    /// What goes after it, as the server writes it: `@user`, `<1w 3d 2h 14m>`.
    public var params: [String]
    /// In words of the server.
    public var about: String?
    public var warning: String?
    public var id: String { name }

    public init(_ name: String, _ params: String = "", aliases: [String] = [], about: String? = nil, warning: String? = nil) { self.name = name; self.aliases = aliases; self.params = params.isEmpty ? [] : [params]; self.about = about; self.warning = warning }
    enum CodingKeys: String, CodingKey { case name, aliases, params, about = "description", warning }

    public var takes: Value? {
        if name == "status" { return .status }
        let all = params.joined(separator: " ")
        return all.contains("@") ? .person : all.contains("~") ? .label : all.contains("%") ? .milestone : all.contains("*iteration") ? .iteration : nil
    }
    public var takesNothing: Bool { params.allSatisfy(\.isEmpty) }

    /// For a server that doesn't tell what it has: those every GitLab since 17.0 knows.
    public static func usual(_ subject: Calls.Subject) -> [QuickAction] {
        let all: [QuickAction] = [
            .init("assign", "@user"), .init("unassign", "@user"), .init("label", "~label", aliases: ["labels"]), .init("unlabel", "~label", aliases: ["remove_label"]), .init("relabel", "~label"), .init("milestone", "%milestone"), .init("remove_milestone"),
            .init("close"), .init("reopen"), .init("title", "<New title>"), .init("estimate", "<1w 3d 2h 14m>", aliases: ["estimate_time"]), .init("spend", "<1h 30m>", aliases: ["spent", "spend_time"]), .init("todo"), .init("done"),
            .init("subscribe"), .init("unsubscribe"), .init("react", ":emoji:", aliases: ["award"]), .init("lock"), .init("unlock"), .init("copy_metadata", "#issue | !merge_request"), .init("shrug"), .init("tableflip"),
        ]
        return switch subject {
        case .issue: all + [.init("due", "<in 2 days | this Friday | December 31st>"), .init("remove_due_date"), .init("confidential"), .init("relate", "#issue"), .init("duplicate", "#issue"), .init("move", "path/to/project"), .init("clone", "path/to/project"), .init("create_merge_request", "<branch name>")]
        case .mergeRequest: all + [.init("approve"), .init("unapprove"), .init("merge"), .init("draft"), .init("ready"), .init("rebase"), .init("request_review", "@user", aliases: ["assign_reviewer", "reviewer"]), .init("unassign_reviewer", "@user", aliases: ["remove_reviewer"]), .init("target_branch", "<Local branch name>")]
        case .epic: all.filter { !["milestone", "remove_milestone", "estimate", "spend", "copy_metadata"].contains($0.name) } + [.init("confidential")]
        }
    }
}

/// What became of a comment. One made of commands alone leaves nothing in the talk: the server only says what it did.
public enum Spoken<Thing: Decodable & Sendable>: Decodable, Sendable {
    case said(Thing)
    /// In words of the server, in the person's language there.
    case done(String)
    public var thing: Thing? { if case let .said(thing) = self { thing } else { nil } }
    public var words: String? { if case let .done(words) = self { words } else { nil } }

    private enum Keys: String, CodingKey { case id, commandsChanges, summary }
    public init(from decoder: any Decoder) throws {
        // a comment that has other words in it tells of its commands too, and is still a comment
        if let c = try? decoder.container(keyedBy: Keys.self), !c.contains(.id), c.contains(.commandsChanges) || c.contains(.summary) {
            self = .done(((try? c.decode([String].self, forKey: .summary)) ?? (try? c.decode(String.self, forKey: .summary)).map { [$0] } ?? []).joined(separator: " "))
        } else { self = try .said(Thing(from: decoder)) }
    }
}

public extension GitLab {
    /// What this person may do here right now, as the server tells it: one that is closed has `reopen` and no `close`.
    @concurrent func quickActions(_ subject: Calls.Subject, path: String) async -> [QuickAction] {
        struct Thing: Decodable, Sendable { var availableQuickActions: [QuickAction]? }
        struct S: Decodable, Sendable { var thing: Thing?; var things: Graph.Nodes<Thing>? }
        struct Answer: Decodable, Sendable { var place: S? }
        let words = "{ availableQuickActions { name aliases params description warning } }"
        let (iid, question) = switch subject {
        case let .issue(_, iid): (iid, "project(fullPath: $path) { thing: issue(iid: $iid) \(words) }")
        case let .mergeRequest(_, iid): (iid, "project(fullPath: $path) { thing: mergeRequest(iid: $iid) \(words) }")
        case let .epic(_, _, iid): (iid, "group(fullPath: $path) { things: workItems(iid: $iid) { nodes \(words) } }")
        }
        let a = try? await graphQL("query QuickActions($path: ID!, $iid: String!) { place: \(question) }", ["path": .string(path), "iid": .string(String(iid))], as: Answer.self)
        guard let found = a?.place?.thing?.availableQuickActions ?? a?.place?.things?.nodes.first?.availableQuickActions, !found.isEmpty else { return QuickAction.usual(subject) }
        return found
    }
}

/// What is being written in a text at the cursor, when it is something that can be finished for a person: a command,
/// somebody's name, a label.
public struct Unfinished: Sendable, Hashable {
    public enum Kind: Sendable, Hashable { case command, person, label, milestone, iteration, status }
    public var kind: Kind
    /// What there is of it, without its sign.
    public var word: String
    /// Where it stands in the text, the sign included, in UTF-16.
    public var range: NSRange
    /// The command it is said to, if any.
    public var command: String?

    /// `actions` tell what goes after a command. In code nothing is finished.
    public init?(in text: String, at cursor: Int, actions: [QuickAction]) {
        let whole = text as NSString
        guard cursor <= whole.length else { return nil }
        let line = whole.lineRange(for: .init(location: cursor, length: 0)), before = whole.substring(with: .init(location: line.location, length: cursor - line.location))
        // a fence that is open above makes all of this code
        guard whole.substring(to: line.location).split(separator: "\n").count(where: { $0.drop { $0 == " " }.hasPrefix("```") }) % 2 == 0, before.count(where: { $0 == "`" }) % 2 == 0 else { return nil }
        // the rest of a word right after the cursor means that it is being mended, not written
        if cursor < whole.length, let next = Unicode.Scalar(whole.character(at: cursor)), CharacterSet.alphanumerics.contains(next) { return nil }
        func made(_ kind: Kind, _ word: Substring, sign: Int, _ command: String? = nil) -> Unfinished {
            let length = (String(word) as NSString).length + sign
            return Unfinished(kind: kind, word: String(word), range: .init(location: cursor - length, length: length), command: command)
        }
        if let m = before.wholeMatch(of: /\/([a-z_]*)/) { self = made(.command, m.1, sign: 1); return }
        let command = before.prefixMatch(of: /\/([a-z_]+)\s/).map { String($0.1) }, action = command.flatMap { c in actions.first { $0.name == c || $0.aliases.contains(c) } }
        if action?.takes == .status, let command { self = made(.status, before.dropFirst(command.count + 2), sign: 0, command); return }
        // a sign begins something only at the beginning of a word: `a@b` is an address
        if let m = before.firstMatch(of: /(?:^|[\s(])([@~%])("[^"]*|[^\s"@~%,()]*)$/) {
            let quoted = m.2.hasPrefix("\"")
            // a per cent and a tilde are common in plain words: they need a letter after them, or a command before
            if m.1 != "@", m.2.isEmpty, action == nil { return nil }
            self = made(m.1 == "@" ? .person : m.1 == "~" ? .label : .milestone, quoted ? m.2.dropFirst() : m.2, sign: quoted ? 2 : 1, command)
            return
        }
        // right after a command its value is offered without a sign
        guard let action, let takes = action.takes, let command else { return nil }
        let rest = before.dropFirst(command.count + 2)
        if takes == .iteration { self = made(.iteration, rest, sign: 0, command); return }
        guard rest.isEmpty || rest.hasSuffix(" ") || rest.wholeMatch(of: /[\p{L}\d._-]+/) != nil else { return nil }
        let word = rest.split(separator: " ", omittingEmptySubsequences: false).last ?? ""
        self = made(takes == .person ? .person : takes == .label ? .label : .milestone, word, sign: 0, command)
    }

    private init(kind: Kind, word: String, range: NSRange, command: String?) { self.kind = kind; self.word = word; self.range = range; self.command = command }

    /// A name as it is written after its sign: one of several words goes into quotes.
    public static func quoted(_ sign: String, _ name: String) -> String { sign + (name.contains { $0.isWhitespace || $0 == "," } || name.allSatisfy(\.isNumber) ? "\"\(name)\"" : name) }
}
