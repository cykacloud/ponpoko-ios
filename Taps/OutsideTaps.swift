import XCTest

/// What stands outside the app: widgets on the home screen, a link into the app, the lock screen.
final class OutsideTaps: Taps {
    let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    /// Puts the app's widget on the home screen as a person does: `page` counts the pictures in the system's gallery.
    private func add(_ page: Int, _ name: String) {
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76)).press(forDuration: 2)
        let edit = home.buttons["Edit"].firstMatch
        if edit.waitForExistence(timeout: 4) { edit.tap() }
        home.buttons["Add Widget"].firstMatch.tap()
        let search = home.searchFields.firstMatch
        XCTAssert(search.waitForExistence(timeout: 6))
        search.tap()
        search.typeText("Ponpoko")
        let row = home.cells.matching(NSPredicate(format: "label CONTAINS 'Ponpoko'")).firstMatch
        if row.waitForExistence(timeout: 4) { row.tap() } else { home.staticTexts["Ponpoko"].firstMatch.tap() }
        sleep(2)
        for _ in 0..<page { home.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).press(forDuration: 0.05, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))); usleep(700_000) }
        shot("gallery-\(name)", of: home)
        home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).element(boundBy: 0).tap()
        sleep(2)
        let done = home.buttons["Done"].firstMatch
        if done.waitForExistence(timeout: 3) { done.tap() }
        sleep(1)
    }

    func testWidget() {
        start()
        see("Inbox", .button)
        // what widgets show of the demo is written when the app is left
        XCUIDevice.shared.press(.home)
        sleep(2)
        add(1, "inbox")
        add(3, "run")
        sleep(3)
        shot("home", of: home)
    }
}
