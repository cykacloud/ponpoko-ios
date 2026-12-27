import XCTest

/// Settings, members and everything that is made in them.
final class ManageTaps: Taps {
    private let web = "https://gitlab.example/hoshi/planetarium/-"
    private func holds(_ words: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
    private func type(_ words: String, in field: String) {
        let it = app.textFields[field].firstMatch.exists ? app.textFields[field].firstMatch : app.textViews[field].firstMatch
        XCTAssert(it.waitForExistence(timeout: 4), "no field “\(field)”")
        it.tap()
        app.typeText(words)
    }

    func testVariable() {
        start("-open", "\(web)/settings")
        tap("Variables")
        tap("New variable")
        sleep(1)
        shot("new")
        type("MOON_KEY", in: "API_URL")
        type("short", in: "Value")
        tap("In logs")
        shot("seen")
        tap("Masked")
        XCTAssertFalse(app.navigationBars.buttons["Create"].isEnabled)
        shot("bad")
        type("longer", in: "Value")
        app.navigationBars.buttons["Create"].tap()
        XCTAssert(holds("MOON_KEY").waitForExistence(timeout: 6))
        holds("MOON_KEY").tap()
        sleep(1)
        XCTAssertFalse(holds("shortlonger").exists, "a value is open before it was asked for")
        tap("Show value")
        sleep(1)
        shot("value")
        tap("Delete")
        sleep(1)
        shot("ask")
        app.buttons.matching(NSPredicate(format: "label == 'Delete'")).allElementsBoundByIndex.first(where: \.isHittable)?.tap()
        gone("MOON_KEY")
    }

    func testSchedule() {
        start("-open", "\(web)/pipeline_schedules")
        XCTAssert(holds("Fresh star catalog").waitForExistence(timeout: 6))
        holds("Fresh star catalog").tap()
        sleep(1)
        shot("week")
        app.buttons["Close"].firstMatch.tap()
        tap("New schedule")
        sleep(1)
        type("Moon phases", in: "What is it for")
        tap("Repeat")
        shot("pace")
        tap("Every month")
        sleep(1)
        shot("month")
        app.navigationBars.buttons["Create"].tap()
        XCTAssert(holds("Moon phases").waitForExistence(timeout: 6))
        shot("made")
    }

    func testToken() {
        start("-open", "\(web)/settings")
        tap("Access tokens")
        tap("New token")
        sleep(1)
        type("Night bot", in: "Name")
        shot("new")
        for _ in 0..<4 where !holds("Read the code").isHittable { app.swipeUp(velocity: .slow) }
        holds("Read the code").tap()
        shot("scopes")
        app.navigationBars.buttons["Create"].tap()
        sleep(2)
        shot("secret")
        tap("Done")
        XCTAssert(holds("Night bot").waitForExistence(timeout: 6))
    }

    func testMembers() {
        start("-open", "\(web)/project_members")
        tap("Let in")
        sleep(1)
        shot("let-in")
        tap("Developer")
        XCTAssert(app.buttons["Let in"].waitForNonExistence(timeout: 6))
        holds("Juno Castellan").tap()
        sleep(1)
        shot("member")
        tap("Role")
        shot("roles")
        tap("Reporter")
        tap("Save")
        sleep(1)
        shot("changed")
        app.navigationBars.buttons.matching(NSPredicate(format: "label == 'Add'  OR label == 'Add a person'")).firstMatch.tap()
        sleep(1)
        shot("menu")
        if app.buttons["Invite by email"].exists { tap("Invite by email") }
        type("luna@example.org", in: "Email")
        app.navigationBars.buttons["Invite"].tap()
        XCTAssert(holds("luna@example.org").waitForExistence(timeout: 6))
        shot("invited")
    }

    func testSettings() {
        start("-open", "\(web)/settings")
        tap("Merge requests", .button)
        tap("A skipped pipeline counts as passed", .switch)
        tap("Merge with")
        tap("Fast-forward only")
        sleep(1)
        shot("merging")
        XCTAssertEqual(app.switches.matching(NSPredicate(format: "label BEGINSWITH 'A skipped pipeline'")).firstMatch.value as? String, "1")
        back()
        tap("General")
        tap("Access")
        tap("Private")
        sleep(1)
        shot("reach")
        app.buttons["Private"].firstMatch.tap()
        XCTAssert(holds("Seen by its members only").waitForExistence(timeout: 6))
        tap("Delete project")
        sleep(1)
        shot("delete")
    }

    func testFlagAndHook() {
        start("-open", "\(web)/feature_flags")
        app.switches["satellites"].firstMatch.tap()
        sleep(1)
        XCTAssertEqual(app.switches["satellites"].firstMatch.value as? String, "1")
        tap("New feature flag")
        sleep(1)
        shot("flag")
        app.buttons["Close"].firstMatch.tap()
        start("-open", "\(web)/hooks/21")
        XCTAssert(holds("HTTP 502").waitForExistence(timeout: 6))
        holds("HTTP 502").tap()
        sleep(1)
        shot("delivery")
        app.buttons["Close"].firstMatch.tap()
        tap("More")
        shot("more")
    }

    func testNewcomers() {
        start("-section", "projects")
        tap("New project")
        shot("menu")
        app.buttons.matching(NSPredicate(format: "label == 'New project'")).allElementsBoundByIndex.last?.tap()
        sleep(1)
        type("Night log", in: "Name")
        shot("project")
        tap("Create")
        XCTAssert(app.staticTexts["Night log"].waitForExistence(timeout: 6))
        shot("made")
        start("-open", "https://gitlab.example/hoshi/planetarium")
        tap("More")
        tap("Fork")
        sleep(1)
        shot("fork")
        app.navigationBars.buttons["Fork"].tap()
        XCTAssert(holds("Fork of hoshi/planetarium").waitForExistence(timeout: 6))
        shot("forked")
    }

    func testIncident() {
        start("-open", "https://gitlab.example/hoshi/ephemeris/-/issues/13")
        see("Orbits are a day old for everybody")
        shot("incident")
        tap("Severity")
        tap("Critical")
        sleep(1)
        XCTAssert(holds("Critical").exists)
        tap("Add what happened")
        sleep(1)
        type("Fresh orbits are back", in: "What happened")
        shot("line")
        app.navigationBars.buttons["Save"].tap()
        XCTAssert(holds("Fresh orbits are back").waitForExistence(timeout: 6))
        shot("story")
    }
}
