import CryptoKit
import Network
import XCTest

/// A language made by people: chosen from the site, spoken at once, and left again. The site is this test itself.
final class LanguageTaps: Taps {
    private var site: Site?

    override func tearDown() async throws { site?.stop() }

    private func open(_ site: Site, _ arguments: String...) {
        self.site = site
        app.launchEnvironment = ["PONPOKO_TRANSLATE": "http://127.0.0.1:\(site.port)", "PONPOKO_PACK_KEY": site.key.publicKey.rawRepresentation.base64EncodedString()]
        app.launchArguments = ["-demo", "-fresh", "-AppleLanguages", "(en)", "-AppleLocale", "en"] + arguments
        app.launch()
    }

    func testChoose() throws {
        try open(Site(["settings.title": "Налаштування", "settings.language": "Мова", "inbox.title": "Вхідні", "settings.home": "Головний екран"]), "-section", "settings")
        tap("Language")
        shot("list")
        tap("Українська")
        // the screens are made anew in the new language, on the same page, and what it lacks is in English
        see("Мова")
        see("As in the system")
        shot("ukrainian")
        back()
        see("Головний екран")
        see("Appearance")
        app.terminate()
        // the site is gone, and the language stays
        site?.stop()
        app.launchArguments.removeAll { $0 == "-fresh" }
        app.launch()
        tap("Мова")
        shot("silent")
        tap("English")
        see("Language")
    }

    /// As a person gets there, and with the languages of the app itself, so that it goes in a Release build too, where no
    /// argument is heard: the page made anew once was a blank with a yellow sign there and nowhere else.
    func testThere() {
        app.launchArguments = ["-demo", "-fresh", "-AppleLanguages", "(en)", "-AppleLocale", "en"]
        app.launch()
        func press(_ english: String, _ russian: String) {
            let it = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", english, russian)).firstMatch
            XCTAssert(it.waitForExistence(timeout: 6), english)
            bring(it)
            it.tap()
        }
        if app.buttons["Look around first"].waitForExistence(timeout: 2) { app.buttons["Look around first"].tap() }
        press("Profile", "Профиль")
        press("Settings", "Настройки")
        press("Language", "Язык")
        for (lang, title) in [("Русский", "Язык"), ("English", "Language"), ("Русский", "Язык"), ("English", "Language")] {
            tap(lang)
            XCTAssert(app.staticTexts[title].waitForExistence(timeout: 6), title)
            XCTAssert(find(lang, .button).isSelected)
        }
        shot("there")
        // the way there is as it was: the settings, and the person they were opened from
        back()
        tap("Appearance")
        see("App icon")
        back()
        // on an iPad the settings are a tab, and nothing is under them
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        back()
        see("Accounts")
        shot("person")
        tap("Close")
        tap("Profile")
        see("Accounts")
    }

    func testUnsigned() throws {
        try open(Site(["inbox.title": "Вхідні"], lies: true), "-section", "settings", "-page", "language")
        tap("Українська")
        see("This language isn’t signed by the translation site, so it wasn’t taken.")
        XCTAssertFalse(find("Українська", .button).isSelected)
        shot("unsigned")
    }
}

/// Two addresses of translate.cyka.cloud, with a key of its own.
private final class Site: @unchecked Sendable {
    let key = Curve25519.Signing.PrivateKey()
    private(set) var port: UInt16 = 0
    private let listener: NWListener
    private let answers: [String: Data]

    init(_ texts: [String: String], lies: Bool = false) throws {
        let body = try JSONSerialization.data(withJSONObject: ["project": "ponpoko", "lang": "uk", "version": 3, "made": "2026-12-31T00:00:00Z", "credits": ["Леся"], "texts": texts] as [String: Any])
        let sign = try (lies ? Curve25519.Signing.PrivateKey() : key).signature(for: body)
        answers = try [
            "/packs/ponpoko/index.json": JSONSerialization.data(withJSONObject: ["project": "ponpoko", "languages": [["lang": "uk", "version": 3, "texts": 1200, "of": 2000] as [String: Any]]] as [String: Any]),
            "/packs/ponpoko/uk.json": JSONSerialization.data(withJSONObject: ["pack": body.base64EncodedString(), "sign": sign.base64EncodedString()]),
        ]
        listener = try NWListener(using: .tcp, on: .any)
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { if case .ready = $0 { ready.signal() } }
        listener.newConnectionHandler = { [answers] connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, _, _ in
                let path = String(decoding: data ?? Data(), as: UTF8.self).split(separator: " ").dropFirst().first.map(String.init) ?? ""
                let body = answers[path], head = "HTTP/1.1 \(body == nil ? "404 Not Found" : "200 OK")\r\nContent-Type: application/json\r\nContent-Length: \(body?.count ?? 0)\r\nConnection: close\r\n\r\n"
                connection.send(content: Data(head.utf8) + (body ?? Data()), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        listener.start(queue: .global())
        guard ready.wait(timeout: .now() + 5) == .success, let port = listener.port?.rawValue else { throw CocoaError(.fileReadUnknown) }
        self.port = port
    }

    func stop() { listener.cancel() }
}
