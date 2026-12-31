import XCTest

/// Filters that are kept: made from a list or from nothing, shown on the home screen, as a tab and as a page.
final class SieveTaps: Taps {
    private func has(_ words: String, _ seconds: TimeInterval = 6, line: UInt = #line) { if !app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.waitForExistence(timeout: seconds) { shot("missing"); XCTFail("“\(words)” isn't on the screen", line: line) } }

    /// A list is narrowed, and the filter is kept with a tab of its own.
    func testSave() {
        start("-fresh", "-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests")
        see("Merge requests")
        tap("Filter")
        shot("filter")
        tap("Drafts")
        shot("drafts")
        app.buttons["Without drafts"].firstMatch.tap()
        tap("Author")
        tap("Mika Oyelaran")
        sleep(1)
        shot("chosen")
        tap("Save this filter…")
        shot("editor")
        let name = app.textFields.firstMatch
        XCTAssertEqual(name.value as? String, "Mika Oyelaran")
        for _ in 0..<3 { app.swipeUp(velocity: .slow) }
        has("Now")
        shot("answer")
        tap("Save")
        gone("New filter")
        shot("saved")
        tap("Done")
        sleep(1)
        shot("narrowed")
    }

    /// From nothing, on the home screen and in the tabs, and gone again.
    func testHome() {
        start("-fresh")
        for _ in 0..<8 where !find("Open Up next", .button).isHittable { app.swipeUp(velocity: .slow) }
        shot("card")
        tap("Open Up next")
        sleep(1)
        shot("page")
        tap("More")
        shot("menu")
        tap("Show in tabs")
        has("Which one should make room?")
        shot("swap")
        // the tab itself has the same name and lies under the question
        app.buttons.matching(NSPredicate(format: "label == %@", "Merges")).allElementsBoundByIndex.first { $0.frame.midY < app.frame.maxY - 130 }?.tap()
        XCTAssert(app.tabBars.buttons["Up next"].waitForExistence(timeout: 4))
        app.tabBars.buttons["Up next"].tap()
        sleep(1)
        shot("tab")
        // gone with its tab, and the app stands somewhere
        tap("More")
        tap("Delete filter")
        app.buttons.matching(NSPredicate(format: "label == %@", "Delete filter")).allElementsBoundByIndex.last?.tap()
        XCTAssert(app.tabBars.buttons["Up next"].waitForNonExistence(timeout: 4))
        sleep(1)
        shot("gone")
    }

    func testNew() {
        start("-fresh", "-section", "settings", "-page", "filters")
        see("Filters")
        tap("New filter")
        shot("empty")
        tap("Where")
        shot("where")
        app.buttons["In a group…"].firstMatch.tap()
        tap("Hoshi")
        sleep(1)
        tap("Labels")
        see("type::bug", within: 8)
        shot("labels")
        tap("type::bug")
        tap("Done")
        sleep(1)
        let name = app.textFields.firstMatch
        for _ in 0..<4 where !name.isHittable { app.swipeDown(velocity: .slow) }
        name.tap(); name.typeText("Bugs of hoshi\n")
        for _ in 0..<3 { app.swipeUp(velocity: .slow) }
        shot("answer")
        tap("Save")
        see("Bugs of hoshi")
        shot("list")
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", "Up next")).firstMatch.swipeLeft()
        shot("swiped")
        app.buttons["Delete"].firstMatch.tap()
        gone("Up next")
    }
}
