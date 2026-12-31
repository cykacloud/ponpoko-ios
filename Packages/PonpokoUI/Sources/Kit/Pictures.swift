import CryptoKit
import Design
import Foundation
import GitLabAPI
import SwiftUI
import Texts
import Vault

/// Pictures from the server and from Gravatar, kept in memory and in the caches folder.
public final class Pictures {
    public static let shared = Pictures()
    private let memory = NSCache<NSString, UIImage>()
    private var asking: [String: Task<UIImage?, Never>] = [:]
    private var missing: [String: Date] = [:]

    private init() { memory.countLimit = 400 }

    /// What the person allows.
    var when = Preferences.Pictures.always { didSet { if when != oldValue { missing = [:] } } }
    public var isOff: Bool { when == .never || when == .wifi && Reach.shared.dear }

    // a drawn picture may have its own look on a dark screen
    private func key(_ url: URL, _ dark: Bool) -> String { url.absoluteString + (dark ? " dark" : "") }

    public func ready(_ url: URL, dark: Bool = false) -> UIImage? { memory.object(forKey: key(url, dark) as NSString) }

    /// `side` in points: a large picture is made small once, not on every frame.
    /// `asked`: the person wants this one, whatever the settings say.
    public func picture(_ url: URL, side: CGFloat, dark: Bool = false, asked: Bool = false, gitlab: GitLab) async -> UIImage? {
        let key = key(url, dark), net = asked || !isOff
        if let ready = memory.object(forKey: key as NSString) { return ready }
        // what didn't come may come later: the connection was lost, or the server was busy
        if !asked, let at = missing[key], at.timeIntervalSinceNow > -60 { return nil }
        if let task = asking[key] { return await task.value }
        let task = Task { await Self.load(url, side: side * 3, dark: dark, net: net, gitlab) }
        asking[key] = task
        let image = await task.value
        asking[key] = nil
        if let image { memory.setObject(image, forKey: key as NSString) } else if net { missing[key] = .now }
        return image
    }

    private nonisolated static let folder = URL.cachesDirectory.appending(path: "Ponpoko/pictures")

    @concurrent private static func load(_ url: URL, side: CGFloat, dark: Bool, net: Bool, _ gitlab: GitLab) async -> UIImage? {
        let name = SHA256.hash(data: Data("\(url.absoluteString) \(Int(side))".utf8)).map { String(format: "%02x", $0) }.joined()
        let file = folder.appending(path: name), drawn = folder.appending(path: name + (dark ? "-dark" : "-light"))
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) { return image.preparingForDisplay() ?? image }
        if let data = try? Data(contentsOf: drawn), let image = UIImage(data: data, scale: Drawing.scale) { return image.preparingForDisplay() ?? image }
        guard net else { return nil }
        var data: Data?
        // the site itself answers with a sign-in page, or with nothing
        if let api = gitlab.instance.viaAPI(url) { data = try? await gitlab.bytes(api) }
        if data == nil { data = try? await gitlab.bytes(url) }
        guard let data else { return nil }
        if Drawing.isDrawing(data) {
            guard let image = await Drawing.shared.picture(data, dark: dark) else { return nil }
            keep(image, drawn)
            return image
        }
        guard let whole = UIImage(data: data) else { return nil }
        let k = side / max(whole.size.width * whole.scale, whole.size.height * whole.scale, 1)
        let image = k < 1 ? whole.preparingThumbnail(of: CGSize(width: whole.size.width * whole.scale * k, height: whole.size.height * whole.scale * k)) ?? whole : whole
        keep(image, file)
        return image.preparingForDisplay() ?? image
    }

    private nonisolated static func keep(_ image: UIImage, _ file: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? image.pngData()?.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Nothing of an account that has left stays: neither on the disk nor here.
    func empty() { memory.removeAllObjects(); missing = [:]; Self.forget() }
    public nonisolated static func forget() { try? FileManager.default.removeItem(at: folder) }
}

/// A person's, a project's or a group's picture; without one, its first letters on a colour of its own.
public struct Avatar: View {
    @Environment(Session.self) private var session: Session?
    var name: String
    var address: String?
    var square: Bool
    @ScaledMetric private var size: CGFloat
    @State private var image: UIImage?

