import XCTest

/// Reviews, issues, the inbox and the settings.
final class PeopleTaps: Taps {
    private let web = "https://gitlab.example/hoshi/planetarium/-"

    func testReview() {
        start("-open", "\(web)/merge_requests/214")
        tap("React")
        shot("emoji")
        app.buttons["tada"].firstMatch.exists ? app.buttons["tada"].firstMatch.tap() : app.swipeDown()
        tap("Comment")
        app.textViews.firstMatch.tap()
        app.textViews.firstMatch.typeText("Looks good")
        shot("comment")
        tap("Send")
        see("Looks good", .any)
        shot("said")
        tap("Approve")
        see("Unapprove")
        shot("approved")
        for _ in 0..<8 where !find("Merge", .button).isHittable { app.swipeDown(velocity: .fast) }
        tap("Merge")
        shot("merge")
    }

    func testChanges() {
        start("-open", "\(web)/merge_requests/214/diffs")
        shot("files")
        tap("Viewed", .any)
        shot("viewed")
        tap("Finish review")
        shot("finish")
    }

    func testIssue() {
        start("-open", "\(web)/issues")
        tap("New issue")
        app.typeText("The moon is upside down")
        shot("form")
        tap("Create")
        see("Close")
        shot("made")
        start("-open", "\(web)/issues/31")
        tap("Close")
        tap("Reopen")
        shot("reopened")
        tap("More")
        shot("menu")
    }

    func testInbox() {
        start("-section", "inbox")
        let first = app.cells.element(boundBy: 0)
        XCTAssert(first.waitForExistence(timeout: 5))
        let count = app.cells.count
        first.swipeRight()
        shot("swiped")
        if find("Mark as done", .button).isHittable { find("Mark as done", .button).tap() }
        sleep(1)
        shot("done")
        XCTAssertLessThan(app.cells.count, count)
        app.cells.element(boundBy: 0).tap()
        shot("opened")
        back()
        see("Inbox", .any)
    }

    func testSettings() {
        start("-section", "settings")
        for page in ["Appearance", "Home screen", "Tabs", "Code", "Swipes", "Storage", "What's new", "About Ponpoko"] {
            tap(page)
            shot(page.lowercased().replacingOccurrences(of: " ", with: "-"))
            back()
        }
    }

    func testTabs() {
        start()
        for tab in ["Inbox", "Merges", "Projects", "Search", "Home"] where app.tabBars.buttons[tab].exists {
            app.tabBars.buttons[tab].tap()
            shot(tab.lowercased())
        }
        for card in ["Issues", "Pipelines", "Activity"] where find(card).exists { tap(card); shot(card.lowercased()); back() }
    }

    func testSearch() {
        start("-section", "search")
        let field = app.searchFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("sky\n")
        sleep(1)
        shot("found")
    }

    func testWelcome() {
        app.launchArguments = ["-fresh", "-AppleLanguages", "(en)", "-AppleLocale", "en"]
        app.launch()
        tap("My own GitLab")
        app.textFields.firstMatch.typeText("http://git.example.org")
        tap("Next")
        shot("insecure")
        back()
        tap("Sign in to gitlab.com")
        shot("cloud")
        back()
        tap("Look around first")
        see("My merge requests", .any)
        shot("home")
    }

    /// The way from the settings to a person's page and on, and adding an account: everything in the settings' own sheet.
    func testAccountInSettings() {
        start()
        tap("Settings")
        tap("Sora Lindqvist, Made-up data")
        shot("account")
        tap("Profile")
        see("@sora", .staticText)
        shot("profile")
        back()
        tap("Add an account")
        see("GitLab.com")
        shot("add")
        tap("My own GitLab")
        shot("address")
        back()
        tap("GitLab.com")
        shot("cloud")
        back()
        tap("Close")
        gone("GitLab.com")
        back()
        see("Language, English")
        shot("settings")
    }
}
