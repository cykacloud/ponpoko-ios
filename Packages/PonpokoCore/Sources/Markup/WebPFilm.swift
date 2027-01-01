import CoreGraphics
import Foundation
import ImageIO

/// An animated WebP, drawn frame after frame. The system can do it too, but in iOS 26 it draws every frame from the very
/// first one: the hundredth of a recording takes a third of a second, and a film grows slower with every frame.
/// Here each is taken out of the file as a picture of its own and laid over what is already there, so all cost the same.
public final class WebPFilm {
    struct Frame { var x: Int, y: Int, width: Int, height: Int, seconds: Double, covers: Bool, clears: Bool, hasAlpha: Bool, parts: [Range<Int>] }

    private let data: Data
    let frames: [Frame]
    private let canvas: CGContext
    private let colours: Range<Int>?
    private var at = 0
    /// How many times it is to be shown; nil is without an end.
    public private(set) var turns: Int?

    /// Nil when this isn't an animated WebP, when it is broken, or when its canvas is larger than `limit` pixels.
    public init?(_ data: Data, limit: Int = 8_000_000) {
        let data = data.startIndex == 0 ? data : Data(data)
        guard data.count > 30, Self.name(data, 0) == "RIFF", Self.name(data, 8) == "WEBP" else { return nil }
        var size: (Int, Int)?, frames: [Frame] = [], colours: Range<Int>?, loops = 0
        for (name, body) in Self.chunks(data, 12..<data.count) {
            switch name {
            case "VP8X" where body.count >= 10: size = (Self.number(data, body.lowerBound + 4, 3) + 1, Self.number(data, body.lowerBound + 7, 3) + 1)
            case "ICCP": colours = body.lowerBound - 8..<body.upperBound
            case "ANIM" where body.count >= 6: loops = Self.number(data, body.lowerBound + 4, 2)
            case "ANMF" where body.count > 16:
                let b = body.lowerBound, how = Self.number(data, b + 15, 1), time = Self.number(data, b + 12, 3)
                var frame = Frame(x: Self.number(data, b, 3) * 2, y: Self.number(data, b + 3, 3) * 2, width: Self.number(data, b + 6, 3) + 1, height: Self.number(data, b + 9, 3) + 1,
                                  // as browsers have it: no time at all means a tenth of a second
                                  seconds: time > 10 ? Double(time) / 1000 : 0.1, covers: how & 2 != 0, clears: how & 1 != 0, hasAlpha: false, parts: [])
                for (part, inside) in Self.chunks(data, b + 16..<body.upperBound) where ["ALPH", "VP8 ", "VP8L"].contains(part) {
                    if part == "ALPH" { frame.hasAlpha = true }
                    frame.parts.append(inside.lowerBound - 8..<inside.upperBound)
                }
                if !frame.parts.isEmpty { frames.append(frame) }
            default: break
            }
        }
        guard let size, frames.count > 1, size.0 * size.1 <= limit, frames.allSatisfy({ $0.x + $0.width <= size.0 && $0.y + $0.height <= size.1 }),
              let canvas = CGContext(data: nil, width: size.0, height: size.1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        (self.data, self.frames, self.canvas, self.colours) = (data, frames, canvas, colours)
        turns = loops > 0 ? loops : nil
    }

    /// The next frame as it is to be seen, and for how long. Nil after the last turn, or when a frame can't be read.
    public func next() -> (image: CGImage, seconds: Double)? {
        if at == frames.count { at = 0; if let left = turns { turns = left - 1 } }
        if let turns, turns <= 0 { return nil }
        let whole = CGRect(x: 0, y: 0, width: canvas.width, height: canvas.height)
        if at == 0 { canvas.clear(whole) } else if frames[at - 1].clears { canvas.clear(place(frames[at - 1])) }
        let frame = frames[at]
        guard let picture = still(frame) else { return nil }
        canvas.setBlendMode(frame.covers ? .copy : .normal)
        canvas.draw(picture, in: place(frame))
        at += 1
        return canvas.makeImage().map { ($0, frame.seconds) }
    }

    /// From the top in the file, from the bottom on a canvas.
    private func place(_ f: Frame) -> CGRect { CGRect(x: f.x, y: canvas.height - f.y - f.height, width: f.width, height: f.height) }

    /// One frame as a WebP of its own, which is a picture like any other.
    private func still(_ f: Frame) -> CGImage? {
        var body = Data("WEBP".utf8)
        if f.hasAlpha || colours != nil {
            body.append(contentsOf: Array("VP8X".utf8) + Self.bytes(10, 4) + [(f.hasAlpha ? 0x10 : 0) | (colours != nil ? 0x20 : 0), 0, 0, 0] + Self.bytes(f.width - 1, 3) + Self.bytes(f.height - 1, 3))
            if let colours { add(colours, to: &body) }
        }
        for part in f.parts { add(part, to: &body) }
        let file = Data("RIFF".utf8) + Data(Self.bytes(body.count, 4)) + body
        guard let source = CGImageSourceCreateWithData(file as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
    private func add(_ part: Range<Int>, to body: inout Data) { body.append(data[part]); if part.count % 2 == 1 { body.append(0) } }

    // MARK: the file

    /// The parts of a RIFF file in this stretch of it: a name of four letters, a length, and that many bytes.
    private static func chunks(_ data: Data, _ range: Range<Int>) -> [(String, Range<Int>)] {
        var out: [(String, Range<Int>)] = [], at = range.lowerBound
        while at + 8 <= range.upperBound {
            let size = number(data, at + 4, 4), end = at + 8 + size
            guard end <= range.upperBound else { break }
            out.append((name(data, at), at + 8..<end))
            at = end + size % 2
        }
        return out
    }
    private static func name(_ data: Data, _ at: Int) -> String { String(decoding: data[at..<at + 4], as: UTF8.self) }
    private static func number(_ data: Data, _ at: Int, _ count: Int) -> Int { (0..<count).reduce(0) { $0 | Int(data[at + $1]) << (8 * $1) } }
    private static func bytes(_ n: Int, _ count: Int) -> [UInt8] { (0..<count).map { UInt8(truncatingIfNeeded: n >> (8 * $0)) } }
}
