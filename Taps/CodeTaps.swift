import XCTest

/// Reading, editing and committing.
final class CodeTaps: Taps {
    private let web = "https://gitlab.example/hoshi/planetarium/-"

    func testEditAndCommit() {
        start("-open", "\(web)/blob/main/Sources/Sky/SkyRenderer.swift")
        tap("Edit")
        let editor = app.textViews.firstMatch
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.tap()
        editor.typeText("// hello\n")
        shot("typed")
        tap("Undo"); tap("Redo")
        tap("Done")
        shot("edited")
        back()
        shot("folder")
        tap("1 change")
        shot("sheet")
        let message = app.textFields["Message"].exists ? app.textFields["Message"] : app.textViews["Message"]
        message.tap()
        message.typeText("Say hello")
        shot("message")
        tap("Commit to main")
        gone("1 change")
        shot("committed")
    }

    func testNewFileAndBranch() {
        start("-open", "\(web)/tree/main")
        tap("More"); tap("New file")
        shot("asks")
        app.textFields.firstMatch.typeText("notes/today.md")
        tap("Done")
        shot("new-file")
        app.textViews.firstMatch.tap()
        app.textViews.firstMatch.typeText("# Today\n")
        tap("Done")
        shot("made")
    }

    func testCommitWithRequest() {
        start("-changed", "-sheet", "changes")
        tap("New branch", .switch)
        shot("branch")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Commit to'")).firstMatch.tap()
        // the branch on the server isn't what these changes were made from: nothing goes out before that is settled
        see("Conflicts", .any)
        let mine = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Yours' AND selected == NO"))
        XCTAssert(mine.firstMatch.waitForExistence(timeout: 5))
        for _ in 0..<6 where mine.count > 0 { if !mine.firstMatch.isHittable { app.swipeUp(velocity: .slow) } else { mine.firstMatch.tap() } }
        shot("mine")
        if find("Delete it", .button).exists { tap("Delete it") }
        shot("settled")
        // the way back is called Commit too, after the page it leads to
        app.buttons.matching(NSPredicate(format: "label == 'Commit' AND identifier != 'BackButton'")).allElementsBoundByIndex.last { $0.isHittable && $0.frame.minY > 400 }?.tap()
        see("Commits")
        shot("made")
    }

