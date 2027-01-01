import Demo
import Design
import GitLabAPI
import Markup
import SwiftUI
import Texts
import WebKit

/// Sets formulas and diagrams in a browser engine nobody sees, and gives back pictures of them. The engine comes with the
/// system, and what draws Mermaid comes from the person's own GitLab: the app carries neither.
@MainActor
final class Press: NSObject, WKNavigationDelegate {
    static let shared = Press()

    struct Print { var image: UIImage; /// How far under the line of the letters it goes.
        var depth: CGFloat }
    enum Trouble: Error { case unknown, closed, broken }

    private let kept = NSCache<NSString, Box>()
    private final class Box { let print: Print; init(_ p: Print) { print = p } }
    private var last: Task<Void, Never>?
    private var plain: WKWebView?
    private var arrived: CheckedContinuation<Bool, Never>?
    /// The page a GitLab draws its diagrams on; its name has changed with versions.
    private var pages: [URL: String] = [:]
    private static let names = ["mermaid_v12", "mermaid_v11", "mermaid"]
    /// The page the last diagram was drawn on: Mermaid is heavy to fetch, and the next diagram is likely in the same text.
    private var open: (key: String, web: WKWebView, name: String)?
    private var rest: Task<Void, Never>?

    /// A formula as tall as letters of `size`, in black: a template takes the colour of the text around.
    func formula(_ tex: String, display: Bool, size: CGFloat) async throws -> Print {
        let key = "\(display) \(size) \(tex)"
        if let done = kept.object(forKey: key as NSString) { return done.print }
        guard let xml = Formula.mathML(tex, display: display) else { throw Trouble.unknown }
        return try await inTurn {
            if let done = self.kept.object(forKey: key as NSString) { return done.print }
            let web = await self.page()
            let html = "<span id=b style=\"font-size:\(size)px\">\(xml)</span><i id=z></i>"
            let print = try await Self.take(web, "document.body.innerHTML = html; const b = document.getElementById('b').getBoundingClientRect(), z = document.getElementById('z').getBoundingClientRect(); return [document.querySelector('math').getBoundingClientRect().right, b.height, b.bottom - z.bottom]", ["html": html], template: true)
            self.kept.setObject(Box(print), forKey: key as NSString)
            return print
        }
    }

    /// A Mermaid diagram, drawn by the page GitLab has for them. Nobody has to sign in for it, so it is asked for without the token.
    func diagram(_ source: String, dark: Bool, on instance: Instance, drawn: String?) async throws -> Print {
        let key = "\(instance.url) \(dark) \(source)"
        if let done = kept.object(forKey: key as NSString) { return done.print }
        return try await inTurn {
            if let done = self.kept.object(forKey: key as NSString) { return done.print }
            let print: Print
            if let drawn {
                print = try await Self.take(await self.page(), Self.whole.replacing("SVG", with: "(document.body.innerHTML = html, document.querySelector('svg'))"), ["html": drawn], template: false)
            } else {
                let (web, name) = try await self.sandbox(instance, dark: dark)
                let text = source.replacing(/<br\s*\/>/, with: "<br>")
                let said = try await web.callAsyncJavaScript(Self.draw, arguments: ["source": text, "old": name == "mermaid", "root": instance.url.path()], contentWorld: .page) as? String
                if let said { self.open = nil; throw said == "broken" ? Trouble.broken : Trouble.closed }
                print = try await Self.take(web, Self.whole.replacing("SVG", with: "document.querySelector('#app svg')"), [:], template: false)
            }
            self.kept.setObject(Box(print), forKey: key as NSString)
            return print
        }
    }

    /// One at a time: there is one sheet.
    private func inTurn(_ work: @escaping @MainActor () async throws -> Print) async throws -> Print {
        let before = last
        let task = Task { await before?.value; return try await work() }
        last = Task { _ = try? await task.value }
        rest?.cancel()
        rest = Task { try? await Task.sleep(for: .seconds(40)); if !Task.isCancelled { open = nil; plain = nil } }
        return try await task.value
    }

    /// Nothing of a page stays on the phone, but while the app runs Mermaid is fetched once.
    private static let store = WKWebsiteDataStore.nonPersistent()

