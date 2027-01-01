import Design
import GitLabAPI
import SwiftUI
import Texts

/// Which two versions of a project a list of changes stands between: pictures in it are fetched from both.
public struct Versions: Hashable, Sendable {
    var project: String
    var old: String
    var new: String
    public init?(_ project: ProjectID, old: String?, new: String?) {
        guard let old, let new else { return nil }
        (self.project, self.old, self.new) = (project.raw, old, new)
    }
}

extension EnvironmentValues { @Entry public var versions: Versions? }

/// A picture that was changed: both side by side, one under a curtain, or one through the other.
struct PictureChange: View {
    enum Way: Hashable { case beside, curtain, through }
    @Environment(Session.self) private var session
    var file: DiffFile
    var versions: Versions
    @State private var way = Way.beside
    @State private var old: Side?
    @State private var new: Side?
    @State private var at = 0.5

    struct Side { var image: UIImage; var film: Film?; var weight: Int? }

    static func shows(_ file: DiffFile) -> Bool { ["png", "jpg", "jpeg", "gif", "webp", "apng", "avif", "heic", "ico", "bmp", "svg"].contains(file.newPath.split(separator: ".").last?.lowercased() ?? "") }

    private var both: Bool { !file.newFile && !file.deletedFile }

    var body: some View {
        VStack(spacing: 12) {
            if both, old != nil, new != nil {
                Picker("", selection: $way) { Text(T.pictureBeside).tag(Way.beside); Text(T.pictureCurtain).tag(Way.curtain); Text(T.pictureThrough).tag(Way.through) }.pickerStyle(.segmented).labelsHidden()
            }
            switch way {
            case .curtain where old != nil && new != nil: Curtain(old: old!.image, new: new!.image, at: $at)
            case .through where old != nil && new != nil:
                layered { Image(uiImage: new!.image).resizable().scaledToFit().opacity(at) }
                Slider(value: $at, in: 0...1) { Text(T.pictureThrough) } minimumValueLabel: { Text(T.pictureBefore).font(.caption) } maximumValueLabel: { Text(T.pictureAfter).font(.caption) }.foregroundStyle(.secondary)
            default:
                HStack(alignment: .top, spacing: 12) {
                    if !file.newFile { one(old, T.pictureBefore, Theme.bad) }
                    if !file.deletedFile { one(new, T.pictureAfter, Theme.ok) }
                }
            }
        }
        .padding(14)
        .task(id: versions) {
            async let a = file.newFile ? nil : load(file.oldPath, versions.old)
            async let b = file.deletedFile ? nil : load(file.newPath, versions.new)
            (old, new) = await (a, b)
        }
    }

    private func layered(@ViewBuilder _ over: () -> some View) -> some View {
        Image(uiImage: old!.image).resizable().scaledToFit().frame(maxHeight: 440).background(Checks()).overlay { over() }.clipShape(.rect(cornerRadius: 8))
    }

    private func one(_ side: Side?, _ title: String, _ color: Color) -> some View {
        VStack(spacing: 7) {
            SwiftUI.Group {
                if let side {
                    Image(uiImage: side.image).resizable().scaledToFit().opacity(side.film == nil ? 1 : 0).overlay { if let film = side.film { FilmView(film: film, still: side.image, runs: Film.runsByItself) } }
                        .background(Checks()).frame(maxWidth: side.image.size.width * side.image.scale, maxHeight: 440)
                } else { Theme.surface2.frame(height: 130) }
            }
            .clipShape(.rect(cornerRadius: 8)).overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(color.opacity(0.7), lineWidth: 1.5) }
            VStack(spacing: 1) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(color.ink)
                if let side { Text(about(side)).font(.caption).monospacedDigit().foregroundStyle(.secondary).multilineTextAlignment(.center) }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func about(_ side: Side) -> String {
        let w = Int(side.image.size.width * side.image.scale), h = Int(side.image.size.height * side.image.scale)
        // a larger one was made smaller on its way here, and its true size isn't known
        return [max(w, h) < 2400 ? "\(w) × \(h)" : nil, side.weight.map { bytes($0) }].compactMap(\.self).joined(separator: "\n")
    }

    private func load(_ path: String, _ ref: String) async -> Side? {
        guard let url = Whereabouts(project: versions.project, ref: ref).picture("/" + path, on: session.instance) else { return nil }
        async let weight = session.gitlab.weight(url)
        guard let image = await Pictures.shared.picture(url, side: 800, asked: true, gitlab: session.gitlab) else { return nil }
        return Side(image: image, film: Pictures.shared.film(url), weight: await weight)
    }
}

/// The new picture over the old one, as far as the line that a finger moves.
private struct Curtain: View {
    var old: UIImage
    var new: UIImage
    @Binding var at: Double
    var body: some View {
        Image(uiImage: old).resizable().scaledToFit().frame(maxHeight: 440).background(Checks())
            .overlay {
                GeometryReader { g in
                    let x = g.size.width * at
                    Image(uiImage: new).resizable().scaledToFit().frame(width: g.size.width, height: g.size.height).background(Checks())
                        .mask(alignment: .trailing) { Rectangle().frame(width: max(0, g.size.width - x)) }
                    Rectangle().fill(.white).frame(width: 2).shadow(color: .black.opacity(0.4), radius: 2)
                        .overlay { Image(icon: .compare).font(.caption.weight(.bold)).foregroundStyle(.black).frame(width: 34, height: 34).background(.white, in: .circle).shadow(color: .black.opacity(0.3), radius: 3) }
                        .position(x: x, y: g.size.height / 2)
                    Color.clear.contentShape(.rect)
                        // across only: up and down still moves the page
                        .gesture(DragGesture(minimumDistance: 8).onChanged { v in if abs(v.translation.width) > abs(v.translation.height) || at != 0.5 { at = min(1, max(0, v.location.x / g.size.width)) } })
                }
            }
            .clipShape(.rect(cornerRadius: 8))
            .accessibilityElement().accessibilityLabel(T.pictureCurtain).accessibilityValue(at.formatted(.percent.precision(.fractionLength(0))))
            .accessibilityAdjustableAction { at = min(1, max(0, at + ($0 == .increment ? 0.1 : -0.1))) }
    }
}

/// What lies under a picture one can see through.
private struct Checks: View {
    var body: some View {
        Canvas { c, size in
            let side = 9.0
            for (i, x) in stride(from: 0, to: size.width, by: side).enumerated() { for (j, y) in stride(from: 0, to: size.height, by: side).enumerated() where (i + j) % 2 == 0 { c.fill(Path(CGRect(x: x, y: y, width: side, height: side)), with: .color(.gray.opacity(0.14))) } }
        }
    }
}