    public init(_ name: String, _ address: String?, size: CGFloat = 32, square: Bool = false) {
        self.name = name
        self.address = address
        self.square = square
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }
    public init(_ user: User?, size: CGFloat = 32) { self.init(user?.name ?? "?", user?.avatarUrl, size: size) }

    private var url: URL? { session?.instance.resolve(address) }
    /// The colour a name has here: its picture's ground, the glow of its page.
    public static func color(of name: String) -> Color { Initials.color(of: name) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: square ? size * 0.27 : size / 2, style: .continuous)
        ZStack {
            if let image = image ?? url.flatMap({ Pictures.shared.ready($0) }) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                // over it and not beside it: the line under a row starts at the row's first text, and that is its name
                Rectangle().fill(Initials.color(of: name).gradient)
                    .overlay { Text(Initials.of(name, one: square)).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(.white) }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Theme.text.opacity(0.08), lineWidth: 0.5) }
        .accessibilityHidden(true)
        .task(id: url) {
            guard let url, let session else { return }
            image = await Pictures.shared.picture(url, side: 64, gitlab: session.gitlab)
        }
    }
}

/// Several people, one over another.
public struct Faces: View {
    var users: [User]
    var size: CGFloat
    public init(_ users: [User], size: CGFloat = 22) { self.users = users; self.size = size }
    public var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(users.prefix(3)) { Avatar($0, size: size).overlay { Circle().strokeBorder(Theme.surface, lineWidth: 1.5) } }
            if users.count > 3 { Text("+\(users.count - 3)").font(.caption2.weight(.semibold)).foregroundStyle(Theme.text2).padding(.leading, size * 0.42) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(users.map(\.name).joined(separator: ", "))
    }
}

/// One picture over the whole screen.
struct WholePicture: View {
    @Environment(\.dismiss) private var dismiss
    var image: UIImage
    var about: String

    var body: some View {
        NavigationStack {
            ZoomView(image)
                .background(Theme.bg)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { CloseButton() }
                    ToolbarItem { ShareLink(item: Image(uiImage: image), preview: SharePreview(about.isEmpty ? T.commonPicture : about, image: Image(uiImage: image))) { Image(icon: .share) } }
                }
        }
    }
}

/// A picture under two fingers. What lies on it grows with its place, not in itself.
public struct ZoomView<Over: View>: View {
    var image: UIImage
    /// Seen from edge to edge both ways, and not only across.
    var whole: Bool
    /// Where on the picture a finger has come down, as parts of its sides. Nil: a tap means nothing.
    var touched: ((CGPoint) -> Void)?
    var over: (CGSize) -> Over
    @State private var scale = 1.0
    @GestureState private var pinch = 1.0

    public init(_ image: UIImage, whole: Bool = false, touched: ((CGPoint) -> Void)? = nil, @ViewBuilder over: @escaping (CGSize) -> Over = { _ in EmptyView() }) { self.image = image; self.whole = whole; self.touched = touched; self.over = over }

    public var body: some View {
        GeometryReader { g in
            let own = image.size, across = g.size.width / max(own.width, 1)
            let k = (whole ? min(across, g.size.height / max(own.height, 1)) : across) * scale * pinch
            let size = CGSize(width: own.width * k, height: own.height * k)
            ScrollView([.horizontal, .vertical]) {
                Image(uiImage: image).resizable().frame(width: size.width, height: size.height)
                    .contentShape(.rect)
                    .onTapGesture(count: 2) { withAnimation(.snappy) { scale = scale > 1 ? 1 : 2.5 } }
                    .gesture(SpatialTapGesture().onEnded { touched?(CGPoint(x: $0.location.x / size.width, y: $0.location.y / size.height)) }, isEnabled: touched != nil)
                    .overlay(alignment: .topLeading) { over(size) }
                    .frame(minWidth: g.size.width, minHeight: g.size.height)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.center)
            .gesture(MagnifyGesture().updating($pinch) { v, s, _ in s = v.magnification }.onEnded { scale = min(6, max(1, scale * $0.magnification)) })
        }
    }
}