    private static func web() -> WKWebView {
        let how = WKWebViewConfiguration()
        how.websiteDataStore = store
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 2000, height: 1200), configuration: how)
        web.isOpaque = false
        web.backgroundColor = .clear
        return web
    }

    private func page() async -> WKWebView {
        if let plain { return plain }
        let web = Self.web()
        web.navigationDelegate = self
        let html = "<!doctype html><meta charset=utf-8><meta http-equiv=Content-Security-Policy content=\"default-src 'none'; style-src 'unsafe-inline'; img-src data:\"><style>html,body{margin:0;background:transparent;color:#000;font-family:-apple-system}body{width:max-content}math{font-family:'STIX Two Math',math}#b{display:inline-block;line-height:1;padding:1px 0}#z{display:inline-block}</style><body></body>"
        _ = await withCheckedContinuation { arrived = $0; web.loadHTMLString(html, baseURL: nil) }
        plain = web
        return web
    }

    private func sandbox(_ instance: Instance, dark: Bool) async throws -> (WKWebView, String) {
        let key = "\(instance.url) \(dark)"
        if let open, open.key == key { return (open.web, open.name) }
        open = nil
        for name in pages[instance.url].map({ [$0] }) ?? Self.names {
            let web = Self.web()
            web.navigationDelegate = self
            let url = instance.url.appending(path: "-/sandbox/\(name)").appending(queryItems: [URLQueryItem(name: "darkMode", value: String(dark)), URLQueryItem(name: "relativeRootPath", value: instance.url.path())])
            let came = await withCheckedContinuation { arrived = $0; web.load(URLRequest(url: url, timeoutInterval: 20)) }
            // another name is sent to the page for signing in
            if came, web.url?.path().hasSuffix("/sandbox/\(name)") == true { pages[instance.url] = name; open = (key, web, name); return (web, name) }
        }
        throw Trouble.closed
    }

    func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) { arrived?.resume(returning: true); arrived = nil }
    func webView(_ web: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { arrived?.resume(returning: false); arrived = nil }
    func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) { arrived?.resume(returning: false); arrived = nil }

    /// The page tells whoever has framed it how large the diagram is. Nobody has: it is stopped from telling itself, which
    /// would make it draw again.
    private static let draw = """
        return await new Promise((done) => {
            window.parent = { postMessage: (m) => { if (m && m.h !== undefined) done(null); } };
            // a text with a mistake in it gets a picture of a bomb, and nobody is told
            const eye = setInterval(() => { if (document.querySelector('svg[aria-roledescription=error]')) { clearInterval(eye); done('broken'); } }, 60);
            window.postMessage(old ? source : { source, proxiedUrls: null, relativeRootPath: root === '/' || root === '' ? null : root }, window.location.origin);
            setTimeout(() => { clearInterval(eye); done('late'); }, 12000);
        });
        """
    /// The whole drawing in its own size, in the corner of the page.
    private static let whole = """
        const svg = SVG, box = svg.viewBox.baseVal, w = box && box.width ? box.width : svg.getBoundingClientRect().width, h = box && box.height ? box.height : svg.getBoundingClientRect().height;
        document.documentElement.style.background = document.body.style.background = 'transparent';
        document.body.style.margin = '0';
        svg.style.maxWidth = 'none'; svg.style.display = 'block'; svg.setAttribute('width', w); svg.setAttribute('height', h);
        return [w, h, 0];
        """

    /// Runs `script`, which says how large what it has set is, and takes a picture of that much.
    private static func take(_ web: WKWebView, _ script: String, _ arguments: [String: Any], template: Bool) async throws -> Print {
        guard let size = try await web.callAsyncJavaScript(script, arguments: arguments, contentWorld: .page) as? [Double], size.count == 3, size[0] > 0, size[1] > 0, size[0] < 12000, size[1] < 12000 else { throw Trouble.unknown }
        let box = CGSize(width: size[0].rounded(.up), height: size[1].rounded(.up))
        if web.bounds.width < box.width || web.bounds.height < box.height { web.frame.size = CGSize(width: max(web.bounds.width, box.width), height: max(web.bounds.height, box.height)) }
        let how = WKPDFConfiguration()
        how.rect = CGRect(origin: .zero, size: box)
        how.allowTransparentBackground = true
        let data = try await web.pdf(configuration: how)
        guard let pdf = CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init), let sheet = pdf.page(at: 1) else { throw Trouble.unknown }
        let format = UIGraphicsImageRendererFormat()
        // a large diagram is looked at from close by, but its picture has to fit into memory
        format.scale = min(3, (24_000_000 / (box.width * box.height)).squareRoot())
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: box, format: format).image { c in
            c.cgContext.translateBy(x: 0, y: box.height)
            c.cgContext.scaleBy(x: 1, y: -1)
            c.cgContext.drawPDFPage(sheet)
        }
        return Print(image: template ? image.withRenderingMode(.alwaysTemplate) : image, depth: size[2])
    }
}

