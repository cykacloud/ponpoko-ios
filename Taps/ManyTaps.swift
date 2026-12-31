import XCTest

/// Several rows at once: chosen, looked over before anything is sent, and then done.
final class ManyTaps: Taps {
    private func has(_ words: String, _ seconds: TimeInterval = 6, line: UInt = #line) { if !app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.waitForExistence(timeout: seconds) { shot("missing"); XCTFail("“\(words)” isn't on the screen", line: line) } }

    func testLabels() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/issues")
        see("Issues")
        tap("Select")
        see("Select items")
        shot("choosing")
        for words in ["Show satellites", "The compass drifts", "Dim the map"] { app.cells.containing(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.tap() }
        see("3 selected")
        shot("chosen")
        tap("Labels")
        has("On 1 of 3")
        shot("labels")
        tap("accessibility")
        app.navigationBars.buttons["Next"].tap()
        see("3 will change")
        shot("preview")
        tap("Change 3")
        gone("Change 3")
        sleep(1)
        shot("done")
        see("Select")
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 4))
    }

    /// What is so already stays, and it is said why.
    func testClose() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/issues")
        tap("All")
        tap("Select")
        tap("Select all")
        tap("Close or reopen")
        shot("menu")
        app.buttons["Close"].firstMatch.tap()
        has("will change")
        for _ in 0..<6 where !app.staticTexts["Already so"].exists { app.swipeUp() }
        has("Already so")
        shot("preview")
    }

    func testReviews() {
        start("-section", "reviews")
        tap("Select")
        tap("Select all")
        tap("Assign to")
        see("Sora Lindqvist", within: 8)
        shot("people")
        tap("Nobody")
        has("Already so")
        shot("preview")
    }

    func testInbox() {
        start("-section", "inbox")
        tap("Select")
        for i in 0..<3 { app.cells.element(boundBy: i).tap() }
        see("3 selected")
        shot("chosen")
        tap("Later")
        shot("later")
        app.buttons["Tomorrow morning"].firstMatch.tap()
        sleep(1)
        shot("after")
        tap("Select")
        tap("Select all")
        tap("Mark as done")
        sleep(1)
        shot("empty")
    }
}
