import UIKit

final class LineMovementController {
    var lineManager: LineManager
    var stringView: StringView
    let lineControllerStorage: LineControllerStorage
    private let foldService: FoldService

    init(lineManager: LineManager, stringView: StringView, lineControllerStorage: LineControllerStorage, foldService: FoldService) {
        self.lineManager = lineManager
        self.stringView = stringView
        self.lineControllerStorage = lineControllerStorage
        self.foldService = foldService
    }

    func location(from location: Int, in direction: UITextLayoutDirection, offset: Int) -> Int? {
        let newLocation: Int?
        switch direction {
        case .left:
            newLocation = visibleLocation(for: locationForMoving(fromLocation: location, by: offset * -1), isMovingForward: false)
        case .right:
            newLocation = visibleLocation(for: locationForMoving(fromLocation: location, by: offset), isMovingForward: true)
        case .up:
            newLocation = locationForMoving(lineOffset: offset * -1, fromLineContainingCharacterAt: location)
        case .down:
            newLocation = locationForMoving(lineOffset: offset, fromLineContainingCharacterAt: location)
        @unknown default:
            newLocation = nil
        }
        if let newLocation = newLocation, newLocation >= 0 && newLocation <= stringView.string.length {
            return newLocation
        } else {
            return nil
        }
    }
}

private extension LineMovementController {
    /// Steps over the lines that are folded.
    private func visibleLocation(for location: Int, isMovingForward: Bool) -> Int {
        guard !foldService.isEmpty, let line = lineManager.line(containingCharacterAt: location), line.data.isHidden else {
            return location
        }
        if isMovingForward, let nextLine = foldService.visibleLine(after: line) {
            return nextLine.location
        } else {
            let previousLine = foldService.visibleLine(atOrBefore: line)
            return previousLine.location + previousLine.data.length
        }
    }

    private func locationForMoving(fromLocation location: Int, by offset: Int) -> Int {
        let naiveNewLocation = location + offset
        guard naiveNewLocation >= 0 && naiveNewLocation <= stringView.string.length else {
            return location
        }
        guard naiveNewLocation > 0 && naiveNewLocation < stringView.string.length else {
            return naiveNewLocation
        }
        let range = stringView.string.customRangeOfComposedCharacterSequence(at: naiveNewLocation)
        guard naiveNewLocation > range.location && naiveNewLocation < range.location + range.length else {
            return naiveNewLocation
        }
        if offset < 0 {
            return location - range.length
        } else {
            return location + range.length
        }
    }

    private func locationForMoving(lineOffset: Int, fromLineContainingCharacterAt location: Int) -> Int {
        guard let line = lineManager.line(containingCharacterAt: location) else {
            return location
        }
        guard let lineController = lineControllerStorage[line.id] else {
            return location
        }
        let lineLocalLocation = max(min(location - line.location, line.data.totalLength), 0)
        guard let lineFragmentNode = lineController.lineFragmentNode(containingCharacterAt: lineLocalLocation) else {
            return location
        }
        let lineFragmentLocalLocation = lineLocalLocation - lineFragmentNode.location
        return locationForMoving(lineOffset: lineOffset, fromLocation: lineFragmentLocalLocation, inLineFragmentAt: lineFragmentNode.index, of: line)
    }

    private func locationForMoving(lineOffset: Int,
                                   fromLocation location: Int,
                                   inLineFragmentAt lineFragmentIndex: Int,
                                   of line: DocumentLineNode) -> Int {
        if lineOffset < 0 {
            return locationForMovingUpwards(lineOffset: abs(lineOffset), fromLocation: location, inLineFragmentAt: lineFragmentIndex, of: line)
        } else if lineOffset > 0 {
            return locationForMovingDownwards(lineOffset: lineOffset, fromLocation: location, inLineFragmentAt: lineFragmentIndex, of: line)
        } else {
            // lineOffset is 0 so we shouldn't change the line
            let lineController = lineControllerStorage.getOrCreateLineController(for: line)
            let destinationLineFragmentNode = lineController.lineFragmentNode(atIndex: lineFragmentIndex)
            let lineLocation = line.location
            let preferredLocation = lineLocation + destinationLineFragmentNode.location + location
            let lineFragmentMaximumLocation = lineLocation + destinationLineFragmentNode.location + destinationLineFragmentNode.value
            let lineMaximumLocation = lineLocation + line.data.length
            let maximumLocation = min(lineFragmentMaximumLocation, lineMaximumLocation)
            return min(preferredLocation, maximumLocation)
        }
    }

    private func locationForMovingUpwards(lineOffset: Int,
                                          fromLocation location: Int,
                                          inLineFragmentAt lineFragmentIndex: Int,
                                          of line: DocumentLineNode) -> Int {
        let takeLineCount = min(lineFragmentIndex, lineOffset)
        let remainingLineOffset = lineOffset - takeLineCount
        guard remainingLineOffset > 0 else {
            return locationForMoving(lineOffset: 0, fromLocation: location, inLineFragmentAt: lineFragmentIndex - takeLineCount, of: line)
        }
        guard let previousLine = foldService.visibleLine(before: line) else {
            // We've reached the beginning of the document so we move to the first character.
            return 0
        }
        let numberOfLineFragments = numberOfLineFragments(in: previousLine)
        let newLineFragmentIndex = numberOfLineFragments - 1
        return locationForMovingUpwards(lineOffset: remainingLineOffset - 1,
                                        fromLocation: location,
                                        inLineFragmentAt: newLineFragmentIndex,
                                        of: previousLine)
    }

    private func locationForMovingDownwards(lineOffset: Int,
                                            fromLocation location: Int,
                                            inLineFragmentAt lineFragmentIndex: Int,
                                            of line: DocumentLineNode) -> Int {
        let numberOfLineFragments = numberOfLineFragments(in: line)
        let takeLineCount = min(numberOfLineFragments - lineFragmentIndex - 1, lineOffset)
        let remainingLineOffset = lineOffset - takeLineCount
        guard remainingLineOffset > 0 else {
            return locationForMoving(lineOffset: 0, fromLocation: location, inLineFragmentAt: lineFragmentIndex + takeLineCount, of: line)
        }
        guard let nextLine = foldService.visibleLine(after: line) else {
            // We've reached the end of the document so we move to the last character.
            return line.location + line.data.length
        }
        return locationForMovingDownwards(lineOffset: remainingLineOffset - 1, fromLocation: location, inLineFragmentAt: 0, of: nextLine)
    }

    private func numberOfLineFragments(in line: DocumentLineNode) -> Int {
        let lineController = lineControllerStorage.getOrCreateLineController(for: line)
        return lineController.numberOfLineFragments
    }
}
