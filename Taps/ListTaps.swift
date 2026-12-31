import XCTest

/// Lists that move under a finger, groups in groups, the person's page.
final class ListTaps: Taps {
    /// Small drags near the top, where bars that change their height would push the list back and forth.
    func testStill() {
        start("-section", "projects")
        tap("Mine")
        see("Planetarium")
        let field = app.searchFields.firstMatch, tabs = app.tabBars.firstMatch
        let search = field.frame, bar = tabs.frame, title = find("Projects", .staticText).frame
        XCTAssert(field.exists && field.isHittable)
        func drag(_ from: CGFloat, _ to: CGFloat) { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from)).press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)), withVelocity: .fast, thenHoldForDuration: 0) }
        for (a, b) in [(0.6, 0.5), (0.5, 0.62), (0.6, 0.45), (0.5, 0.7), (0.7, 0.3), (0.4, 0.55), (0.5, 0.6), (0.4, 0.8)] { drag(a, b) }
        shot("after")
        XCTAssertEqual(field.frame.minY, search.minY, accuracy: 1)
        XCTAssertEqual(field.frame.height, search.height, accuracy: 1)
        drag(0.8, 0.3)
        sleep(1)
        shot("down")
        // the bar keeps all its tabs, and the field its place
        XCTAssertEqual(tabs.frame, bar)
        XCTAssert(find("Inbox", .button).isHittable && field.isHittable)
        // and the title is as large as it was
        XCTAssertEqual(find("Projects", .staticText).frame, title)
    }

    /// The last row stands well clear of the tab bar when the list has come to its end.
    func testEnd() {
        start("-section", "projects")
        see("Hoshi")
        for _ in 0..<4 { app.swipeUp(velocity: .fast) }
        sleep(1)
        shot("end")
        let last = app.cells.allElementsBoundByIndex.filter { $0.isHittable }.map(\.frame.maxY).max() ?? 0
        XCTAssertGreaterThan(last, app.frame.midY)
        XCTAssertLessThan(last, app.tabBars.firstMatch.frame.minY - 20)
    }

    /// Down to a project in a group in a group in a group without leaving the list, and back up by its path.
    func testGroups() {
        start("-section", "projects")
        let more = app.buttons["More"].firstMatch
        XCTAssert(more.waitForExistence(timeout: 6))
        more.tap(); tap("Collapse all")
        gone("Tracker")
        shot("closed")
        tap("Hoshi"); tap("Instruments"); tap("Mounts"); tap("Firmware")
        see("Tracker")
        shot("open")
        tap("Tracker")
        see("hoshi")
        app.buttons["BackButton"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        field.tap(); field.typeText("lesson")
        see("Lesson Plans")
        shot("found")
        tap("Lesson Plans")
        tap("outreach")
        for _ in 0..<4 where !find("Inside").exists { app.swipeUp(velocity: .slow) }
        see("Inside", .any)
        shot("group")
        // every screen on the way has its name in the list behind the back button
        // let go of outside, as the list opens under the finger
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.095, dy: 0.107)).press(forDuration: 1.5, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.7)))
        sleep(1)
        shot("back")
        XCTAssert(app.buttons["Lesson Plans"].firstMatch.exists)
    }

    /// One tap from the picture to the person, and an account more by a long press.
    func testProfile() {
        start()
        tap("Profile")
        see("Accounts", .any)
        shot("profile")
        tap("Settings")
        see("Appearance")
        shot("settings")
        app.buttons["BackButton"].firstMatch.tap()
        tap("Add an account")
        sleep(1)
        shot("add")
        // one sheet over the other, each with its own
        close(); close()
        find("Profile", .button).press(forDuration: 1)
        see("Add an account")
        shot("menu")
        tap("Add an account")
        sleep(1)
        shot("add-too")
        XCTAssertFalse(find("Accounts", .any).exists)
    }

    private func close(line: UInt = #line) {
        guard let button = app.buttons.matching(NSPredicate(format: "label == 'Close'")).allElementsBoundByIndex.last(where: \.isHittable) else { return XCTFail("nothing to close", line: line) }
        button.tap()
        sleep(1)
    }

    /// To-dos of two accounts in one list; one of the other account opens with its account, over the same list.
    func testAllInboxes() {
        start("-neighbour", "-section", "inbox")
        let other = app.buttons.matching(NSPredicate(format: "label CONTAINS 'git.example.org'"))
        XCTAssert(other.firstMatch.waitForExistence(timeout: 10))
        shot("both")
        app.buttons["More"].firstMatch.tap()
        see("All accounts")
        shot("menu")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.95)).tap()
        other.firstMatch.tap()
        see("Changes", within: 10)
        shot("page")
        back()
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'gitlab.example'")).firstMatch.waitForExistence(timeout: 10))
        shot("back")
        // the second account leaves before another walk begins
        app.terminate()
        start()
        see("Home")
    }
}
