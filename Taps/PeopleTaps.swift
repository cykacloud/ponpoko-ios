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

    /// Put off until tomorrow, found among those that wait for their time, and brought back.
    func testLater() {
        start("-section", "inbox")
        let words = NSPredicate(format: "label CONTAINS 'The compass drifts'"), row = app.cells.containing(words).firstMatch
        XCTAssert(row.waitForExistence(timeout: 6))
        row.swipeLeft(); tap("Later"); sleep(1); shot("when")
        tap("Tomorrow morning"); sleep(1); shot("off")
        XCTAssertFalse(row.exists)
        tap("More"); sleep(1); shot("piles"); tap("Later"); sleep(1); shot("later")
        XCTAssert(row.waitForExistence(timeout: 6))
        row.swipeLeft(); tap("Put back"); sleep(1)
        XCTAssertFalse(row.exists)
        tap("More"); tap("Waiting"); sleep(1); shot("back")
        XCTAssert(row.waitForExistence(timeout: 6))
    }

    /// Only what was pushed after the person's own comments, and a comment on it.
    func testSinceMyReview() {
        start("-open", "\(web)/merge_requests/214/diffs")
        see("4 files"); shot("all")
        tap("Since my review"); gone("4 files"); shot("since")
        XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'What was pushed after your last word here'")).firstMatch.exists)
        code("tiles").tap(); sleep(1); shot("line")
        app.typeText("Good")
        tap("Send"); sleep(1); shot("said")
        XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Good'")).firstMatch.exists)
        // what was new stays there to be read on
        gone("4 files")
    }

    /// Without a connection a review is written and sent all the same, and waits in the post.
    func testReviewOffline() {
        start("-offline", "-open", "\(web)/merge_requests/214")
        reach(find("Changes", .button)); tap("Changes"); sleep(1)
        tap("Finish review"); sleep(1); shot("finish")
        let last = app.descendants(matching: .any).matching(NSPredicate(format: "placeholderValue BEGINSWITH 'Overall comment'")).firstMatch
        last.tap(); last.typeText("Fine by me")
        tap("Send"); sleep(1); shot("sent")
        back(); sleep(1)
        reach(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Fine by me'")).firstMatch); shot("waits")
    }

    /// The template of the project stands in a new merge request before anything is written.
    func testTemplate() {
        start("-open", "\(web)/merge_requests")
        tap("New merge request")
        tap("From"); sleep(1); shot("branches"); tap("iss-pass"); sleep(2); shot("form")
        XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'What changes'")).firstMatch.waitForExistence(timeout: 5))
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

    /// From the picture to the person's own page and everywhere it leads, in one sheet.
    func testAccount() {
        start()
        tap("Profile")
        tap("Public profile")
        see("@sora", .staticText)
        shot("page")
        back()
        tap("Add an account")
        see("GitLab.com")
        // there are two sheets with a bar each now, and the upper one is meant
        func upper(_ button: String) { app.buttons.matching(NSPredicate(format: "label == %@ OR identifier == %@", button, button)).allElementsBoundByIndex.last(where: \.isHittable)?.tap() }
        tap("My own GitLab")
        shot("address")
        upper("BackButton")
        tap("GitLab.com")
        shot("cloud")
        upper("BackButton")
        see("My own GitLab")
        upper("Close")
        gone("GitLab.com")
        tap("Settings")
        see("Language, English")
        shot("settings")
    }

    /// The token's own page, and a longer life for it.
    func testAccess() {
        start("-section", "profile")
        tap("Access")
        see("What it may do")
        shot("access")
        tap("Extend")
        shot("asks")
        app.buttons.matching(NSPredicate(format: "label == 'Extend'")).allElementsBoundByIndex.first { $0.isHittable && $0.frame.minX > 60 }?.tap()
        // it was to end soon
        let day = Date.now.addingTimeInterval(90 * 86400).formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US")))
        let ends = app.staticTexts.matching(NSPredicate(format: "label == %@", day))
        XCTAssert(ends.firstMatch.waitForExistence(timeout: 5))
        shot("extended")
    }
}
