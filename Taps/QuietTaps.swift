import XCTest

/// When the app is silent, and the notification of a broken default branch.
final class QuietTaps: Taps {
    func testQuiet() {
        start("-section", "settings", "-page", "notices", "-news", "-main")
        let banner = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if !app.switches["Notifications"].firstMatch.waitForExistence(timeout: 4) { shot("missing") }
        if banner.alerts.firstMatch.waitForExistence(timeout: 8) { banner.alerts.buttons["Allow"].firstMatch.tap() }
        if app.switches["Notifications"].firstMatch.value as? String == "0" { tap("Notifications", .switch) }
        see("Failures on the default branch")
        shot("kinds")
        // what the last run has chosen is still so
        if app.switches["Quiet hours"].firstMatch.value as? String == "0" { tap("Quiet hours", .switch) }
        app.swipeUp(velocity: .slow)
        see("Always let through")
        shot("hours")
        tap("All weekend", .switch)
        tap("Review requests", .switch)
        for _ in 0..<2 { app.swipeUp(velocity: .slow) }
        shot("passes")
    }
}
