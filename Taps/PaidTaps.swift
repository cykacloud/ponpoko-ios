import XCTest

/// What a paid GitLab has, and comments that do something.
final class PaidTaps: Taps {
    private var web: String { "https://gitlab.example/hoshi/planetarium/-" }
    private func row(_ words: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }

    /// Waits for a row, coming down to it when it is lower.
    @discardableResult private func reach(_ words: String, line: UInt = #line) -> XCUIElement {
        let it = row(words)
        if !it.waitForExistence(timeout: 6) { for _ in 0..<10 where !it.exists { app.swipeUp(velocity: .slow) } }
        // from under the bar at the bottom, a little at a time
        for _ in 0..<8 where it.exists && (!it.isHittable || it.frame.maxY > app.frame.maxY - 130) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)), withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        if !it.exists || !it.isHittable { shot("missing"); XCTFail("“\(words)” can't be reached", line: line) }
        return it
    }

    func testStatusAndIteration() {
        start("-open", "\(web)/issues/31")
        reach("In progress")
        shot("issue")
        reach("In progress").tap()
        sleep(1)
        shot("statuses")
        tap("In review")
        reach("In review")
        reach("Iteration, ").tap()
        sleep(1)
        shot("iterations")
        tap("No iteration", .any)
        reach("Iteration, None")
        shot("changed")
        // the end closes it
        reach("In review").tap()
        tap("Done")
        see("Closed")
        shot("done")
    }

    func testIterations() {
        start("-open", "https://gitlab.example/groups/hoshi")
        reach("Iterations").tap()
        reach("Going on")
        shot("list")
        reach("Going on").tap()
        see("Going on")
        reach("The sky stutters")
        shot("one")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Closed")
        sleep(1)
        shot("closed")
    }

    func testFilterByIteration() {
        start("-open", "\(web)/issues")
        tap("Filter")
        reach("Iteration, Any").tap()
        sleep(1)
        shot("choices")
        tap("The current one", .any)
        sleep(1)
        tap("Done")
        reach("The sky stutters")
        XCTAssertFalse(row("The compass drifts").exists)
        shot("current")
    }

    func testValueStream() {
        start("-open", "\(web)/analytics/dashboards")
        reach("Staging")
        shot("stream")
        reach("Review, ").tap()
        sleep(1)
        shot("stage")
        app.buttons["Close"].firstMatch.tap()
        sleep(1)
        reach("Value stream, Delivery").tap()
        tap("Reviews only")
        sleep(1)
        XCTAssertFalse(row("Staging").exists)
        shot("other")
    }

    func testCommands() {
        start("-open", "\(web)/issues/95")
        tap("Comment")
        let text = app.textViews.firstMatch
        XCTAssert(text.waitForExistence(timeout: 6))
        text.typeText("/")
        reach("/assign")
        shot("commands")
        text.typeText("lab")
        reach("/label").tap()
        sleep(1)
        shot("labels")
        text.typeText("prio")
        reach("priority::high").tap()
        text.typeText("\n/ass")
        row("/assign").tap()
        _ = row("@mika").waitForExistence(timeout: 6)
        row("@mika").tap()
        shot("written")
        XCTAssertEqual(text.value as? String, "/label ~priority::high \n/assign @mika ")
        text.typeText("\nLook at this, @so")
        XCTAssert(row("@sora").waitForExistence(timeout: 6))
        shot("mention")
        text.typeText("\n/clo")
        reach("/close").tap()
        tap("Send")
        see("Reopen")
        XCTAssert(app.staticTexts["priority::high"].waitForExistence(timeout: 6) || app.otherElements["priority::high"].exists)
        sleep(1)
        shot("obeyed")
    }
}
