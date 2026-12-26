import Foundation
import GitLabAPI
import Observation
import Rounds
import Signs
import Texts
import UIKit
import UniformTypeIdentifiers
import Vault

/// What was shared, and what becomes of it: a new issue, or a comment under something that is there.
@Observable
final class Draft {
    enum Kind: Hashable { case issue, comment }
    enum State: Equatable { case writing, sending(done: Int, of: Int), sent(String, URL?), failed(Failure) }

    struct File: Identifiable {
        let id = UUID()
        var name: String
        var type: String
        var data: Data
        var picture: UIImage?
    }

    /// Where a comment goes.
    struct Target: Hashable, Identifiable {
        var place: Place
        var title: String
        var reference: String
        var id: Place { place }
    }

    /// What was chosen last time is chosen again.
    private nonisolated struct Habit: Codable { var account: UUID; var project: String? }

    let outpost: Outpost?
    var account: Account? { didSet { if account?.id != oldValue?.id { project = nil; target = nil; remember() } } }
    var kind = Kind.issue
    var project: String?
    var target: Target?
    var title = ""
    var text = ""
    var asCode = false
    private(set) var files: [File] = []
    private(set) var loading = true
    private(set) var state = State.writing

    init() {
        outpost = Outpost()
        account = outpost?.account(nil)
        guard let outpost, let habit = shelf?.read(), let known = outpost.account(habit.account), known.id == habit.account else { return }
        account = known
        project = habit.project
    }

    private var shelf: Shelf<Habit>? { outpost.map { Shelf("share", in: $0.common.folder) } }
    private func remember() { if let account { try? shelf?.write(Habit(account: account.id, project: project)) } }

    var gitlab: GitLab? { account.flatMap { outpost?.gitlab($0) } }
    /// Only a text of several lines can be a log.
    var isLong: Bool { text.split(separator: "\n", omittingEmptySubsequences: false).count > 3 }
    var ready: Bool {
        guard !loading, account != nil, state != .sending(done: 0, of: 0) else { return false }
        switch kind {
        case .issue: return project != nil && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .comment: return target != nil && (!text.isEmpty || !files.isEmpty)
        }
    }
    func remove(_ file: File) { files.removeAll { $0.id == file.id } }

    // MARK: what came

