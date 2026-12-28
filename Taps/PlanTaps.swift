import XCTest

/// Issues with what is around them, boards, milestones, wikis, snippets and epics.
final class PlanTaps: Taps {
    private let host = "https://gitlab.example"
    /// A row that says something else before its name.
    private func open(_ words: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssert(row.waitForExistence(timeout: 6), "“\(words)” isn't on the screen")
        row.tap()
    }
    private var web: String { "\(host)/hoshi/planetarium/-" }

    func testAroundAnIssue() {
        start("-open", "\(web)/issues/31")
        shot("top")
        reach(find("Milestone", .button)).tap()
        shot("milestones")
        tap("3.3 Satellites")
        see("Milestone, 3.3 Satellites")
        tap("Time")
        shot("time")
        tap("+30m")
        sleep(1)
        shot("spent")
        app.buttons["Close"].firstMatch.tap()
        // a small task is typed at the end of the others
        for _ in 0..<6 where !app.textFields["Add a task"].isHittable { app.swipeUp(velocity: .slow) }
        app.textFields["Add a task"].tap()
        app.typeText("Tell when it is cloudy\n")
        see("Tell when it is cloudy")
        shot("task")
        app.typeText("\n")
        tap("Link an issue")
        sleep(1)
        shot("link")
        app.buttons["Close"].firstMatch.tap()
        reach(find("Start work", .button)).tap()
        sleep(1)
        shot("start")
        tap("Create")
        see("Draft")
        shot("started")
    }

    func testFilter() {
        start("-open", "\(web)/issues")
        tap("Filter")
        shot("filter")
        tap("Labels")
        sleep(1)
        shot("labels")
        tap("type::bug", .any)
        tap("Done")
        sleep(1)
        shot("filtered")
        tap("Done")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'The compass drifts'")).firstMatch.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Show satellites'")).firstMatch.exists)
        shot("bugs")
    }

    func testNewIssueAnywhere() {
        start("-section", "issues")
        tap("New issue")
        sleep(1)
        shot("form")
        tap("Project")
        sleep(1)
        shot("projects")
        tap("Planetarium")
        app.typeText("The moon is upside down")
        shot("typed")
        tap("Create")
        see("Close")
    }

    func testBoard() {
        start("-open", "\(web)/boards")
        see("Meteor showers in the calendar", .any)
        app.swipeLeft()
        sleep(1)
        shot("second")
        app.swipeLeft()
        see("Show satellites and the space station", .button)
        // the menu of a card is left alone here: while one is open the test waits a minute for the app to come to rest
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS '#97'")).firstMatch, other = app.buttons.matching(NSPredicate(format: "label CONTAINS '#31'")).firstMatch
        XCTAssertLessThan(other.frame.minY, card.frame.minY)
        // held for less than a menu takes, then carried over the first one
        card.press(forDuration: 0.45, thenDragTo: other, withVelocity: 300, thenHoldForDuration: 0.6)
        sleep(1)
        shot("dropped")
        XCTAssertLessThan(card.frame.minY, other.frame.minY)
        tap("Add a column")
        sleep(1)
        shot("labels")
    }

    func testMilestone() {
        start("-open", "\(web)/milestones")
        tap("3.2 Tiles")
        sleep(1)
        shot("top")
        app.swipeUp()
        shot("list")
        back()
        tap("New milestone")
        app.typeText("4.0 Telescopes")
        shot("form")
        tap("Create")
        see("4.0 Telescopes", .any)
        shot("made")
    }

    func testWiki() {
        start("-open", "\(web)/wikis")
        app.cells.buttons["Home"].firstMatch.tap()
        sleep(1)
        shot("home")
        tap("Edit")
        sleep(1)
        shot("editor")
        app.buttons["Close"].firstMatch.tap()
        back()
        tap("New page")
        app.textFields.firstMatch.tap()
        app.typeText("guide/lenses")
        app.textViews.firstMatch.tap()
        app.typeText("Clean them **gently**. See [[Home]].")
        shot("typed")
        tap("Save")
        see("lenses", .any)
        shot("saved")
    }

    func testSnippet() {
        start("-section", "snippets")
        open("Pack the catalog by hand")
        sleep(1)
        shot("snippet")
        tap("Open file")
        sleep(1)
        shot("file")
        app.buttons["Close"].firstMatch.tap()
        tap("Edit")
        sleep(1)
        shot("editor")
    }

    func testEpic() {
        start("-open", "\(host)/groups/hoshi")
        tap("Epics")
        open("Follow everything that moves")
        sleep(1)
        shot("top")
        app.swipeUp()
        shot("parts")
        tap("Comment")
        app.textViews.firstMatch.typeText("Soon")
        tap("Send")
        see("Soon", .any)
    }

    /// A design of an issue: what is said about its places, a word of one's own, an answer and an end to it.
    func testDesign() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/issues/95")
        see("Designs")
        shot("issue")
        tap("card.svg")
        see("1 of 2")
        XCTAssert(app.buttons["Comment 1"].waitForExistence(timeout: 10))
        shot("design")
        app.buttons["Comment 2"].tap()
        see("Resolve")
        shot("said")
        app.buttons["Close"].firstMatch.tap()
        tap("Comment")
        see("Tap the place it is about")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        app.typeText("Is this Orion?")
        shot("writes")
        tap("Send")
        XCTAssert(app.buttons["Comment 4"].waitForExistence(timeout: 10))
        shot("placed")
        app.buttons["The next one"].tap()
        see("2 of 2")
        shot("next")
    }
}
