import AVKit
import Design
import GitLabAPI
import Markup
import SwiftUI
import Texts

/// A film or a sound in a text. Nothing of it is fetched until it is started, and then the whole file: GitLab doesn't give
/// files out in parts, as a player would ask for them.
public struct Clip: View {
    @Environment(Session.self) private var session
    @Environment(\.proseWidth) private var room
    @Environment(\.colorScheme) private var scheme
    var picture: Prose.Picture
    var name: String
    var url: URL?
    /// What it shows before it is started.
    var cover: URL?
    @State private var player: AVPlayer?
    @State private var shape: CGSize?
    @State private var poster: UIImage?
    @State private var loading = false
    @State private var broken: URL?
    @State private var trouble: String?

    init(_ picture: Prose.Picture, name: String, place: Whereabouts, on instance: Instance) {
        self.picture = picture
        self.name = name.isEmpty ? picture.source.split(separator: "/").last.map(String.init) ?? "" : name
        url = place.picture(picture.source, on: instance)
        cover = picture.poster.flatMap { place.picture($0, on: instance) }
    }
    /// A file that is a film or a sound itself.
    public init(name: String, at url: URL, sound: Bool) { picture = Prose.Picture(name, medium: sound ? .audio : .video); self.name = name; self.url = url }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if picture.medium == .audio { Sound(name: name, player: player, loading: loading, start: start) } else { film }
            if let broken {
                HStack(spacing: 10) {
                    Text(T.proseClipBroken).font(.footnote).foregroundStyle(.secondary)
                    ShareLink(item: broken) { Text(T.proseClipShare).font(.footnote.weight(.medium)) }
                }
            }
            if let trouble { Text(trouble).font(.footnote).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: wide)
        .onDisappear { player?.pause() }
    }

    private var wide: CGFloat { switch picture.width { case let .points(w): min(w, room); case let .share(s): room * s; case nil: room } }

    private var film: some View {
        let size = shape ?? poster?.size ?? CGSize(width: 16, height: 9)
        return ZStack {
            if let player { Projector(player: player) } else {
                Rectangle().fill(Theme.surface2).overlay { if let poster { Image(uiImage: poster).resizable().scaledToFill() } }.clipped()
                Button(action: start) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle().fill(.black.opacity(0.5)).frame(width: 56, height: 56)
                            if loading { ProgressView().tint(.white) } else { Image(icon: .play).font(.title3).foregroundStyle(.white).offset(x: 2) }
                        }
                        if poster == nil { Text(name).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).padding(.horizontal, 16) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect)
                }
                .buttonStyle(.plain).disabled(loading).accessibilityLabel(T.proseVideo).accessibilityValue(name)
            }
        }
        .aspectRatio(size, contentMode: .fit)
        .frame(maxHeight: 560)
        .clipShape(.rect(cornerRadius: 12, style: .continuous))
        .task(id: cover) { if let cover { poster = await Pictures.shared.picture(cover, side: 700, dark: scheme == .dark, gitlab: session.gitlab) } }
    }

    private func start() {
        guard let url, !loading else { return }
        loading = true
        trouble = nil
        Task {
            defer { loading = false }
            do {
                let file = try await Self.fetch(url, name: picture.source, session.gitlab)
                let asset = AVURLAsset(url: file)
                guard try await asset.load(.isPlayable) else { broken = file; return }
                if let track = try? await asset.loadTracks(withMediaType: .video).first, let (size, turn) = try? await track.load(.naturalSize, .preferredTransform) {
                    let seen = CGRect(origin: .zero, size: size).applying(turn).size
                    if seen.width > 0, seen.height > 0 { shape = seen }
                }
                // it was started by a finger: the switch on the side of the phone is about other sounds
                try? AVAudioSession.sharedInstance().setCategory(.playback)
                let new = AVPlayer(url: file)
                player = new
                new.play()
            } catch is CancellationError {} catch let failure as Failure { trouble = failure.words } catch { trouble = Failure.offline.words }
        }
    }

    /// The file under a name with its own ending, from the phone when it was here before.
    private static func fetch(_ url: URL, name: String, _ gitlab: GitLab) async throws -> URL {
        let bare = name.prefix { $0 != "?" && $0 != "#" }, file = Pictures.clip(url, ending: bare.split(separator: ".").last.map { $0.lowercased() } ?? "mp4")
        if FileManager.default.fileExists(atPath: file.path) { return file }
        let came = try await gitlab.file(at: gitlab.instance.viaAPI(url) ?? url)
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: came, to: file)
        return file
    }
}

/// The system's player with everything it can: the whole screen, speed, another room.
private struct Projector: UIViewControllerRepresentable {
    var player: AVPlayer
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let c = AVPlayerViewController()
        c.player = player
        c.canStartPictureInPictureAutomaticallyFromInline = true
        c.view.backgroundColor = .clear
        return c
    }
    func updateUIViewController(_ c: AVPlayerViewController, context: Context) { if c.player !== player { c.player = player } }
}

/// A sound: a button, a line to move along, how much is left.
private struct Sound: View {
    var name: String
    var player: AVPlayer?
    var loading: Bool
    var start: () -> Void
    @State private var at = 0.0
    @State private var length = 0.0
    @State private var plays = false
    @State private var moves = false

    var body: some View {
        HStack(spacing: 12) {
            Button(action: press) {
                ZStack {
                    Circle().fill(Theme.accent.gradient).frame(width: 42, height: 42)
                    if loading { ProgressView().tint(.white) } else { Image(icon: plays ? .pause : .play).font(.subheadline.weight(.bold)).foregroundStyle(.white).contentTransition(.symbolEffect(.replace)) }
                }
                .contentShape(.circle)
            }
            .buttonStyle(Pressed()).disabled(loading).accessibilityLabel(plays ? T.commonPause : T.commonPlay).accessibilityValue(name)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.subheadline.weight(.medium)).lineLimit(1).truncationMode(.middle)
                if player != nil, length > 0 {
                    HStack(spacing: 10) {
                        Slider(value: $at, in: 0...length) { moves = $0; if !$0 { player?.seek(to: CMTime(seconds: at, preferredTimescale: 600)) } }.controlSize(.mini).tint(Theme.accent).accessibilityLabel(name)
                        Text(Duration.seconds(length - at).formatted(.time(pattern: .minuteSecond))).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    }
                } else { Text(T.proseAudio).font(.caption).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(Theme.surface2, in: .rect(cornerRadius: 16, style: .continuous))
        .task(id: player == nil) {
            guard let player else { return }
            plays = true
            while !Task.isCancelled {
                if let item = player.currentItem, item.duration.isNumeric { length = item.duration.seconds }
                if !moves { at = min(player.currentTime().seconds, length) }
                plays = player.timeControlStatus != .paused
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    private func press() {
        Haptics.tap()
        guard let player else { start(); return }
        if plays { player.pause() } else {
            if length > 0, at >= length - 0.3 { player.seek(to: .zero) }
            player.play()
        }
        plays.toggle()
    }
}
