import UIKit
import WebKit

/// Draws SVG: badges, banners, diagrams. The system reads it only in a web page, so there is one page for all of them,
/// out of sight, one drawing at a time. A drawing stands in it as an `<img>`: it can run no script and load nothing.
final class Drawing: NSObject, WKNavigationDelegate {
    static let shared = Drawing()
    nonisolated static let scale: CGFloat = 3
    private var web: WKWebView?
    private var last: Task<UIImage?, Never>?
    private var count = 0
    private var loaded: CheckedContinuation<Bool, Never>?

    nonisolated static func isDrawing(_ data: Data) -> Bool {
        let start = String(decoding: data.prefix(1500), as: UTF8.self).drop { $0.isWhitespace || $0 == "\u{FEFF}" }
        return start.hasPrefix("<") && start.contains("<svg")
    }

    func picture(_ svg: Data, dark: Bool) async -> UIImage? {
        let before = last
        let task = Task { _ = await before?.value; return await self.draw(svg, dark) }
        last = task
        count += 1
        let mine = count
        let image = await task.value
        // the page is a process of its own: it goes when there is nothing to draw for a while
        Task { try? await Task.sleep(for: .seconds(20)); if count == mine { web = nil } }
        return image
    }

    private func draw(_ svg: Data, _ dark: Bool) async -> UIImage? {
        guard let size = Self.size(of: svg) else { return nil }
        let web = self.web ?? page()
        web.overrideUserInterfaceStyle = dark ? .dark : .light
        web.frame = CGRect(origin: .zero, size: size)
        let html = """
        <!doctype html><meta name="viewport" content="width=\(Int(size.width)),initial-scale=1"><meta name="color-scheme" content="light dark">
        <style>html,body{margin:0;background:transparent;overflow:hidden}img{display:block;width:\(size.width)px;height:\(size.height)px}</style>
        <img src="data:image/svg+xml;base64,\(svg.base64EncodedString())">
        """
        let timer = Task { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { done(false) } }
        let ok = await withCheckedContinuation { c in loaded = c; web.loadHTMLString(html, baseURL: nil) }
        timer.cancel()
        guard ok else { return nil }
        let shot = WKSnapshotConfiguration()
        shot.rect = CGRect(origin: .zero, size: size)
        shot.snapshotWidth = NSNumber(value: size.width * Self.scale / max(1, web.traitCollection.displayScale))
        guard let image = try? await web.takeSnapshot(configuration: shot), let cg = image.cgImage else { return nil }
        return UIImage(cgImage: cg, scale: CGFloat(cg.width) / size.width, orientation: .up)
    }

    private func page() -> WKWebView {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        c.defaultWebpagePreferences.allowsContentJavaScript = false
        c.suppressesIncrementalRendering = true
        let w = WKWebView(frame: .zero, configuration: c)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.scrollView.backgroundColor = .clear
        w.scrollView.contentInsetAdjustmentBehavior = .never
        w.navigationDelegate = self
        web = w
        return w
    }

    private func done(_ ok: Bool) { loaded?.resume(returning: ok); loaded = nil }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { done(true) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { done(false) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) { done(false) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { web = nil; done(false) }

    /// From `width` and `height`, or from `viewBox`; no wider than any screen needs.
    nonisolated static func size(of svg: Data) -> CGSize? {
        let text = String(decoding: svg.prefix(20000), as: UTF8.self)
        guard let tag = text.firstMatch(of: /<svg\b(?:[^<>"']|"[^"]*"|'[^']*')*>/)?.0 else { return nil }
        func number(_ name: String) -> Double? {
            guard let r = try? Regex("[\\s\"']\(name)\\s*=\\s*[\"']\\s*([0-9.]+)(px|pt)?\\s*[\"']", as: (Substring, Substring, Substring?).self) else { return nil }
            return tag.firstMatch(of: r).flatMap { Double($0.1) }.flatMap { $0 > 0 ? $0 : nil }
        }
        let box = tag.firstMatch(of: /viewBox\s*=\s*["']([^"']+)["']/).map { $0.1.split(whereSeparator: { $0 == " " || $0 == "," || $0.isNewline }).compactMap { Double($0) } } ?? []
        let ratio = box.count == 4 && box[2] > 0 && box[3] > 0 ? box[3] / box[2] : nil
        var width = number("width") ?? number("height").flatMap { h in ratio.map { h / $0 } } ?? (ratio == nil ? 300 : box[2])
        var height = number("height").flatMap { h in number("width") == nil && ratio == nil ? nil : h } ?? ratio.map { width * $0 } ?? 150
        let k = min(1, 760 / width, 1400 / height)
        width *= k
        height *= k
        return width >= 1 && height >= 1 ? CGSize(width: width.rounded(.up), height: height.rounded(.up)) : nil
    }
}