/// A formula on a line of its own. One that isn't understood stays as it is written.
struct FormulaBlock: View {
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 19
    @Environment(\.proseCentered) private var centered
    var text: String
    @State private var print: Press.Print?
    @State private var failed = false

    var body: some View {
        SwiftUI.Group {
            if let print {
                ScrollView(.horizontal, showsIndicators: false) { Image(uiImage: print.image).foregroundStyle(.primary).containerRelativeFrame(.horizontal) { w, _ in max(w, print.image.size.width) } }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            } else { ScrollView(.horizontal) { Text(text).font(Mono.body).padding(12) }.background(Theme.surface2, in: .rect(cornerRadius: 12)).opacity(failed ? 1 : 0.4) }
        }
        .contextMenu { Button { UIPasteboard.general.string = text; Haptics.tap() } label: { Label(T.commonCopy, .copy) } }
        .accessibilityElement(children: .ignore).accessibilityLabel(T.proseFormula(text: text))
        .task(id: "\(size) \(text)") { do { print = try await Press.shared.formula(text, display: true, size: size) } catch { failed = true } }
    }
}

/// A diagram: as wide as the text, and whole under a tap. Mermaid is drawn here; what needs a server of diagrams is drawn by
/// the one this GitLab has, and it is asked through GitLab, so that the text goes nowhere else.
struct DiagramBlock: View {
    @Environment(Session.self) private var session
    @Environment(\.colorScheme) private var scheme
    @Environment(\.proseWidth) private var room
    var text: String
    var language = "mermaid"
    var project: String?
    @State private var image: UIImage?
    @State private var trouble: String?
    @State private var whole = false

    var body: some View {
        SwiftUI.Group {
            if let image {
                Button { whole = true } label: {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: min(image.size.width, room - 24), maxHeight: 560).padding(12).frame(maxWidth: .infinity).background(Theme.surface, in: .rect(cornerRadius: 12, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border, lineWidth: 0.5) }
                }
                .buttonStyle(.plain)
                .fullScreenCover(isPresented: $whole) { WholePicture(image: image, about: "") }
                .accessibilityLabel(T.proseDiagram).accessibilityValue(text)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    CodeBlock(text, language: language)
                    if let trouble { Text(trouble).font(.footnote).foregroundStyle(.secondary) } else { ProgressView().controlSize(.small) }
                }
            }
        }
        .contextMenu {
            Button { UIPasteboard.general.string = text; Haptics.tap() } label: { Label(T.proseDiagramCopy, .copy) }
            if let image { ShareLink(item: Image(uiImage: image), preview: SharePreview(T.proseDiagram, image: Image(uiImage: image))) }
        }
        .task(id: "\(scheme) \(text)") {
            trouble = nil
            guard language == "mermaid" else { await ask(); return }
            do { image = try await Press.shared.diagram(text, dark: scheme == .dark, on: session.instance, drawn: session.account.demo ? Demo.diagram(text, dark: scheme == .dark) : nil).image } catch is CancellationError {} catch Press.Trouble.broken { trouble = T.proseDiagramBroken } catch { trouble = T.proseDiagramClosed }
        }
    }

    private func ask() async {
        do {
            let html = try await session.gitlab.get(Calls.rendered("```\(language)\n\(text)\n```", in: project)).html
            // the picture comes later in a browser, so its address stands beside a tiny empty one
            guard let tag = html.firstMatch(of: /<img\b[^>]*>/)?.0, let raw = (tag.firstMatch(of: /\bdata-src="([^"]+)"/) ?? tag.firstMatch(of: /\bsrc="([^"]+)"/))?.1, !raw.hasPrefix("data:"),
                  let url = session.instance.resolve(String(raw).replacing("&amp;", with: "&")) else { trouble = T.proseDrawnAway; return }
            image = await Pictures.shared.picture(url, side: 1400, asked: true, gitlab: session.gitlab)
            if image == nil { trouble = T.proseDrawnAway }
        } catch is CancellationError {} catch { trouble = (error as? Failure)?.words ?? T.proseDrawnAway }
    }
}
