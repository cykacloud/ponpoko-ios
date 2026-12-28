import XCTest

/// What a paid GitLab has, and comments that do something.
final class PaidTaps: Taps {
    private var web: String { "https://gitlab.example/hoshi/planetarium/-" }
    private func row(_ words: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }

    @discardableResult private func reach(_ words: String, line: UInt = #line) -> XCUIElement { reach(row(words), line: line) }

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
        see("Reopen")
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
        for _ in 0..<6 where !row("Value stream, Delivery").exists { app.swipeDown(velocity: .slow) }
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
        shot("sent")
        let label = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'high' AND label CONTAINS 'priority'")).firstMatch
        for _ in 0..<6 where !label.exists { app.swipeDown(velocity: .slow) }
        XCTAssert(label.waitForExistence(timeout: 3))
        sleep(1)
        shot("obeyed")
    }
}
