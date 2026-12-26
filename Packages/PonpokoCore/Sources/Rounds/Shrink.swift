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
}
