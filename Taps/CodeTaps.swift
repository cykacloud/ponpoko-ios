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
}
