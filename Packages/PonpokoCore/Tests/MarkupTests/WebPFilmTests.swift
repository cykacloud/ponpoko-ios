import CoreGraphics
import Foundation
import ImageIO
@testable import Markup
import Testing

struct WebPFilmTests {
    /// Five frames of 60 by 40: some see-through, some laid over and some put in place of what was there, two that are wiped after, shown twice.
    private let small = Data(base64Encoded: """
    UklGRpACAABXRUJQVlA4WAoAAAASAAAAOwAAJwAAQU5JTQYAAAAAAAAAAgBBTk1GpgAAAAAAAAAAADsAACcAAGQAAAJWUDggjgAAAJAGAJ0BKjwAKAA+tU6e
    SickoqGwHVgA4BaJZADF/FFNOr+Ag1py72qX0pTNaKmNWB/dS37XQYdLKSCTf+AA/o5ekrkTO//MXf8wxmlsJP8/Lj3sHanITZ/P3rqbE3NhDm9MZHTbAIsS
    /r44LCyinmC47JrT8jabnB0124aaMEgkDVTvGU0JynkyIDTBQABBTk1GbAAAAAIAAAIAABMAAA0AADIAAAFWUDhMVAAAAC8TQAMQLxDzH2QBpsl9Q0gjhoQK
    VMwVjNpIcrRaBJlHuvvnf2z+YHrVOggR/VfYtm2j7KTzDfNX3H7GkQeAHSIAZFLITBZykotAOdVW29Q/1N+kGEFOTUZsAAAACgAABQAAEwAADQAAKAAAAFZQ
    OExUAAAALxNAAxAvMIARZAGmyX1DSCOGhApUzBWM2khytFoEmUe6++d/bP5getU6CBH9V9i2baPspPMN81fcfsaRB4AdIgBkUshMFnKSi0A51Vbb1D/U36QY
    QU5NRloAAAAPAAAKAAATAAANAAAAAAADQUxQSAoAAAABB9DMiAhERP8DVlA4IDAAAADQAgCdASoUAA4ALplotFokKCgoCACYS0gABc0X2kQAAP73LjSqimeu
    1G6RkzePUABBTk1GbAAAABQAAA0AABMAAA0AAEYAAAJWUDhMVAAAAC8TQAMQLxAx/2QBpsl9Q0gjhoQKVMwVjNpIcrRaBJlHuvvnf2z+YHrVOggR/VfYtm2j
    7KTzDfNX3H7GkQeAHSIAZFLITBZykotAOdVW29Q/1N+kGA==
    """, options: .ignoreUnknownCharacters)!

    private func pixels(_ image: CGImage) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let canvas = CGContext(data: &out, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return out
    }

    @Test func drawsWhatTheSystemDraws() throws {
        let film = try #require(WebPFilm(small)), source = try #require(CGImageSourceCreateWithData(small as CFData, nil))
        #expect(film.frames.count == CGImageSourceGetCount(source))
        for i in film.frames.indices {
            let ours = pixels(try #require(film.next()).image), theirs = pixels(try #require(CGImageSourceCreateImageAtIndex(source, i, nil)))
            #expect(ours.count == theirs.count)
            let off = zip(ours, theirs).filter { abs(Int($0) - Int($1)) > 3 }.count
            #expect(off == 0, "frame \(i): \(off) of \(ours.count)")
        }
    }

    @Test func keepsTimeAndEnds() throws {
        let film = try #require(WebPFilm(small))
        var times: [Double] = []
        while let frame = film.next() { times.append(frame.seconds); if times.count > 20 { break } }
        #expect(times == [0.1, 0.05, 0.04, 0.1, 0.07] + [0.1, 0.05, 0.04, 0.1, 0.07])
    }

    @Test func brokenFilesAreRefused() {
        #expect(WebPFilm(Data()) == nil)
        #expect(WebPFilm(Data("RIFF....WEBPVP8X".utf8)) == nil)
        #expect(WebPFilm(small, limit: 100) == nil)
        // cut anywhere, and with any byte of its headers changed, it is read or refused and never falls
        for n in 0..<small.count { let film = WebPFilm(small.prefix(n)); for _ in 0..<5 where film?.next() == nil { break } }
        for n in 0..<min(300, small.count) { var bad = small; bad[n] = 0xFF; let film = WebPFilm(bad); for _ in 0..<5 where film?.next() == nil { break } }
    }
}
