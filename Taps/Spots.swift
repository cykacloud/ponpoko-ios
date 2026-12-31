import XCTest

/// For translators: every screen with the places of its words, which translate.cyka.cloud shows beside a text.
/// `SCREENS` names the screens as `scripts/shots.sh` does, and a picture and a list of words are left in `SHOTS` for each.
final class Spots: Taps {
    private struct Word: Encodable { var text: String; var x: Double; var y: Double; var w: Double; var h: Double }

    func testScreens() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let screens = environment["SCREENS"], environment["WORDS"] != nil, let folder = environment["SHOTS"] else { throw XCTSkip("it is run by hand") }
        for screen in screens.split(separator: "\n") {
            let parts = screen.split(separator: "|", maxSplits: 1).map(String.init)
            app.launchArguments = (parts[0] == "welcome" ? [] : ["-demo"]) + ["-AppleLanguages", "(en)", "-AppleLocale", "en"] + (parts.count > 1 ? parts[1].split(separator: " ").map(String.init) : [])
            app.launch()
            sleep(2)
            guard let tree = try? app.snapshot() else { continue }
            let whole = tree.frame
            var words: [Word] = []
            // what stands under the keyboard is told of as if it could be seen
            var keyboard = CGRect.null
            func seek(_ s: any XCUIElementSnapshot) { if s.elementType == .keyboard { keyboard = s.frame } else { s.children.forEach(seek) } }
            seek(tree)
            func gather(_ s: any XCUIElementSnapshot) {
                guard s.elementType != .keyboard else { return }
                let f = s.frame, middle = CGPoint(x: f.midX, y: f.midY)
                if f.width > 4, f.height > 4, whole.contains(middle), !keyboard.contains(middle) {
                    for text in Set([s.label, s.title, s.placeholderValue ?? ""]) where !text.isEmpty {
                        words.append(Word(text: text, x: f.minX / whole.width, y: f.minY / whole.height, w: f.width / whole.width, h: f.height / whole.height))
                    }
                }
                s.children.forEach(gather)
            }
            gather(tree)
            let place = URL(filePath: folder).appending(path: parts[0])
            try app.screenshot().pngRepresentation.write(to: place.appendingPathExtension("png"))
            try JSONEncoder().encode(words).write(to: place.appendingPathExtension("json"))
        }
    }
}
