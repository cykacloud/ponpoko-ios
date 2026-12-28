import XCTest

/// What only a wide screen has: `scripts/taps.sh -d "Ponpoko iPad" PadTaps`.
final class PadTaps: Taps {
    override func setUp() async throws {
        try await super.setUp()
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "for an iPad")
        XCUIDevice.shared.orientation = .portrait
    }

    /// A list keeps its place while its pages change beside it, and what is open stays open as the iPad turns.
    func testBeside() {
        start("-section", "inbox")
        see("Choose something in the list")
        row("Draw the sky in tiles").tap()
        see("An approval is needed")
        shot("chosen")
        tap("Commits")
        gone("An approval is needed")
        XCTAssert(row("Draw the sky in tiles").isHittable)
        shot("deeper")
        row("The compass drifts").tap()
        see("Watch it wander")
        shot("another")
        XCUIDevice.shared.orientation = .landscapeLeft
        see("Watch it wander")
        sleep(1)
        shot("turned")
        app.terminate()
        start("-section", "projects")
        tap("Mine")
        row("Planetarium").tap()
        gone("Choose something in the list")
        shot("project")
    }

    /// The old lines beside the new ones, where there is room.
    func testColumns() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests/214/diffs")
        XCUIDevice.shared.orientation = .landscapeLeft
        _ = code("final class SkyRenderer")
        tap("Two columns", .any)
        sleep(1)
        shot("two")
        app.swipeUp()
        sleep(1)
        shot("two-lower")
        app.terminate()
        start("-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests/214/commits")
        XCUIDevice.shared.orientation = .portrait
        sleep(1)
        shot("commits")
    }

    /// Everything without a finger: sections by number, the palette, the page that is open, the way back.
    func testKeys() {
        start()
        see("To review")
        press("2") { self.find("Choose something in the list").exists }
        palette()
        shot("palette")
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        sleep(1)
        shot("arrows")
        press("k") { !self.field.exists }
        palette("planet", go: false)
        see("hoshi/planetarium")
        sleep(1)
        shot("found")
        press("k") { !self.field.exists }
        palette("hoshi/planetarium!214")
        see("An approval is needed")
        shot("opened")
        // of the project that is open, by its number alone
        palette("#92")
        see("Watch it wander")
        press("[") { self.find("An approval is needed").exists }
        palette("dark appearance")
        sleep(1)
        shot("dark")
        palette("automatic appearance")
        press(",") { self.find("Swipes").exists }
        shot("settings")
    }

    /// A row is its address for whatever it is dropped on, and a page can have a window of its own.
    func testWindowsAndDragging() {
        start("-section", "issues")
        let field = app.searchFields.firstMatch
        row("The compass drifts").press(forDuration: 0.8, thenDragTo: field, withVelocity: .slow, thenHoldForDuration: 0.6)
        sleep(2)
        shot("dragged")
        XCTAssert((field.value as? String)?.contains("/issues/92") == true, "\(field.value ?? "")")
        app.terminate()

        start("-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests/214")
        see("An approval is needed")
        palette("new window")
        sleep(4)
        if let folder = ProcessInfo.processInfo.environment["SHOTS"] { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "testWindows-screen.png")) }
        XCTAssertGreaterThan(app.windows.matching(NSPredicate(format: "identifier BEGINSWITH 'SceneWindow' OR elementType == 4")).count, 1)
    }

    private var field: XCUIElement { app.textFields["Pages, projects, commands"] }
    private func palette(_ text: String? = nil, go: Bool = true) {
        press("k") { self.field.exists }
        guard let text else { return }
        field.typeText(text)
        if go { sleep(1); field.typeText("\n"); XCTAssert(field.waitForNonExistence(timeout: 6)) }
    }
    /// The first key after a screen keyboard only tells a simulator that there is a real one.
    private func press(_ key: String, _ with: XCUIElement.KeyModifierFlags = .command, until done: () -> Bool) {
        for _ in 0..<3 where !done() { app.typeKey(key, modifierFlags: with); for _ in 0..<8 where !done() { usleep(250_000) } }
        if !done() { shot("missing"); XCTFail("“\(key)” did nothing") }
    }

    /// A row of the list on the left.
    private func row(_ words: String) -> XCUIElement {
        let it = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssert(it.waitForExistence(timeout: 6), "no row “\(words)”")
        return it
    }

    /// What is said about a design stands beside it.
    func testDesign() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/issues/95")
        tap("card.svg")
        XCTAssert(app.buttons["Comment 2"].waitForExistence(timeout: 10))
        see("Resolve")
        app.buttons["Comment 2"].tap()
        sleep(1)
        shot("design")
    }
}
