import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A picture for others: a photo is HEIC, which browsers don't show, and knows where it was taken. What comes out is only
/// the picture, no larger than a screen needs.
public enum Shrink {
    public static func picture(_ data: Data, side: Int = 2560, png: Bool = false) -> Data? {
        let out = NSMutableData()
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary),
              let target = CGImageDestinationCreateWithData(out, (png ? UTType.png : .jpeg).identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(target) ? out as Data : nil
    }

    /// The middle of a photo as a square, for a face: under the 200 KB that GitLab takes.
    public static func square(_ data: Data, side: Int = 512) -> Data? {
        // the short side has to be long enough after the long one is cut off
        guard let whole = picture(data, side: side * 3), let source = CGImageSourceCreateWithData(whole as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let edge = min(image.width, image.height), end = min(side, edge)
        guard let middle = image.cropping(to: CGRect(x: (image.width - edge) / 2, y: (image.height - edge) / 2, width: edge, height: edge)),
              let canvas = CGContext(data: nil, width: end, height: end, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        canvas.interpolationQuality = .high
        canvas.setFillColor(CGColor(gray: 1, alpha: 1))
        canvas.fill(CGRect(x: 0, y: 0, width: end, height: end))
        canvas.draw(middle, in: CGRect(x: 0, y: 0, width: end, height: end))
        guard let small = canvas.makeImage() else { return nil }
        for quality in [0.85, 0.6, 0.35] {
            let out = NSMutableData()
            guard let target = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(target, small, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
            if CGImageDestinationFinalize(target), out.length < 200_000 { return out as Data }
        }
        return nil
    }
}
