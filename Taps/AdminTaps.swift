import XCTest

/// Running an instance, security, analytics, and what the two models say.
final class AdminTaps: Taps {
    private let web = "https://gitlab.example/hoshi/planetarium/-", admin = "https://gitlab.example/admin/"
    private func holds(_ words: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
    private func waits(_ words: String, _ seconds: TimeInterval = 6, line: UInt = #line) { if !holds(words).waitForExistence(timeout: seconds) { shot("missing"); XCTFail("“\(words)” isn't on the screen", line: line) } }
    private func sure(_ words: String) { app.buttons.matching(NSPredicate(format: "label == %@", words)).allElementsBoundByIndex.last(where: \.isHittable)?.tap() }

    func testPeople() {
        start("-section", "admin")
        waits("2 people are waiting to be let in")
        holds("2 people are waiting to be let in").tap()
        waits("Pavel Aldrin")
        app.buttons["Let in"].firstMatch.tap()
        XCTAssert(app.buttons.matching(identifier: "Let in").element(boundBy: 1).waitForNonExistence(timeout: 6))
        shot("let-in")
        app.buttons["Refuse"].firstMatch.tap()
        waits("Refuse Noor Haddad?")
        shot("refuse")
        sure("Refuse")
        gone("Noor Haddad")
        holds("Ines Kowalczyk").tap()
        waits("ines@hoshi.example")
        tap("More")
        shot("menu")
        tap("Block")
        waits("Block Ines Kowalczyk?")
        sure("Block")
        waits("Blocked")
        shot("blocked")
    }

    func testAccount() {
        start("-open", "\(admin)users")
        tap("New account")
        sleep(1)
        app.textFields["Name"].firstMatch.tap(); app.typeText("Lena Orlova")
        app.textFields["Username"].firstMatch.tap(); app.typeText("lena")
        app.textFields["Email"].firstMatch.tap(); app.typeText("lena@hoshi.example")
        shot("new")
        app.navigationBars.buttons["Create"].tap()
        waits("@lena")
        shot("made")
    }

    func testWords() {
        start("-open", "\(admin)broadcast_messages")
        tap("New announcement")
        sleep(1)
        let field = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
        field.tap(); app.typeText("The telescope is closed on Monday")
        shot("new")
        app.navigationBars.buttons["Create"].tap()
        waits("The telescope is closed on Monday")
        shot("made")
    }

    func testInvitation() {
        start("-open", "\(admin)applications")
        tap("Register Ponpoko here")
        waits("Share the link")
        shot("code")
        app.buttons["Close"].firstMatch.tap()
        waits("Invite to Ponpoko")
        app.navigationBars.buttons["New application"].tap()
        sleep(1)
        shot("new")
    }

    func testJobs() {
        start("-open", "\(admin)background_jobs")
        waits("gitlab-1")
        for _ in 0..<3 where !app.buttons["Resume"].isHittable { app.swipeUp(velocity: .slow) }
        app.buttons["Resume"].firstMatch.tap()
        XCTAssert(app.buttons["Resume"].waitForNonExistence(timeout: 6))
        shot("going")
    }

    func testWeakness() {
        start("-open", "\(web)/security/vulnerability_report")
        waits("2 vulnerabilities")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'High'")).firstMatch.tap()
        gone("A weak random number for a file's name")
        shot("high")
        holds("A key of the map service in the code").tap()
        tap("Dismiss")
        sleep(1)
        holds("Only used in tests").tap()
        shot("why")
        app.navigationBars.buttons["Dismiss"].tap()
        waits("Dismissed")
        waits("Only used in tests")
        shot("dismissed")
        tap("More")
        tap("Create an issue")
        sleep(1)
        shot("issue")
    }

    func testNumbers() {
        start("-open", "\(web)/analytics/dashboards")
        waits("Time to merge")
        app.swipeUp(velocity: .slow)
        shot("pipelines")
        app.swipeUp()
        shot("dora")
        app.swipeUp(); app.swipeUp()
        shot("languages")
        app.buttons["Year"].tap()
        sleep(2)
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        shot("year")
    }

    func testDuo() {
        start("-open", "\(web)/jobs/612")
        waits("Explain")
        sleep(1)
        tap("More")
        sleep(1)
        shot("menu")
        tap("Ask GitLab Duo")
        shot("empty")
        tap("Why did it fail?")
        waits("leap", 12)
        sleep(1)
        shot("answer")
        app.textFields.firstMatch.exists ? app.textFields.firstMatch.tap() : app.textViews.firstMatch.tap()
        app.typeText("How do I test it?")
        shot("typed")
        tap("Send")
        sleep(5)
        shot("second")
        tap("Chats")
        sleep(1)
        shot("chats")
    }

    /// What Apple's model writes differs from one system to another: only that something is written is looked at.
    func testPocket() {
        start("-open", "\(web)/jobs/612")
        tap("Explain")
        waits("Try again", 30)
        shot("explained")
        app.terminate()
        start("-changed", "-sheet", "changes")
        tap("Suggest")
        waits("Try again", 20)
        shot("message")
        app.terminate()
        start("-open", "\(web)/merge_requests/214")
        tap("More")
        tap("Sum up")
        waits("Try again", 30)
        shot("sum")
    }
}
