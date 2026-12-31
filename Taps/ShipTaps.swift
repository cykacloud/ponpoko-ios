import XCTest

/// Releases, environments and registries: what a project gives out.
final class ShipTaps: Taps {
    private let web = "https://gitlab.example/hoshi/planetarium/-"
    private func holds(_ words: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }

    /// The results of a pipeline's tests, the broken ones first, and the files its jobs have left.
    func testLeftovers() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/pipelines/9215")
        reach(find("Tests", .button)); tap("Tests"); sleep(1); shot("tests")
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'testDarkSkyIsDark'")).firstMatch.tap(); sleep(1); shot("test")
        start("-open", "https://gitlab.example/hoshi/planetarium/-/jobs/612")
        tap("Files"); sleep(1); shot("files")
        tap("Keep for good"); XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'kept for good'")).firstMatch.waitForExistence(timeout: 6)); shot("kept")
        tap("Delete files"); sleep(1); shot("asks"); app.buttons.matching(NSPredicate(format: "label == 'Delete'")).allElementsBoundByIndex.last { $0.isHittable }?.tap(); sleep(1); shot("deleted")
    }

    func testRelease() {
        start("-open", "\(web)/releases")
        tap("New release")
        sleep(1)
        shot("new")
        app.textFields["v1.0.0"].tap()
        app.typeText("v3.3.0")
        tap("List commits since the last release")
        sleep(2)
        shot("notes")
        tap("Publish")
        XCTAssert(app.navigationBars["v3.3.0"].waitForExistence(timeout: 6))
        shot("made")
        tap("More")
        tap("Add a link")
        sleep(1)
        shot("link")
        app.textFields["Name"].tap()
        app.typeText("How it looks")
        app.textFields["https://"].tap()
        app.typeText("hoshi.example/look")
        app.navigationBars.buttons["Create"].firstMatch.tap()
        see("How it looks")
        tap("More")
        tap("Delete release")
        shot("ask")
        app.buttons["Delete"].firstMatch.tap()
        XCTAssert(holds("Fixed").waitForExistence(timeout: 6))
        XCTAssertFalse(holds("v3.3.0").exists)
        shot("list")
    }

    func testEnvironment() {
        start("-open", "\(web)/environments")
        XCTAssert(holds("sky-tiles").waitForExistence(timeout: 6))
        tap("Stopped")
        sleep(1)
        shot("stopped")
        tap("Active")
        holds("staging").tap()
        let row = holds("test the zoom limit")
        XCTAssert(row.waitForExistence(timeout: 6))
        row.swipeRight()
        shot("swipe")
        if app.buttons["Roll back"].firstMatch.exists { app.buttons["Roll back"].firstMatch.tap() }
        sleep(1)
        shot("back")
        app.buttons["Roll back"].firstMatch.tap()
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'now' AND label CONTAINS 'test the zoom limit'")).firstMatch.waitForExistence(timeout: 6))
        shot("going")
        tap("More")
        tap("Stop environment")
        sleep(1)
        shot("stop")
        app.buttons["Stop environment"].firstMatch.tap()
        sleep(2)
        shot("stopping")
    }

    func testRegistries() {
        start("-open", "\(web)/packages")
        holds("sky-math").tap()
        XCTAssert(app.staticTexts["@hoshi/sky-math"].waitForExistence(timeout: 6))
        shot("package")
        back()
        start("-open", "\(web)/container_registry/1")
        see("3.1.1")
        let row = app.cells.containing(NSPredicate(format: "label CONTAINS '3.1.1'")).firstMatch
        row.swipeLeft()
        shot("tag")
        app.buttons["Delete"].firstMatch.tap()
        sleep(1)
        shot("ask")
        app.buttons["Delete"].firstMatch.tap()
        gone("3.1.1")
        shot("left")
    }
}
