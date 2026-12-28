import Foundation

/// A picture that belongs to an issue, as the last version of it is.
public struct Design: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var filename: String
    public var fullPath: String
    public var image: String
    /// A small copy; a design that has just come doesn't have it yet.
    public var small: String?
    public var notesCount: Int
    public var diffRefs: Refs
    public struct Refs: Codable, Sendable, Hashable { public var baseSha: String; public var headSha: String; public var startSha: String }
}

/// The designs of an issue, and what the person may do with them.
public struct DesignShelf: Codable, Sendable, Hashable {
    public var designs: [Design]
    public var mayAdd: Bool
    public var mayRemove: Bool
}

/// What people say about a place of a design.
public struct Remark: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var resolved: Bool
    public var words: [Word]
    /// From the left and from the top, as parts of the whole.
    public var spot: Spot? { words.first?.position.flatMap { p in p.x.flatMap { x in p.y.map { Spot(x: Double(x) / Double(max(p.width ?? 1, 1)), y: Double($0) / Double(max(p.height ?? 1, 1))) } } } }

    public struct Spot: Codable, Sendable, Hashable {
        public var x: Double, y: Double
        public init(x: Double, y: Double) { self.x = x; self.y = y }
    }
    public struct Word: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        public var body: String
        public var createdAt: Date
        public var author: Author?
        public var mine: Bool
        var position: Position?
        struct Position: Codable, Sendable, Hashable { var x: Int?; var y: Int?; var width: Int?; var height: Int? }
        public struct Author: Codable, Sendable, Hashable { public var name: String; public var username: String; public var avatarUrl: String? }
    }
}

public extension GitLab {
    /// Nothing for an instance that keeps no designs: they need LFS.
    @concurrent func designs(_ project: String, issue iid: Int) async throws -> DesignShelf? {
        struct May: Decodable, Sendable { var readDesign: Bool?; var createDesign: Bool?; var destroyDesign: Bool? }
        struct Shelf: Decodable, Sendable { var designs: Graph.Nodes<Design> }
        struct I: Decodable, Sendable { var userPermissions: May; var designCollection: Shelf? }
        struct P: Decodable, Sendable { var issue: I? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("""
            query Designs($path: ID!, $iid: String!) { project(fullPath: $path) { issue(iid: $iid) { userPermissions { readDesign createDesign destroyDesign } designCollection { designs(first: 100) { nodes {
              id filename fullPath image small: imageV432x230 notesCount diffRefs { baseSha headSha startSha } } } } } } }
            """, ["path": .string(project), "iid": .string(String(iid))], as: Answer.self)
        guard let issue = a.project?.issue, issue.userPermissions.readDesign == true, let shelf = issue.designCollection else { return nil }
        return DesignShelf(designs: shelf.designs.nodes, mayAdd: issue.userPermissions.createDesign == true, mayRemove: issue.userPermissions.destroyDesign == true)
    }

    @concurrent func remarks(on design: Design, project: String, issue iid: Int) async throws -> [Remark] {
        struct May: Decodable, Sendable { var adminNote: Bool }
        struct N: Decodable, Sendable { var id: String; var body: String; var system: Bool; var createdAt: Date; var author: Remark.Word.Author?; var position: Remark.Word.Position?; var userPermissions: May }
        struct T: Decodable, Sendable { var id: String; var resolved: Bool; var notes: Graph.Nodes<N> }
        struct D: Decodable, Sendable { var discussions: Graph.Nodes<T> }
        struct Shelf: Decodable, Sendable { var design: D? }
        struct I: Decodable, Sendable { var designCollection: Shelf? }
        struct P: Decodable, Sendable { var issue: I? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("""
            query Remarks($path: ID!, $iid: String!, $id: DesignManagementDesignID!) { project(fullPath: $path) { issue(iid: $iid) { designCollection { design(id: $id) { discussions(first: 100) { nodes { id resolved notes(first: 100) { nodes {
              id body system createdAt author { name username avatarUrl } position { x y width height } userPermissions { adminNote } } } } } } } } } }
            """, ["path": .string(project), "iid": .string(String(iid)), "id": .string(design.id)], as: Answer.self)
        return (a.project?.issue?.designCollection?.design?.discussions.nodes ?? []).compactMap { t in
            let words = t.notes.nodes.filter { !$0.system }.map { Remark.Word(id: $0.id, body: $0.body, createdAt: $0.createdAt, author: $0.author, mine: $0.userPermissions.adminNote, position: $0.position) }
            return words.isEmpty ? nil : Remark(id: t.id, resolved: t.resolved, words: words)
        }
    }

    /// `size` is the picture's own, in pixels: GitLab keeps places in it.
    @concurrent func remark(_ text: String, on design: Design, at spot: Remark.Spot, of size: CGSize) async throws {
        let refs = design.diffRefs, wide = max(1, Int(size.width)), high = max(1, Int(size.height))
        try await tell("AddRemark", "createImageDiffNote", "CreateImageDiffNoteInput", ["noteableId": .string(design.id), "body": .string(text), "position": .map([
            "baseSha": .string(refs.baseSha), "headSha": .string(refs.headSha), "startSha": .string(refs.startSha), "paths": .map(["newPath": .string(design.fullPath), "oldPath": .string(design.fullPath)]),
            "width": .int(wide), "height": .int(high), "x": .int(min(wide, max(0, Int(spot.x * Double(wide))))), "y": .int(min(high, max(0, Int(spot.y * Double(high)))))])])
    }
    @concurrent func answer(_ text: String, to remark: Remark, on design: Design) async throws {
        try await tell("AnswerRemark", "createNote", "CreateNoteInput", ["noteableId": .string(design.id), "discussionId": .string(remark.id), "body": .string(text)])
    }
    @concurrent func resolve(_ remark: Remark, _ yes: Bool) async throws { try await tell("ResolveRemark", "discussionToggleResolve", "DiscussionToggleResolveInput", ["id": .string(remark.id), "resolve": .bool(yes)]) }
    @concurrent func delete(_ word: Remark.Word) async throws { try await tell("DeleteRemark", "destroyNote", "DestroyNoteInput", ["id": .string(word.id)]) }
    @concurrent func delete(_ design: Design, project: String, issue iid: Int) async throws {
        try await tell("DeleteDesign", "designManagementDelete", "DesignManagementDeleteInput", ["projectPath": .string(project), "iid": .string(String(iid)), "filenames": .list([.string(design.filename)])])
    }

    /// A picture whose name is on the shelf already becomes a new version of it.
    @concurrent func add(design file: Data, name: String, type: String, project: String, issue iid: Int) async throws {
        struct Done: Decodable, Sendable { var errors: [String] }
        struct Answer: Decodable, Sendable { var done: Done? }
        let asked = JSON.map(["query": .string("mutation AddDesign($path: ID!, $iid: ID!, $files: [Upload!]!) { done: designManagementUpload(input: { projectPath: $path, iid: $iid, files: $files }) { errors } }"),
                              "variables": .map(["path": .string(project), "iid": .string(String(iid)), "files": .list([.null])])])
        let a: GraphAnswer<Answer> = try await form(["operations": String(decoding: JSONEncoder().encode(asked), as: UTF8.self), "map": #"{"0":["variables.files.0"]}"#], file: file, field: "0", name: name, type: type) {
            URLRequest(url: self.instance.url.appending(path: "api/graphql"))
        }
        if let first = a.errors?.first?.message ?? a.data?.done?.errors.first { throw Failure.invalid(message: first) }
    }
}