    func load(_ items: [NSExtensionItem]) async {
        var links: [URL] = [], words: [String] = []
        var named: String?
        for item in items {
            named = named ?? item.attributedTitle?.string ?? item.attributedContentText?.string
            for one in item.attachments ?? [] {
                if one.hasItemConformingToTypeIdentifier(UTType.image.identifier) { if let f = await picture(one) { files.append(f) } } else if one.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) || (one.hasItemConformingToTypeIdentifier(UTType.data.identifier) && !one.hasItemConformingToTypeIdentifier(UTType.url.identifier) && !one.hasItemConformingToTypeIdentifier(UTType.plainText.identifier)) {
                    if let f = await file(one) { files.append(f) }
                } else if one.hasItemConformingToTypeIdentifier(UTType.url.identifier) { if let url = try? await one.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL { links.append(url) } } else if one.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    if let s = try? await one.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String { words.append(s) }
                }
            }
        }
        // some apps give a link as a text
        if links.isEmpty, words.count == 1, let url = URL(string: words[0].trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme?.hasPrefix("http") == true { links = [url]; words = [] }
        if let link = links.first, let (owner, there) = mine(link) {
            // a page of GitLab was shared: it is what is written about
            account = owner
            target = there
            kind = .comment
            links.removeFirst()
        }
        let first = named?.split(whereSeparator: \.isNewline).first.map(String.init) ?? words.first?.split(whereSeparator: \.isNewline).first.map(String.init)
        if kind == .issue, let first, !first.hasPrefix("http") { title = String(first.prefix(120)) }
        // one line has become the title already
        if words.count == 1, words[0].trimmingCharacters(in: .whitespacesAndNewlines) == title { words = [] }
        text = (links.map { l in named.map { "[\($0.replacing("]", with: "").replacing("[", with: ""))](\(l.absoluteString))" } ?? l.absoluteString } + words).joined(separator: "\n\n")
        asCode = text.split(separator: "\n", omittingEmptySubsequences: false).count > 7 && links.isEmpty
        loading = false
    }

    private func mine(_ url: URL) -> (Account, Target)? {
        for a in outpost?.book.accounts ?? [] {
            switch Place(url: url, on: a.instance) {
            case let .issue(p, n)?: return (a, Target(place: .issue(p, n), title: "", reference: "\(p.raw)#\(n)"))
            case let .mergeRequest(p, n)?, let .mergeRequestPart(p, n, _)?: return (a, Target(place: .mergeRequest(p, n), title: "", reference: "\(p.raw)!\(n)"))
            default: continue
            }
        }
        return nil
    }

    private func picture(_ item: NSItemProvider) async -> File? {
        guard let data = await item.data(.image) else { return nil }
        let name = (item.suggestedName ?? T.commonPicture) as NSString
        let type = item.registeredContentTypes.first { $0.conforms(to: .image) }
        if type == .gif || type == .svg { return File(name: Self.ended(name, type == .gif ? "gif" : "svg"), type: type == .gif ? "image/gif" : "image/svg+xml", data: data, picture: UIImage(data: data)) }
        let png = type == .png
        guard let small = Shrink.picture(data, png: png) else { return nil }
        return File(name: Self.ended(name, png ? "png" : "jpg"), type: png ? "image/png" : "image/jpeg", data: small, picture: Shrink.picture(small, side: 240).flatMap(UIImage.init))
    }

    private static func ended(_ name: NSString, _ ending: String) -> String { name.deletingPathExtension + "." + ending }

    private func file(_ item: NSItemProvider) async -> File? {
        guard let kind = item.registeredContentTypes.first(where: { $0.conforms(to: .data) && $0 != .fileURL }) ?? item.registeredContentTypes.first, let data = await item.data(kind) else { return nil }
        var name = item.suggestedName ?? "file"
        if (name as NSString).pathExtension.isEmpty, let ending = kind.preferredFilenameExtension { name += "." + ending }
        return File(name: name, type: kind.preferredMIMEType ?? "application/octet-stream", data: data)
    }

    // MARK: sending

    private func body(_ uploads: [Upload]) -> String {
        var parts: [String] = []
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !words.isEmpty {
            if asCode, isLong {
                // a fence longer than any inside it
                let fence = String(repeating: "`", count: max(3, (words.matches(of: /`+/).map { $0.output.count }.max() ?? 0) + 1)), code = "\(fence)\n\(words)\n\(fence)"
                parts.append(words.split(separator: "\n", omittingEmptySubsequences: false).count > 20 ? "<details><summary>\(words.split(separator: "\n").count) lines</summary>\n\n\(code)\n\n</details>" : code)
            } else { parts.append(words) }
        }
        parts += uploads.map(\.markdown)
        return parts.joined(separator: "\n\n")
    }

    func send() async {
        guard let account else { return }
        remember()
        if account.demo { state = .sent(T.shareDemo, nil); return }
        guard let gitlab else { state = .failed(.signedOut); return }
        state = .sending(done: 0, of: files.count)
        do {
            let home: ProjectID
            switch (kind, target?.place) {
            case (.issue, _): home = ProjectID(path: project ?? "")
            case let (.comment, .issue(p, _)?), let (.comment, .mergeRequest(p, _)?): home = p
            default: return
            }
            var uploads: [Upload] = []
            for file in files { uploads.append(try await gitlab.upload(file.data, name: file.name, type: file.type, to: home)); state = .sending(done: uploads.count, of: files.count) }
            let text = body(uploads)
            switch (kind, target?.place) {
            case (.issue, _):
                let issue = try await gitlab.get(Calls.createIssue(home, title: title.trimmingCharacters(in: .whitespacesAndNewlines), description: text, [:]))
                state = .sent(T.shareMade(reference: "#\(issue.iid)"), URL(string: issue.webUrl))
            case let (.comment, .issue(p, n)?):
                _ = try await gitlab.get(Calls.comment(.issue(p, n), text))
                state = .sent(T.shareCommented(reference: "#\(n)"), account.instance.page(p, "-/issues/\(n)"))
            case let (.comment, .mergeRequest(p, n)?):
                _ = try await gitlab.get(Calls.comment(.mergeRequest(p, n), text))
                state = .sent(T.shareCommented(reference: "!\(n)"), account.instance.page(p, "-/merge_requests/\(n)"))
            default: break
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            state = .failed(error as? Failure ?? .offline)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}

private extension NSItemProvider {
    func data(_ type: UTType) async -> Data? {
        await withCheckedContinuation { done in
            _ = loadDataRepresentation(for: type) { data, _ in done.resume(returning: data) }
        }
    }
}
