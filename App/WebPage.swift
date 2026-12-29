import SwiftUI
import WebKit

/// صفحة تُعرض ثم تُقرأ: موقع شركة طيران، أو رسالة من البريد
@MainActor
final class WebPage: NSObject, ObservableObject {
    let view: WKWebView
    @Published private(set) var loading = false
    @Published private(set) var failed = false
    @Published private(set) var address: URL?
    /// نزل ملف بدل صفحة: تذكرة PDF أو بطاقة محفظة أو صورة
    var gotFile: ((Data, String) -> Void)?
    /// هدأت الصفحة بعد التحميل
    var settled: (() -> Void)?
    private var calm: Task<Void, Never>?
    private var saving: [ObjectIdentifier: URL] = [:]

    /// lasting: يحفظ تسجيل دخولك في المواقع. رسائل البريد لا تحفظ شيئًا
    init(lasting: Bool) {
        let c = WKWebViewConfiguration()
        if !lasting { c.websiteDataStore = .nonPersistent(); c.defaultWebpagePreferences.allowsContentJavaScript = false }
        c.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"
        view = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: c)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
    }

    func open(_ u: URL) { failed = false; loading = true; address = u; view.load(URLRequest(url: u)) }

    /// رسالة تُرسم خارج الشاشة. ترجع عندما تكتمل، أو بعد مهلة
    func show(_ html: String) async {
        loading = true
        view.loadHTMLString(html, baseURL: nil)
        for _ in 0..<160 { try? await Task.sleep(for: .milliseconds(150)); if !loading { break } }
        try? await Task.sleep(for: .milliseconds(250))
    }

    /// ما يظهر في الصفحة، صفًا صفًا كما تراه العين، ومعه بياناتها المخفية
    func read() async -> Html? {
        guard let s = try? await view.evaluateJavaScript(WebPage.script) as? String,
              let j = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any] else { return nil }
        var h = Html(j["h"] as? String ?? "")
        let words = (j["t"] as? [[Any]] ?? []).compactMap { r -> (String, CGRect)? in
            guard r.count == 5, let t = r[0] as? String else { return nil }
            let n = r.dropFirst().compactMap { ($0 as? NSNumber)?.doubleValue }
            guard n.count == 4 else { return nil }
            return (t, CGRect(x: n[0], y: -n[1] - n[3], width: n[2], height: n[3]))      // نفس اتجاه قراءة الصور: الأعلى أكبر
        }
        if !words.isEmpty { h.lines = DocReader.rows(words) }
        return h
    }
    private static let script = """
    (() => {
      const out = [], b = document.body;
      if (!b) return JSON.stringify({ t: [], h: '' });
      const w = document.createTreeWalker(b, NodeFilter.SHOW_TEXT), r = document.createRange();
      let n;
      while ((n = w.nextNode()) && out.length < 6000) {
        const s = n.nodeValue.replace(/\\s+/g, ' ').trim(), p = n.parentElement;
        if (!s || !p || ['SCRIPT', 'STYLE', 'NOSCRIPT', 'TEMPLATE'].includes(p.tagName)) continue;
        const c = getComputedStyle(p);
        if (c.visibility === 'hidden' || c.display === 'none') continue;
        r.selectNodeContents(n);
        const q = r.getClientRects()[0];
        if (!q || q.width < 1 || q.height < 1) continue;
        out.push([s, q.left, q.top, q.width, q.height]);
      }
      return JSON.stringify({ t: out, h: document.documentElement.outerHTML.slice(0, 3000000) });
    })()
    """

    /// الصفحة على أوراق A4
    func pdf() -> Data? {
        let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8), r = UIPrintPageRenderer()
        r.addPrintFormatter(view.viewPrintFormatter(), startingAtPageAt: 0)
        r.setValue(NSValue(cgRect: page), forKey: "paperRect")
        r.setValue(NSValue(cgRect: page.insetBy(dx: 28, dy: 34)), forKey: "printableRect")
        let n = min(r.numberOfPages, 12)
        guard n > 0 else { return nil }
        r.prepare(forDrawingPages: NSRange(location: 0, length: n))
        return UIGraphicsPDFRenderer(bounds: page).pdfData { c in for i in 0..<n { c.beginPage(); r.drawPage(at: i, in: page) } }
    }

    /// صورة لما يظهر الآن
    func picture() async -> UIImage? { try? await view.takeSnapshot(configuration: nil) }
}

extension WebPage: WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    func webView(_ w: WKWebView, didStartProvisionalNavigation n: WKNavigation!) { calm?.cancel(); loading = true; failed = false }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        loading = false
        address = w.url
        calm?.cancel()
        // صفحات كثيرة تملأ نفسها بعد التحميل
        calm = Task { try? await Task.sleep(for: .seconds(1.4)); if !Task.isCancelled { settled?() } }
    }
    func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { stop(e) }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { stop(e) }
    private func stop(_ e: Error) {
        loading = false
        let c = (e as NSError).code
        if c != NSURLErrorCancelled, c != 102, saving.isEmpty { failed = true }      // ١٠٢: تحوّلت الصفحة إلى تنزيل
    }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.shouldPerformDownload ? .download : .allow)
    }
    func webView(_ w: WKWebView, decidePolicyFor r: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let m = r.response.mimeType ?? ""
        let file = r.isForMainFrame && (m.hasPrefix("image/") || ["application/pdf", "application/x-pdf", "application/vnd.apple.pkpass", "application/octet-stream", "message/rfc822"].contains(m))
        decisionHandler(file || !r.canShowMIMEType ? .download : .allow)
    }
    /// رابط يفتح نافذة جديدة: نفتحه هنا
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if a.targetFrame == nil { w.load(a.request) }
        return nil
    }
    func webView(_ w: WKWebView, navigationAction a: WKNavigationAction, didBecome d: WKDownload) { d.delegate = self; loading = true }
    func webView(_ w: WKWebView, navigationResponse r: WKNavigationResponse, didBecome d: WKDownload) { d.delegate = self; loading = true }

    func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename n: String, completionHandler: @escaping (URL?) -> Void) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent(n.isEmpty ? L("ملف") : n)
        saving[ObjectIdentifier(d)] = u
        completionHandler(u)
    }
    func downloadDidFinish(_ d: WKDownload) {
        loading = false
        guard let u = saving.removeValue(forKey: ObjectIdentifier(d)) else { return }
        defer { try? FileManager.default.removeItem(at: u.deletingLastPathComponent()) }
        if let data = try? Data(contentsOf: u) { gotFile?(data, u.lastPathComponent) } else { failed = true }
    }
    func download(_ d: WKDownload, didFailWithError e: Error, resumeData: Data?) { saving[ObjectIdentifier(d)] = nil; loading = false; failed = true }
}

struct WebFrame: UIViewRepresentable {
    let page: WebPage
    func makeUIView(context: Context) -> WKWebView { page.view }
    func updateUIView(_ v: WKWebView, context: Context) {}
}
