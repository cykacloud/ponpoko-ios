import XCTest

/// Goes through the app as a person does, on made-up data: `scripts/taps.sh`.
/// With `SHOTS` in the environment every step leaves a picture in that folder.
@MainActor
class Taps: XCTestCase {
    let app = XCUIApplication()
    private var step = 0

    override func setUp() async throws { continueAfterFailure = false }

    func start(_ arguments: String...) {
        app.launchArguments = ["-demo", "-AppleLanguages", "(en)", "-AppleLocale", "en"] + arguments
        app.launch()
    }

    func shot(_ name: String, of screen: XCUIApplication? = nil) {
        step += 1
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        let who = self.name.split(separator: " ").last.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "]")) } ?? "taps"
        try? (screen ?? app).screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "\(who)-\(String(format: "%02d", step))-\(name).png"))
    }

    /// Whatever carries these words: a button, a row, a tab.
    func find(_ words: String, _ kind: XCUIElement.ElementType = .any) -> XCUIElement {
        app.descendants(matching: kind).matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@ OR title == %@", words, words + ",", words)).firstMatch
    }

    /// A line of code: it is spoken with its number and with what became of it.
    func code(_ words: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let it = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        if !it.waitForExistence(timeout: 6) { shot("missing"); XCTFail("“\(words)” isn't in the code", file: file, line: line) }
        return it
    }

    @discardableResult
    func see(_ words: String, _ kind: XCUIElement.ElementType = .any, within seconds: TimeInterval = 6, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let it = find(words, kind)
        if !it.waitForExistence(timeout: seconds) { shot("missing"); XCTFail("“\(words)” isn't on the screen", file: file, line: line) }
        return it
    }

    func tap(_ words: String, _ kind: XCUIElement.ElementType = .button, file: StaticString = #filePath, line: UInt = #line) {
        // a list makes its rows as they come near
        let it = find(words, kind)
        if !it.waitForExistence(timeout: 3) { for _ in 0..<5 where !it.exists { app.swipeUp(velocity: .slow) } }
        see(words, kind, within: 1, file: file, line: line)
        bring(it)
        if !it.isHittable { shot("covered"); XCTFail("“\(words)” can't be reached with a finger", file: file, line: line) }
        // a switch turns only under its own knob, and its row is wider
        if kind == .switch { it.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() } else { it.tap() }
    }

    /// Moves the page a little at a time until this can be pressed: a swipe would go past it, and a bar may lie over it.
    func bring(_ it: XCUIElement) {
        for _ in 0..<12 where it.exists && !it.isHittable {
            let up = it.frame.midY > app.frame.midY, from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.6 : 0.4))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.4 : 0.6)), withVelocity: .default, thenHoldForDuration: 0.1)
        }
    }

    /// Waits for a row, comes down to it when it is lower, and out from under the bars that float over both ends of a page.
    @discardableResult func reach(_ it: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        if !it.waitForExistence(timeout: 6) { for _ in 0..<10 where !it.exists { app.swipeUp(velocity: .slow) } }
        for _ in 0..<12 where it.exists {
            let low = it.frame.maxY > app.frame.maxY - 130, high = it.frame.minY < 150
            if it.isHittable, !low, !high { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: high ? 0.4 : 0.6)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: high ? 0.6 : 0.4)), withVelocity: .default, thenHoldForDuration: 0.1)
        }
        if !it.exists || !it.isHittable { shot("missing"); XCTFail("“\(it.exists ? it.label : it.description)” can't be reached", file: file, line: line) }
        return it
    }

    func gone(_ words: String, file: StaticString = #filePath, line: UInt = #line) {
        if !find(words).waitForNonExistence(timeout: 6) { shot("still-here"); XCTFail("“\(words)” is still on the screen", file: file, line: line) }
    }

    func back() { app.navigationBars.buttons.element(boundBy: 0).tap() }
}
