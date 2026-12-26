import CryptoKit
import Design
import Foundation
import GitLabAPI
import SwiftUI
import Texts

/// Pictures from the server and from Gravatar, kept in memory and in the caches folder.
public final class Pictures {
    public static let shared = Pictures()
    private let memory = NSCache<NSURL, UIImage>()
    private var asking: [URL: Task<UIImage?, Never>] = [:]
    private var missing: Set<URL> = []

    private init() { memory.countLimit = 400 }

    public func ready(_ url: URL) -> UIImage? { memory.object(forKey: url as NSURL) }

    /// `side` in points: a large picture is made small once, not on every frame.
    public func picture(_ url: URL, side: CGFloat, gitlab: GitLab) async -> UIImage? {
        if let ready = ready(url) { return ready }
        guard !missing.contains(url) else { return nil }
        if let task = asking[url] { return await task.value }
        let task = Task { await Self.load(url, side: side * 3, gitlab) }
        asking[url] = task
        let image = await task.value
        asking[url] = nil
        if let image { memory.setObject(image, forKey: url as NSURL) } else { missing.insert(url) }
        return image
    }

    private nonisolated static let folder = URL.cachesDirectory.appending(path: "Ponpoko/pictures")

    @concurrent private static func load(_ url: URL, side: CGFloat, _ gitlab: GitLab) async -> UIImage? {
        let name = SHA256.hash(data: Data("\(url.absoluteString) \(Int(side))".utf8)).map { String(format: "%02x", $0) }.joined()
        let file = folder.appending(path: name)
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) { return image.preparingForDisplay() ?? image }
        guard let data = try? await gitlab.bytes(url), let whole = UIImage(data: data) else { return nil }
        let k = side / max(whole.size.width * whole.scale, whole.size.height * whole.scale, 1)
        let image = k < 1 ? whole.preparingThumbnail(of: CGSize(width: whole.size.width * whole.scale * k, height: whole.size.height * whole.scale * k)) ?? whole : whole
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? image.pngData()?.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return image.preparingForDisplay() ?? image
    }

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
    private var letters: String {
        let words = name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        return words.prefix(square ? 1 : 2).compactMap(\.first).map { $0.uppercased() }.joined()
    }
    private static let colors: [UInt32] = [0x6D2FDB, 0xBE185D, 0xC2410C, 0x2F7A1F, 0x0B7285, 0x1D5FD1, 0x9A5B00, 0x4F46A5]
    // `hashValue` differs on every launch
    private var color: Color { Self.color(of: name) }
    /// The colour a name has here: its picture's ground, the glow of its page.
    public static func color(of name: String) -> Color { Color(hex: colors[name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFFFF } % colors.count]) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: square ? size * 0.27 : size / 2, style: .continuous)
        ZStack {
            if let image = image ?? url.flatMap(Pictures.shared.ready) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle().fill(color.gradient)
                Text(letters).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(.white)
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

/// A picture inside a text, as wide as the text at most; a tap opens it whole.
public struct RemotePicture: View {
    @Environment(Session.self) private var session
    var url: URL?
    var about: String
    @State private var image: UIImage?
    @State private var failed = false
    @State private var open = false

    public init(_ url: URL?, about: String) { self.url = url; self.about = about }

    public var body: some View {
        SwiftUI.Group {
            if let image {
                Button { open = true } label: {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: image.size.width, maxHeight: 420).clipShape(.rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(about.isEmpty ? T.commonPicture : about)
                .fullScreenCover(isPresented: $open) { Picture(image: image, about: about) }
            } else if failed {
                HStack(spacing: 6) { IconView(.photo, size: 16); Text(about.isEmpty ? T.commonPicture : about) }
                    .font(.footnote).foregroundStyle(Theme.text3).padding(10).background(Theme.surface2, in: .rect(cornerRadius: 10))
            } else {
                RoundedRectangle(cornerRadius: 10).fill(Theme.surface2).frame(height: 120)
            }
        }
        .task(id: url) {
            guard let url else { failed = true; return }
            image = await Pictures.shared.picture(url, side: 700, gitlab: session.gitlab)
            failed = image == nil
        }
    }
}

private struct Picture: View {
    @Environment(\.dismiss) private var dismiss
    var image: UIImage
    var about: String
    @State private var scale = 1.0
    @GestureState private var pinch = 1.0

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                ScrollView([.horizontal, .vertical]) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(width: g.size.width * scale * pinch)
                        .frame(minWidth: g.size.width, minHeight: g.size.height)
                }
                .defaultScrollAnchor(.center)
                .gesture(MagnifyGesture().updating($pinch) { v, s, _ in s = v.magnification }.onEnded { scale = min(6, max(1, scale * $0.magnification)) })
                .onTapGesture(count: 2) { withAnimation(.snappy) { scale = scale > 1 ? 1 : 2.5 } }
            }
            .background(Theme.bg)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { CloseButton() }
                ToolbarItem { ShareLink(item: Image(uiImage: image), preview: SharePreview(about.isEmpty ? T.commonPicture : about, image: Image(uiImage: image))) { Image(icon: .share) } }
            }
        }
    }
}