    /// Every row opens wherever it is pressed: something unseen under the search field once lay over the first one.
    func testFolders() {
        start("-open", "\(web)/tree/main")
        for height in [0.15, 0.5, 0.85] {
            find("Sources", .button).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: height)).tap()
            see("Sky", .button)
            back()
            see("README.md", .button)
        }
        app.searchFields.firstMatch.tap()
        app.typeText("renderer")
        gone("README.md")
        tap("Repository")
        see("SkyRenderer.swift", .button)
        shot("found")
        tap("This folder")
        gone("SkyRenderer.swift")
    }

    /// A project taken along reads without the server: its files, an issue with its talk, a merge request with its changes.
    func testTakenAlong() {
        start("-fresh", "-open", "https://gitlab.example/hoshi/planetarium")
        see("Files")
        tap("More"); sleep(1); shot("menu"); tap("Take offline")
        // it is said for two seconds, and a busy computer may look away for that long
        _ = find("Ready to read offline").waitForExistence(timeout: 25)
        tap("More"); shot("taken"); tap("Show the offline copy"); sleep(1); shot("copy")
        app.terminate()
        start("-cut", "-offline", "-section", "settings", "-page", "storage")
        tap("planetarium"); sleep(1)
        tap("Files")
        see("README.md", .button); shot("files")
        back()
        reach(app.buttons.matching(NSPredicate(format: "label CONTAINS '#31'")).firstMatch).tap()
        sleep(1); shot("issue")
        XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Showing what was here'")).firstMatch.exists)
        back()
        reach(app.buttons.matching(NSPredicate(format: "label CONTAINS '!214'")).firstMatch).tap()
        sleep(1); shot("request")
        reach(find("Changes", .button)); tap("Changes"); sleep(1); shot("changes")
        _ = code("tiles")
        back(); back()
        tap("More"); tap("Remove the offline copy")
        see("This project hasn’t been taken offline.")
        app.terminate()
        // a card that has nothing to show says so, and doesn't pretend to be loading
        start("-cut", "-offline", "-fresh")
        see("Activity"); sleep(1); shot("home")
        see("The server doesn't answer. Check the internet or the VPN.")
    }

    func testBranches() {
        start("-open", "\(web)/branches")
        see("main", .any)
        shot("branches")
        tap("New branch")
        app.textFields.firstMatch.tap()
        app.textFields.firstMatch.typeText("try-something")
        shot("name")
        tap("Done")
        see("try-something")
        shot("made")
    }

    func testConflicts() {
        start("-open", "https://gitlab.example/hoshi/website/-/merge_requests/41")
        tap("Resolve conflicts")
        shot("conflicts")
    }

    /// One line written anew from the changes of a merge request.
    func testLine() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests/214/diffs")
        code("private var limit: Float = 6.5").tap()
        shot("line")
        tap("Edit line")
        see("Message")
        shot("fix")
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        app.typeText(" // the naked eye")
        shot("typed")
        tap("Commit")
        _ = code("6.5 // the naked eye")
        sleep(1)
        shot("done")
    }

    /// The server's word on a configuration that is being written, and the way to the line that is wrong.
    func testConfiguration() {
        start("-open", "\(web)/blob/main/.gitlab-ci.yml")
        tap("More"); tap("Check the configuration")
        see("The configuration is valid")
        shot("valid")
        tap("test")
        tap("As a push to the branch", .switch)
        tap("Close")
        tap("Edit")
        let editor = app.textViews.firstMatch
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.tap()
        editor.typeText("\n\tlint")
        tap("More"); tap("Check the configuration")
        see("The configuration has mistakes")
        shot("broken")
    }

    /// Why a job fails that used to pass.
    func testSinceItPassed() {
        start("-open", "\(web)/jobs/612")
        tap("Since it last passed")
        see("New in the log")
        shot("since")
        app.swipeUp()
        sleep(1)
        shot("since-lower")
        app.swipeDown()
        _ = code("Expectation failed")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Expectation failed'")).firstMatch.tap()
        see("First error")
        sleep(1)
        shot("line")
    }

    /// A file through its versions, and one of them brought back.
    func testTimeMachine() {
        start("-open", "\(web)/blob/main/Sources/Sky/SkyRenderer.swift")
        tap("More"); tap("Time machine")
        see("one buffer for all the stars")
        sleep(1)
        shot("now")
        tap("Older version")
        see("take the stars from the catalog")
        _ = code("for star in stars")
        sleep(1)
        shot("before")
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0)
        see("a window with a night sky")
        sleep(1)
        shot("first")
        tap("Newer version")
        see("draw the brightest stars")
        sleep(1)
        shot("second")
        tap("More"); tap("Bring this version back")
        see("1 change")
        sleep(1)
        shot("back")
    }

    /// Lines put away under the one above them: by the arrow beside a number, by the dots, from the menu, and back by
    /// writing where they are.
    func testFold() {
        start("-open", "\(web)/blob/main/Sources/Sky/SkyRenderer.swift")
        let arrow = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'fold '")).firstMatch
        XCTAssert(arrow.waitForExistence(timeout: 8))
        sleep(1)
        shot("open")
        arrow.tap()
        let folded = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'unfold '")).firstMatch
        XCTAssert(folded.waitForExistence(timeout: 3))
        shot("folded")
        folded.tap()
        XCTAssert(folded.waitForNonExistence(timeout: 3))
        tap("More")
        shot("menu")
        tap("Fold everything")
        sleep(1)
        shot("all")
        XCTAssert(folded.exists)
        tap("Edit")
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        shot("editing")
        // what is written elsewhere opens nothing
        app.typeText("// ")
        sleep(1)
        shot("typed")
        XCTAssert(folded.exists)
        folded.tap()
        sleep(1)
        shot("opened")
        tap("More")
        tap("Unfold everything")
        sleep(1)
        XCTAssertFalse(folded.exists)
        shot("whole")
    }
}
