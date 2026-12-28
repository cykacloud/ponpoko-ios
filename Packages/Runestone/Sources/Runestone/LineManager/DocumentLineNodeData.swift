import CoreGraphics
import Foundation

final class DocumentLineNodeData {
    var delimiterLength = 0 {
        didSet {
            assert(delimiterLength >= 0 && delimiterLength <= 2)
        }
    }
    var totalLength = 0
    var length: Int {
        totalLength - delimiterLength
    }
    var lineHeight: CGFloat
    /// In how many folds the line is hidden. The height of a hidden line is zero.
    var foldCount = 0
    /// The height a hidden line has when it is shown.
    var heightWhenShown: CGFloat = 0
    var isHidden: Bool {
        foldCount > 0
    }
    var totalLineHeight: CGFloat = 0
    var nodeTotalByteCount = ByteCount(0)
    var startByte: ByteCount {
        node!.tree.startByte(of: node!)
    }
    var byteCount = ByteCount(0)
    var byteRange: ByteRange {
        ByteRange(location: startByte, length: byteCount - ByteCount(delimiterLength))
    }
    var totalByteRange: ByteRange {
        ByteRange(location: startByte, length: byteCount)
    }

    weak var node: DocumentLineNode?

    init(lineHeight: CGFloat) {
        self.lineHeight = lineHeight
    }
}

private extension DocumentLineTree {
    func startByte(of node: Node) -> ByteCount {
        offset(of: node, valueKeyPath: \.data.byteCount, totalValueKeyPath: \.data.nodeTotalByteCount, minimumValue: ByteCount(0))
    }
}

extension DocumentLineNodeData: CustomDebugStringConvertible {
    var debugDescription: String {
        "[DocumentLineNodeData length=\(length) delimiterLength=\(delimiterLength) totalLength=\(totalLength)]"
    }
}
