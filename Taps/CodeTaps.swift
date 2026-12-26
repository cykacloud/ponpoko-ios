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
        see("Changes")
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
}
