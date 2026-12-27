import XCTest

/// What stands outside the app: widgets on the home screen, a link into the app, the lock screen.
final class OutsideTaps: Taps {
    let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    /// The app's icon and its widgets go by the same name; only the size tells them apart.
    private func named(widgets: Bool) -> [XCUIElement] {
        home.icons.matching(identifier: "Ponpoko").allElementsBoundByIndex.filter { $0.isHittable && ($0.frame.width > 120) == widgets }
    }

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
        XCTAssertEqual(named(widgets: true).count, 2)
    }

    /// A followed pipeline: the card in the Island and on the lock screen.
    func testFollow() {
        start("-open", "https://gitlab.example/hoshi/ephemeris/-/pipelines/9076")
        tap("Follow")
        let allow = home.buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 4) { allow.tap() }
        see("Stop following")
        shot("followed")
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("island", of: home)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).press(forDuration: 1.2)
        sleep(1)
        shot("island-open", of: home)
        app.activate()
        tap("Stop following")
        see("Follow")
    }

    /// The list on a long press of the icon leads into the app.
    func testIcon() {
        start()
        see("Inbox", .button)
        XCUIDevice.shared.press(.home)
        sleep(2)
        guard let icon = named(widgets: false).first else { return XCTFail("no icon on the first page") }
        icon.press(forDuration: 1.3)
        shot("menu", of: home)
        home.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New issue'")).firstMatch.tap()
        see("Project")
        shot("new")
    }

    /// A picture out of Photos becomes an issue.
    func testShare() {
        start()
        see("Inbox", .button)
        XCUIDevice.shared.press(.home)
        sleep(2)
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        photos.launch()
        for word in ["Continue", "Not Now"] { let b = photos.buttons[word].firstMatch; if b.waitForExistence(timeout: 2) { b.tap() } }
        XCTAssert(photos.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'")).firstMatch.waitForExistence(timeout: 6))
        photos.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap()
        photos.buttons["Share"].firstMatch.tap()
        sleep(2)
        shot("sheet", of: photos)
        let mine = photos.cells.matching(NSPredicate(format: "label CONTAINS 'Ponpoko'")).firstMatch
        if mine.waitForExistence(timeout: 4) { mine.tap() } else { photos.buttons["Ponpoko"].firstMatch.tap() }
        sleep(3)
        shot("form", of: photos)
    }

    /// To-dos that came while nobody looked: a banner, its buttons, and the way to what it is about.
    func testNews() {
        start("-news")
        see("Inbox", .button)
        XCUIDevice.shared.press(.home)
        let allow = home.buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 2) { allow.tap() }
        let banner = home.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'NotificationShortLookView'")).firstMatch
        XCTAssert(banner.waitForExistence(timeout: 14))
        shot("banner", of: home)
        banner.press(forDuration: 1.2)
        sleep(1)
        shot("buttons", of: home)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        let opened = app.wait(for: .runningForeground, timeout: 8)
        sleep(2)
        shot("there", of: home)
        XCTAssert(opened)
    }
}

/// What the system itself knows about the app.
final class SystemTaps: Taps {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    /// The app's own shortcuts stand in Shortcuts without anybody adding them, and answer there.
    func testShortcuts() {
        start()
        see("Inbox", .button)
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        shortcuts.launch()
        for word in ["Continue", "Not Now"] { let b = shortcuts.buttons[word].firstMatch; if b.waitForExistence(timeout: 2) { b.tap() } }
        sleep(2)
        shot("library", of: shortcuts)
        let mine = shortcuts.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Ponpoko'")).firstMatch
        for _ in 0..<3 where !mine.exists { shortcuts.swipeUp() }
        XCTAssert(mine.waitForExistence(timeout: 4))
        mine.tap()
        sleep(2)
        shot("ours", of: shortcuts)
        // running one takes a signature with a team, which a simulator doesn't have
        XCTAssert(shortcuts.descendants(matching: .any).matching(NSPredicate(format: "label == 'Inbox'")).firstMatch.exists)
    }
}

/// Questions in GLQL: made, shown on the home screen, changed and thrown away.
final class QueryTaps: Taps {
    func testQuery() {
        start("-section", "settings", "-page", "questions")
        see("New query")
        // what a run that failed has left
        while find("Nobody took", .button).exists {
            find("Nobody took", .button).swipeLeft()
            app.buttons["Delete"].firstMatch.tap()
            sleep(1)
        }
        tap("New query")
        tap("Group")
        tap("Hoshi")
        tap("Nobody took")
        app.swipeUp()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Answer'")).firstMatch.waitForExistence(timeout: 8))
        shot("editor")
        tap("Save")
        see("Nobody took")
        app.buttons["BackButton"].firstMatch.tap()
        tap("Close")
        // the heading of its card
        tap("Open Nobody took")
        shot("all")
        tap("More")
        tap("Delete query")
        tap("Delete query")
        gone("Open Nobody took")
        shot("home")
    }
}
