import XCTest

/// The merge train, letters to the project, and what stands between a change and the place where it works.
final class TrainTaps: Taps {
    private let sky = "https://gitlab.example/hoshi/planetarium/-", orbits = "https://gitlab.example/hoshi/ephemeris/-", site = "https://gitlab.example/hoshi/website/-"
    private func holds(_ words: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
    private func has(_ words: String, _ line: UInt = #line) { if !holds(words).waitForExistence(timeout: 6) { shot("missing"); XCTFail("“\(words)” isn't on the screen", line: line) } }
    /// The last of the same buttons: the one in the question, and not the one that asked it.
    private func sure(_ words: String) { sleep(1); app.buttons.matching(NSPredicate(format: "label == %@", words)).allElementsBoundByIndex.last(where: \.isHittable)?.tap() }

    func testTrain() {
        start("-open", orbits + "/merge_requests/78")
        has("3 in the merge train"); tap("Add to merge train")
        if app.navigationBars["Merge"].waitForExistence(timeout: 2) { shot("asks"); sure("Add to merge train") }
        has("Number 4 in the merge train"); shot("boarded")
        tap("3 ahead in the train"); see("Merge train", .any); has("Say when a comet"); shot("train")
        back()
        tap("Remove from train"); shot("leaving"); sure("Remove from train")
        see("Add to merge train", .button); shot("left")
    }

    func testLetter() {
        start("-open", site + "/issues/service_desk")
        has("Write to"); holds("The map is mirrored").tap()
        see("By email"); app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Comment'")).allElementsBoundByIndex.last(where: \.isHittable)?.tap()
        sleep(1); shot("answer"); has("Will be emailed to amara@school.example")
        tap("Internal note"); has("Only members of the project"); shot("inside")
        app.typeText("The mirror is in the shader"); tap("Send")
        has("The mirror is in the shader"); shot("sent")
    }

    func testChangelog() {
        start("-open", sky + "/releases")
        tap("New release"); sleep(1)
        app.textFields["v1.0.0"].tap(); app.typeText("v3.3.0")
        tap("Build from changelog"); sleep(2); shot("built")
        has("Added")
    }

    func testFreeze() {
        start("-open", sky + "/settings/ci_cd#js-deploy-freeze-settings")
        see("Deploy freezes", .any); tap("New freeze"); sleep(1); shot("new")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Create', 'Save'}")).firstMatch.tap(); sleep(1); shot("made")
        start("-open", orbits + "/environments")
        has("Deploys are frozen until"); holds("Deploys are frozen until").tap(); has("On until"); shot("holds")
    }

    func testPlaces() {
        start("-open", sky + "/settings/ci_cd#js-protected-environments-settings")
        holds("Approve: ").tap(); sleep(1); shot("place")
        back()
        tap("Protect environment"); sleep(1); shot("new")
    }

    func testMirrors() {
        start("-open", sky + "/settings/repository#js-push-remote-settings")
        has("Authentication failed"); app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Update now'")).allElementsBoundByIndex.last(where: \.isHittable)?.tap()
        has("Updating"); shot("going")
        tap("New mirror"); sleep(1); shot("new")
    }

    func testErrors() {
        start("-open", sky + "/error_tracking")
        tap("Frequent"); sleep(1); shot("often")
        holds("Index out of range").tap(); has("Last 24 hours"); shot("error")
        reach(holds("Stack trace")); shot("way")
        tap("More"); tap("Create issue"); sleep(1); shot("issue")
        app.navigationBars.buttons["Create"].firstMatch.tap(); sleep(2); shot("made")
        has("Index out of range")
    }
}
