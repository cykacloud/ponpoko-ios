import XCTest

/// What a person has for themselves: a status, keys, addresses, and a list of what they did.
final class OwnTaps: Taps {
    private func has(_ words: String, _ seconds: TimeInterval = 6, line: UInt = #line) { if !app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.waitForExistence(timeout: seconds) { shot("missing"); XCTFail("“\(words)” isn't on the screen", line: line) } }

    func testStatus() {
        start("-section", "profile")
        has("Watching the Geminids")
        shot("profile")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Watching the Geminids")).firstMatch.tap()
        see("Status")
        shot("sheet")
        tap("Busy", .switch)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Clear after")).firstMatch.tap()
        shot("spans")
        app.buttons["8 hours"].firstMatch.tap()
        tap("Save")
        has("Until")
        shot("busy")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Watching the Geminids")).firstMatch.tap()
        tap("Clear status")
        see("Set a status")
        shot("none")
    }

    func testKeys() {
        start("-open", "https://gitlab.example/-/user_settings/ssh_keys")
        see("SSH keys")
        has("SHA256")
        shot("keys")
        app.navigationBars.buttons.allElementsBoundByIndex.last?.tap()
        let field = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
        field.tap(); field.typeText("ssh-ed25519 hello")
        has("doesn't look like")
        shot("wrong")
    }

    func testMails() {
        start("-open", "https://gitlab.example/-/profile/emails")
        see("Emails")
        has("sora@observatory.example")
        shot("mails")
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", "lindqvist@sky.example")).firstMatch.swipeLeft()
        tap("Delete")
        has("Commits with this address")
        shot("asks")
    }

    func testGPG() {
        start("-open", "https://gitlab.example/-/user_settings/gpg_keys")
        has("Sora Lindqvist")
        shot("gpg")
    }

    func testDigest() {
        start("-section", "profile")
        tap("What I did")
        sleep(2)
        shot("today")
        tap("7 days")
        has("Merged")
        shot("week")
        app.swipeUp()
        shot("week-more")
        tap("Copy")
        shot("copy")
        tap("Copy as Markdown")
        // the word "Copied" is gone in two seconds, and a busy machine looks for it later than that
        gone("Copy as Markdown")
    }

    /// Somebody else's status on their page.
    func testTheirs() {
        start("-open", "https://gitlab.example/users/mika")
        has("Back on Monday")
        shot("mika")
    }
}

/// Whose word is missing, by CODEOWNERS.
final class OwnersTaps: Taps {
    func testOwners() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests/214")
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Code owners")).firstMatch
        XCTAssert(row.waitForExistence(timeout: 15))
        shot("card")
        reach(row).tap()
        see("Sky", within: 6)
        shot("owners")
        app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH %@", "files")).firstMatch.tap()
        sleep(1)
        shot("files")
        back()
        tap("Approve")
        sleep(2)
        shot("approved")
        reach(row).tap()
        sleep(1)
        shot("after")
    }
}
