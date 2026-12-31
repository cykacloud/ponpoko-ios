import Foundation

/// The file that says who answers for which part of a project. GitLab reads it for its paid plans; the app reads it by
/// itself, so everybody can see whose word is missing.
public struct CodeOwners: Sendable, Hashable {
    public struct Entry: Sendable, Hashable { var pattern: String; var owners: [String]; var excludes = false; var match: String }
    public struct Section: Sendable, Hashable {
        /// Empty for what stands before the first heading.
        public var name: String
        public var optional: Bool
        public var approvals: Int
        var defaults: [String]
        var entries: [Entry]
    }
    public var sections: [Section]

    /// The first of these that a project has is the one that counts.
    public static let files = ["CODEOWNERS", "docs/CODEOWNERS", ".gitlab/CODEOWNERS"]

    public init(_ text: String) {
        sections = [Section(name: "", optional: false, approvals: 1, defaults: [], entries: [])]
        var now = 0
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            if let m = line.wholeMatch(of: /(\^)?\[([^\]]+)\](?:\[(\d+)\])?(?:\s+(.*))?/) {
                let name = m.2.trimmingCharacters(in: .whitespaces), owners = Self.owners(String(m.4 ?? ""))
                // the same heading further down goes on with the one above
                if let i = sections.firstIndex(where: { !$0.name.isEmpty && $0.name.lowercased() == name.lowercased() }) { now = i; if !owners.isEmpty { sections[i].defaults = owners } } else {
                    sections.append(Section(name: name, optional: m.1 != nil, approvals: max(1, m.3.flatMap { Int($0) } ?? 1), defaults: owners, entries: []))
                    now = sections.count - 1
                }
                continue
            }
            // a name may have spaces in it, each behind a stroke
            guard let m = line.wholeMatch(of: /(!)?((?:\\.|[^\s\\])+)(?:\s+(.*))?/) else { continue }
            let pattern = String(m.2), owners = Self.owners(String(m.3 ?? ""))
            sections[now].entries.append(Entry(pattern: pattern, owners: owners.isEmpty ? sections[now].defaults : owners, excludes: m.1 != nil, match: Self.regex(pattern)))
        }
    }

    private static func owners(_ text: String) -> [String] {
        var out: [String] = []
        for word in text.split(whereSeparator: \.isWhitespace) {
            // what follows is a remark
            if word.hasPrefix("#") { break }
            if (word.hasPrefix("@") || word.contains("@")) && !out.contains(String(word)) { out.append(String(word)) }
        }
        return out
    }

    /// As GitLab reads a pattern: it stands anywhere unless it begins with a stroke, a folder means all that is in it, and one
    /// star doesn't go over a stroke.
    static func regex(_ pattern: String) -> String {
        var p = pattern.hasPrefix("\\#") ? String(pattern.dropFirst()) : pattern
        if p == "*" { p = "/**/*" }
        if !p.hasPrefix("/") { p = "/**/" + p }
        if p.hasSuffix("/") { p += "**/*" }
        var out = "", c = Array(p), i = 0
        while i < c.count {
            switch c[i] {
            case "*":
                var n = i
                while n < c.count, c[n] == "*" { n += 1 }
                // two of them and a stroke are any folders, or none
                if n - i >= 2, n < c.count, c[n] == "/", i == 0 || c[i - 1] == "/" { out += "(?:[^/]+/)*"; i = n + 1 } else { out += "[^/]*"; i = n }
            case "?": out += "[^/]"; i += 1
            case "[":
                guard let end = c[(i + 1)...].dropFirst().firstIndex(of: "]") else { out += "\\["; i += 1; continue }
                var set = String(c[(i + 1)..<end]), not = ""
                if set.hasPrefix("!") || set.hasPrefix("^") { set.removeFirst(); not = "^" }
                out += "[" + not + set.replacing("\\", with: "\\\\").replacing("[", with: "\\[") + "]"
                i = end + 1
            case "\\" where i + 1 < c.count: out += NSRegularExpression.escapedPattern(for: String(c[i + 1])); i += 2
            default: out += NSRegularExpression.escapedPattern(for: String(c[i])); i += 1
            }
        }
        c.removeAll()
        return "^" + out + "$"
    }

    /// One line of the file that has a say in a change, with the files it is about.
    public struct Rule: Sendable, Hashable, Codable, Identifiable {
        public var section: String
        public var pattern: String
        public var optional: Bool
        public var approvals: Int
        public var owners: [String]
        public var files: [String]
        /// Those of the owners who have said yes.
        public var given: [User] = []
        /// GitLab's own word on it, where its plan has one.
        public var settled: Bool?
        public var id: String { "\(section) \(pattern)" }
        public var isDone: Bool { settled ?? (given.count >= approvals) }
    }

    /// In each section the last line that fits a file is the one that counts, and a file that is left out there stays out.
    public func rules(for files: [String]) -> [Rule] {
        var out: [Rule] = []
        for s in sections {
            let made = s.entries.compactMap { e in (try? NSRegularExpression(pattern: e.match)).map { (e, $0) } }
            func fits(_ r: NSRegularExpression, _ path: String) -> Bool { r.firstMatch(in: path, range: NSRange(path.startIndex..., in: path)) != nil }
            var own: [String: Rule] = [:], order: [String] = []
            for file in files {
                let path = "/" + file
                if made.contains(where: { $0.0.excludes && fits($0.1, path) }) { continue }
                guard let e = made.last(where: { !$0.0.excludes && fits($0.1, path) })?.0, !e.owners.isEmpty else { continue }
                if own[e.pattern] == nil { order.append(e.pattern); own[e.pattern] = Rule(section: s.name, pattern: e.pattern, optional: s.optional, approvals: s.approvals, owners: e.owners, files: []) }
                own[e.pattern]!.files.append(file)
            }
            out += order.compactMap { own[$0] }
        }
        return out
    }
}

