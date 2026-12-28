import XCTest

/// Asks the system what it finds wrong with every screen for somebody who doesn't see it well, or at all:
/// `scripts/audit.sh` names the screens and gathers what is said.
final class Audit: Taps {
    func testScreens() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let screens = environment["SCREENS"], let folder = environment["SHOTS"] else { throw XCTSkip("scripts/audit.sh runs it") }
        // contrast is slow, and it is asked about apart: WITH=contrast
        let types: XCUIAccessibilityAuditType = environment["WITH"] == "contrast" ? .contrast : [.elementDetection, .hitRegion, .sufficientElementDescription, .textClipped, .trait]
        let file = URL(filePath: folder).appending(path: "audit.txt")
        var said = ""
        for screen in screens.split(separator: "\n") {
            let parts = screen.split(separator: "|", maxSplits: 1).map(String.init)
            app.launchArguments = (parts[0] == "welcome" ? [] : ["-demo"]) + ["-AppleLanguages", "(en)", "-AppleLocale", "en"] + (parts.count > 1 ? parts[1].split(separator: " ").map(String.init) : [])
            app.launch()
            sleep(2)
            var count = 0
            do {
                try app.performAccessibilityAudit(for: types) { issue in
                    count += 1
                    let who = issue.element.map { "\($0.elementType.rawValue) “\($0.label.prefix(70))” \(Int($0.frame.minX)),\(Int($0.frame.minY)) \(Int($0.frame.width))×\(Int($0.frame.height))" } ?? issue.detailedDescription.replacingOccurrences(of: "\n", with: " ")
                    said += "\(parts[0]) | \(issue.compactDescription) | \(who)\n"
                    return true
                }
            } catch { said += "\(parts[0]) | not finished: \(error.localizedDescription)\n" }
            said += "\(parts[0]) = \(count)\n"
            try? said.write(to: file, atomically: true, encoding: .utf8)
        }
    }
}
