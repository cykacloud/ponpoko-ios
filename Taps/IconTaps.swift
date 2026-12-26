import XCTest

final class IconTaps: Taps {
    /// The built app has icons only as layers, see tools/slim_car.m: the Home Screen has to draw them all the same.
    func testIcons() {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        start("-section", "settings", "-page", "appearance")
        for name in ["Ember", "Paper", "Sunset"] {
            tap(name)
            let ok = home.alerts.buttons.firstMatch
            if ok.waitForExistence(timeout: 5) { ok.tap() }
            XCUIDevice.shared.press(.home)
            _ = home.wait(for: .runningForeground, timeout: 5)
            if !home.icons["Ponpoko"].firstMatch.isHittable { home.swipeLeft() }
            XCTAssertTrue(home.icons["Ponpoko"].firstMatch.waitForExistence(timeout: 5))
            shot(name, of: home)
            app.activate()
        }
    }
}
