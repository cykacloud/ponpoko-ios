import XCTest

/// A repository in the system's Files: put there from the project's menu, read there, taken out again.
final class FilesTaps: Taps {
    func testFiles() {
        start("-open", "https://gitlab.example/hoshi/planetarium")
        // left there by a run that was cut short
        tap("More"); if find("Remove from Files", .button).waitForExistence(timeout: 2) { tap("Remove from Files"); sleep(1); tap("More") }
        tap("Show in Files"); shot("shown")
        // the word about it goes by itself, and the menu remembers
        sleep(1); tap("More"); see("Remove from Files", .button)
        let files = XCUIApplication(bundleIdentifier: "com.apple.DocumentsApp")
        files.launch()
        func named(_ words: String) -> XCUIElement { files.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).allElementsBoundByIndex.last(where: \.isHittable) ?? files.staticTexts[words].firstMatch }
        func go(_ words: String) {
            for _ in 0..<10 where !named(words).exists { sleep(1) }
            if !named(words).exists { shot("missing", of: files); XCTFail("“\(words)” isn't in Files") }
            named(words).tap(); sleep(2)
        }
        if files.tabBars.buttons["Browse"].waitForExistence(timeout: 5) { files.tabBars.buttons["Browse"].tap(); sleep(1); if !named("sora").exists { files.tabBars.buttons["Browse"].tap(); sleep(1) } }
        shot("places", of: files)
        go("Ponpoko"); sleep(3); shot("projects", of: files)
        // the system asks once whether the app may be there at all
        for words in ["Enable", "Turn On", "Allow", "Continue"] where files.buttons[words].firstMatch.exists { files.buttons[words].firstMatch.tap(); sleep(3); shot("allowed", of: files) }
        // further the simulator can't go: it has no right to make such folders on the disk of a Mac. FoldersTests go there
        start("-section", "settings", "-page", "outside")
        reach(find("Open Files", .button)); shot("settings")
        start("-open", "https://gitlab.example/hoshi/planetarium")
        tap("More"); tap("Remove from Files"); sleep(1); tap("More"); see("Show in Files", .button)
    }
}