/// GitLab's own list of who has to approve. Only paid plans have it.
struct ApprovalState: Decodable, Sendable {
    struct Rule: Decodable, Sendable { var name: String?; var ruleType: String?; var section: String?; var approvalsRequired: Int?; var approved: Bool?; var approvedBy: [User]? }
    var rules: [Rule]?
}

public extension GitLab {
    /// Who answers for what a merge request changes; nil when the project has no such file.
    @concurrent func owners(_ project: String, _ mr: MergeRequest, files: [String], approved: [User]) async throws -> [CodeOwners.Rule]? {
        struct Answer: Decodable, Sendable { var project: P?; struct P: Decodable, Sendable { var repository: R? }; struct R: Decodable, Sendable { var blobs: B? }; struct B: Decodable, Sendable { var nodes: [One?]? }; struct One: Decodable, Sendable { var path: String; var rawBlob: String? } }
        let found = try await graphQL("query Owners($path: ID!, $ref: String!, $files: [String!]!) { project(fullPath: $path) { repository { blobs(ref: $ref, paths: $files) { nodes { path rawBlob } } } } }",
                                      ["path": .string(project), "ref": .string(mr.targetBranch), "files": .list(CodeOwners.files.map(JSON.string))], as: Answer.self).project?.repository?.blobs?.nodes?.compactMap(\.self) ?? []
        guard let text = CodeOwners.files.lazy.compactMap({ name in found.first { $0.path == name }?.rawBlob }).first else { return nil }
        var rules = CodeOwners(text).rules(for: files)
        guard !rules.isEmpty else { return [] }
        let state = try? await get(Endpoint<ApprovalState>(.get, ["projects", project, "merge_requests", String(mr.iid), "approval_state"]))
        // who is in a group is asked only for groups, and only when somebody has said yes at all
        var members: [String: Set<Int>] = [:]
        if !approved.isEmpty {
            let names = Set(approved.map { $0.username.lowercased() })
            for owner in Set(rules.flatMap(\.owners)) where owner.hasPrefix("@") && !owner.hasPrefix("@@") && !names.contains(owner.dropFirst().lowercased()) {
                if let all = try? await all(Endpoint<[User]>(.get, ["groups", String(owner.dropFirst()), "members", "all"])) { members[owner] = Set(all.map(\.id)) }
            }
        }
        for i in rules.indices {
            let r = rules[i]
            rules[i].given = approved.filter { u in r.owners.contains { $0.dropFirst().lowercased() == u.username.lowercased() || members[$0]?.contains(u.id) == true } }
            if let own = state?.rules?.first(where: { $0.ruleType == "code_owner" && $0.name == r.pattern && ($0.section ?? "codeowners").lowercased() == (r.section.isEmpty ? "codeowners" : r.section.lowercased()) }) {
                rules[i].settled = own.approved
                rules[i].given = own.approvedBy ?? rules[i].given
                if let n = own.approvalsRequired { rules[i].optional = n == 0 && own.approved != false; rules[i].approvals = max(n, 1) }
            }
        }
        return rules
    }
}
