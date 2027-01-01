import Accessibility
import Design
import ImageIO
import Markup
import SwiftUI
import Texts
import UIKit
import UniformTypeIdentifiers

/// A picture that moves, as a file: GIF, APNG, WebP or AVIF. Its frames are never all in memory: one of an ordinary
/// recording takes three megabytes, and it has hundreds.
public nonisolated struct Film: Hashable, Sendable {
    public let file: URL
    /// Nil when nothing in it moves.
    init?(_ file: URL) {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary), CGImageSourceGetCount(source) > 1, Reel.about(source, 1) != nil else { return nil }
        self.file = file
    }

    /// From the bytes of a file that was opened.
    public static func of(_ data: Data) -> Film? {
        guard moves(data) else { return nil }
        let file = URL.temporaryDirectory.appending(path: "film-\(data.count)-\(data.hashValue)")
        guard (try? data.write(to: file, options: .completeFileProtectionUntilFirstUserAuthentication)) != nil else { return nil }
        return Film(file)
    }

    /// Whether these are the bytes of a picture that moves.
    static func moves(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary), CGImageSourceGetCount(source) > 1 else { return false }
        return Reel.about(source, 1) != nil
    }

    /// The system's own wish not to see things move by themselves.
    @MainActor public static var runsByItself: Bool { !UIAccessibility.isReduceMotionEnabled && AccessibilitySettings.animatedImagesEnabled }
}

extension Film {
    /// The same file under a name with the right ending, for whoever it is sent to.
    func named(_ name: String) -> URL? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil), let type = CGImageSourceGetType(source), let ending = UTType(type as String)?.preferredFilenameExtension else { return nil }
        let bare = name.replacing(/[\/:\n]/, with: " ").prefix(60), folder = URL.temporaryDirectory.appending(path: "film-" + file.lastPathComponent.prefix(12)), to = folder.appending(path: (bare.isEmpty ? "picture" : String(bare)) + "." + ending)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: to.path) { try? FileManager.default.copyItem(at: file, to: to) }
        return FileManager.default.fileExists(atPath: to.path) ? to : nil
    }
}

/// Reads a film frame after frame: a jump into the middle would draw everything before it. One reader at a time.
nonisolated final class Reel: @unchecked Sendable {
    private let source: CGImageSource
    private let count: Int
    private let side: Int
    /// The system grows slower with every frame of a WebP, so these are read by ourselves.
    private let webp: WebPFilm?
    /// How many times it is to be shown; nil is without an end.
    private var turns: Int?
    private var at = 0

    init?(_ film: Film, side: CGFloat) {
        guard let source = CGImageSourceCreateWithURL(film.file as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        self.source = source
        webp = (try? Data(contentsOf: film.file, options: .mappedIfSafe)).flatMap { WebPFilm($0) }
        count = CGImageSourceGetCount(source)
        self.side = Int(side)
        let about = CGImageSourceCopyProperties(source, nil) as? [CFString: Any] ?? [:]
        for kind in Self.kinds { if let own = about[kind] as? [String: Any], let n = own["LoopCount"] as? Int, n > 0 { turns = n } }
    }

    // what is in them goes by the same names
    private static var kinds: [CFString] { [kCGImagePropertyGIFDictionary, kCGImagePropertyPNGDictionary, kCGImagePropertyWebPDictionary, kCGImagePropertyHEICSDictionary, kCGImagePropertyAVISDictionary] }

    /// How long a frame stays. Nil for the pages of something that isn't a film: an icon of several sizes, a scan.
    static func about(_ source: CGImageSource, _ i: Int) -> Double? {
        guard let all = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any] else { return nil }
        for kind in kinds {
            guard let own = all[kind] as? [String: Any], let time = own["UnclampedDelayTime"] as? Double ?? own["DelayTime"] as? Double else { continue }
            // as browsers have it: no time at all means a tenth of a second
            return time > 0.011 ? time : 0.1
        }
        return nil
    }

    /// The next frame, ready to be shown, and its time. Nil after the last turn.
    @concurrent func next() async -> (image: CGImage, seconds: Double)? {
        if let webp { return webp.next() }
        if at == count { at = 0; if let left = turns { turns = left - 1 } }
        if let turns, turns <= 0 { return nil }
        defer { at += 1 }
        let how = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceShouldCache: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, at, how) else { return nil }
        return (image, Self.about(source, at) ?? 0.1)
    }
}

/// Shows a film inside the frame it is given. It stands still while nobody sees it.
struct FilmView: UIViewRepresentable {
    var film: Film
    var still: UIImage
    var runs: Bool

    func makeUIView(context: Context) -> Sheet { Sheet() }
    func updateUIView(_ sheet: Sheet, context: Context) { sheet.set(film, still, runs) }
    static func dismantleUIView(_ sheet: Sheet, coordinator: ()) { sheet.stop() }

    final class Sheet: UIView {
        private var film: Film?
        private var reel: Reel?
        private var runs = false
        private var work: Task<Void, Never>?

        func set(_ film: Film, _ still: UIImage, _ runs: Bool) {
            layer.contentsGravity = .resizeAspect
            if self.film != film { stop(); (self.film, reel) = (film, nil); layer.contents = still.cgImage }
            self.runs = runs
            turn()
        }
        override func didMoveToWindow() { super.didMoveToWindow(); turn() }

        private func turn() { if runs, window != nil { start() } else { stop() } }
        func stop() { work?.cancel(); work = nil }

        private var isSeen: Bool {
            guard let window, UIApplication.shared.applicationState == .active else { return false }
            return convert(bounds, to: window).intersects(window.bounds)
        }

        private func start() {
            guard work == nil, let film else { return }
            work = Task { [weak self] in
                let clock = ContinuousClock()
                var due = clock.now
                while !Task.isCancelled {
                    guard let self else { return }
                    guard isSeen else { try? await Task.sleep(for: .milliseconds(300)); due = clock.now; continue }
                    if reel == nil { reel = Reel(film, side: min(max(film.longest, 1), max(bounds.width, bounds.height, 100) * traitCollection.displayScale)) }
                    guard let reel, let frame = await reel.next() else {
                        // the last turn is over: the next start is from the beginning
                        self.reel = nil
                        return
                    }
                    try? await Task.sleep(until: due, clock: clock)
                    if Task.isCancelled { return }
                    layer.contents = frame.image
                    due = max(due, clock.now - .milliseconds(80)) + .seconds(frame.seconds)
                }
            }
        }
    }
}

private extension Film {
    /// Its longer side in pixels: a small one isn't blown up.
    var longest: CGFloat {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil), let all = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return 0 }
        return CGFloat(max(all[kCGImagePropertyPixelWidth] as? Int ?? 0, all[kCGImagePropertyPixelHeight] as? Int ?? 0))
    }
}

/// The button that starts and stops what moves.
public struct RunButton: View {
    @Binding var runs: Bool
    public init(runs: Binding<Bool>) { _runs = runs }
    public var body: some View {
        Button { Haptics.tap(); runs.toggle() } label: {
            Image(icon: runs ? .pause : .play).font(.system(size: 13, weight: .semibold)).contentTransition(.symbolEffect(.replace)).foregroundStyle(.white)
                .frame(width: 30, height: 30).background(.black.opacity(0.45), in: .circle).padding(7).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(runs ? T.commonPause : T.commonPlay)
    }
}
