import XCTest

/// A document with everything a text may hold, and files that are more than their text.
final class ReaderTaps: Taps {
    private let blob = "https://gitlab.example/hoshi/planetarium/-/blob/main/"

    func testGuide() {
        start("-open", blob + "docs/guide.md")
        see("Contents", .button); shot("guide")
        // a footnote opens over the text
        app.links["1"].firstMatch.tap(); see("Footnote 1", .any); shot("note")
        tap("Close")
        // the contents lead to a heading
        tap("How a picture is made"); sleep(1); shot("lower")
        XCTAssertTrue(app.staticTexts["How a picture is made"].firstMatch.isHittable)
        see("Diagram", .button)
        app.links["How bright is a star"].firstMatch.tap(); sleep(1); shot("middle")
        XCTAssertTrue(app.staticTexts["Magnitude"].firstMatch.isHittable)
    }

    func testFilms() {
        start("-open", blob + "docs/night.mp4")
        tap("Video"); sleep(3); shot("film")
        XCTAssertFalse(app.buttons["Video"].exists)
        start("-open", blob + "docs/chime.m4a")
        tap("Play"); see("Pause", .button); shot("sound")
        start("-open", blob + "docs/tour.webp")
        tap("Pause"); see("Play", .button)
    }

    func testPicturesInAChange() {
        start("-open", "https://gitlab.example/hoshi/planetarium/-/merge_requests/214/diffs")
        tap("5 files"); tap("cover.webp")
        see("Side by side", .button); shot("beside")
        tap("Swipe")
        let curtain = see("Swipe", .other, within: 2)
        curtain.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: curtain.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))); shot("curtain")
        tap("Overlay"); shot("through")
    }

    /// A finger held on the search tab opens the palette, and a tap still opens the search.
    func testHeldSearch() {
        start()
        let tab = see("Search", .button)
        tab.press(forDuration: 1); see("Commands", .any); shot("palette")
        // beside the palette is the way out of it
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.09)).tap(); gone("Commands")
        tap("Search"); see("Recent")
    }

    func testDevices() {
        start("-section", "settings", "-page", "storage", "-cloud", "here")
        let it = see("Sync with iCloud", .switch), was = it.value as? String
        tap("Sync with iCloud", .switch); sleep(1); shot("devices")
        XCTAssertNotEqual(it.value as? String, was)
    }

    func testFiles() {
        start("-open", blob + "data/stars.csv")
        see("magnitude", .button); tap("name"); tap("name"); shot("sorted")
        XCTAssertTrue(app.staticTexts["Vega"].exists || app.descendants(matching: .any)["Vega, Lyra, 0.03, 25.0, white"].exists)
        tap("More"); tap("Show source"); sleep(1); shot("source")
        start("-open", blob + "notebooks/phases.ipynb")
        see("Phases of the Moon", .any); app.swipeUp(); sleep(1); shot("notebook")
        start("-open", blob + "docs/logo.svg")
        sleep(2); shot("drawing")
    }
}
