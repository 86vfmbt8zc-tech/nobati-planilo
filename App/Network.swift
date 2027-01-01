import ActivityKit
import CoreLocation
import SafariServices
import SwiftUI
import UserNotifications
import WebKit

/// الحافلات والقطارات كما هي الآن، على مجسّم للوادي من براتو وماليس إلى سيلاندرو.
/// الجدول من شركة النقل (رخصة حرة)، ومواقع الحافلات من بثّها المباشر، والصور الجوية من مقاطعة بولزانو، والشوارع والبنايات من خريطة الشارع المفتوحة
struct NetMap: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.leave) private var leave
    @StateObject private var here = NetPlace()
    @State private var ready = false
    @State private var shop = false
    @State private var adding = false
    /// فيها وحدها تُشترى التذكرة
    private static let store = URL(string: "https://www.suedtirolmobil.info/")!

    var body: some View {
        ZStack {
            Color(red: 16 / 255, green: 26 / 255, blue: 38 / 255).ignoresSafeArea()
            NetWeb(spot: here.spot, way: here.way, asked: here.asked, ready: $ready, said: hear).opacity(ready ? 1 : 0).animation(.easeOut(duration: 0.35), value: ready).ignoresSafeArea()
            if !ready { ProgressView().controlSize(.large).tint(.white) }
        }
        .preference(key: PageReady.self, value: ready)
        .preferredColorScheme(.dark)
        .onAppear { here.start(); UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { here.stop(); UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $shop) { NetShop(url: Self.store).ignoresSafeArea() }
        .sheet(isPresented: $adding) { AddView() }
        .accessibilityIdentifier("net")
    }

    private func hear(_ o: [String: Any]) {
        if o["tap"] != nil { tap(.light) }
        if o["close"] != nil { if let leave { leave() } else { dismiss() } }
        if o["buy"] != nil { shop = true }
        if o["ticket"] != nil { adding = true }
        if o["locate"] != nil { here.ask() }
        if let p = o["prefs"] as? String { NetMap.keep(p) }
        if let r = o["ride"] { RideDesk.shared.hear(r as? [String: Any]) }
    }

    /// شكل الخريطة والمحطات المفضلة كما تركتها
    private static func keep(_ p: String) {
        guard p.utf8.count < 20_000, let d = p.data(using: .utf8), (try? JSONSerialization.jsonObject(with: d)) is [String: Any] else { return }
        UserDefaults.standard.set(p, forKey: "net.prefs")
    }
    static var kept: String {
        guard let d = UserDefaults.standard.string(forKey: "net.prefs")?.data(using: .utf8), let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let j = try? JSONSerialization.data(withJSONObject: o) else { return "{}" }
        return String(decoding: j, as: UTF8.self).replacingOccurrences(of: "\u{2028}", with: "").replacingOccurrences(of: "\u{2029}", with: "")
    }

    /// ما تكتبه الصفحة، بلغة التطبيق
    static var words: [String: String] {
        [
            "المواصلات": L("المواصلات"),
            "إلى أين؟": L("إلى أين؟"),
            "اشترِ التذكرة": L("اشترِ التذكرة"),
            "شكل الخريطة": L("شكل الخريطة"),
            "الضوء": L("الضوء"),
            "تلقائي": L("تلقائي"),
            "نهار": L("نهار"),
            "غروب": L("غروب"),
            "ليل": L("ليل"),
            "براتو": L("براتو"),
            "ماليس": L("ماليس"),
            "سيلاندرو": L("سيلاندرو"),
            "الجدول ومواقع الحافلات: شركة النقل. الصور الجوية: مقاطعة بولزانو. الشوارع والبنايات: خريطة الشارع المفتوحة.": L("الجدول ومواقع الحافلات: شركة النقل. الصور الجوية: مقاطعة بولزانو. الشوارع والبنايات: خريطة الشارع المفتوحة."),
            "الدفع في صفحة شركة النقل الرسمية. خزنة تفتحها لك، ولا ترى بطاقتك البنكية.": L("الدفع في صفحة شركة النقل الرسمية. خزنة تفتحها لك، ولا ترى بطاقتك البنكية."),
            "افتح صفحة الشراء": L("افتح صفحة الشراء"),
            "اشتريتها؟ أضف تذكرتك": L("اشتريتها؟ أضف تذكرتك"),
            "ص": L("ص"),
            "م": L("م"),
            "الآن": L("الآن"),
            "من أين؟": L("من أين؟"),
            "بلا تبديل": L("بلا تبديل"),
            "غدًا": L("غدًا"),
            "لا رحلة بينهما اليوم ولا غدًا.": L("لا رحلة بينهما اليوم ولا غدًا."),
            "ساعة": L("ساعة"),
            "دقيقة": L("دقيقة"),
            "ثوانٍ": L("ثوانٍ"),
            "ثانية": L("ثانية"),
            "ينتظر مرور القطار المقابل": L("ينتظر مرور القطار المقابل"),
            "، زحمة أمامها": L("، زحمة أمامها"),
            "حسب الجدول": L("حسب الجدول"),
            "من": L("من"),
            "الآن في": L("الآن في"),
            "المحطة القادمة": L("المحطة القادمة"),
            "محطة القطار": L("محطة القطار"),
            "موقف الحافلات": L("موقف الحافلات"),
            "كل المواقف": L("كل المواقف"),
            "مكاني": L("مكاني"),
            "%1$@ مشيًا إلى %2$@": L("%1$@ مشيًا إلى %2$@"),
            "%@ مشيًا": L("%@ مشيًا"),
            "أقرب موقف، %@ مشيًا": L("أقرب موقف، %@ مشيًا"),
            "اختر مكانين مختلفين.": L("اختر مكانين مختلفين."),
            "المفضّلة": L("المفضّلة"),
            "قريبة منك": L("قريبة منك"),
            "محطات القطار": L("محطات القطار"),
            "البلدات": L("البلدات"),
            "لا محطة بهذا الاسم.": L("لا محطة بهذا الاسم."),
            "يصل إليك %@": L("يصل إليك %@"),
            "تصل إليك %@": L("تصل إليك %@"),
            "لن تلحق به": L("لن تلحق به"),
            "لن تلحق بها": L("لن تلحق بها"),
            "اخرج الآن": L("اخرج الآن"),
            "اخرج %@": L("اخرج %@"),
            "تتابعها الآن": L("تتابعها الآن"),
            "تابع رحلتي": L("تابع رحلتي"),
            "ننبّهك قبل %@ بدقيقتين": L("ننبّهك قبل %@ بدقيقتين"),
            "أنت خارج هذه الخريطة": L("أنت خارج هذه الخريطة"),
            "جانب": L("جانب"),
            "خلف": L("خلف"),
            "فوق": L("فوق"),
            "السائق": L("السائق"),
            "تدور": L("تدور"),
            "الكل": L("الكل"),
            "القطار": L("القطار"),
            "الحافلات": L("الحافلات"),
            "المحطات": L("المحطات"),
            "اذهب إلى هنا": L("اذهب إلى هنا"),
            "عادية": L("عادية"),
            "واقعية": L("واقعية"),
            "صورة جوية": L("صورة جوية"),
            "ثلاثية الأبعاد": L("ثلاثية الأبعاد"),
            "مسطّحة": L("مسطّحة"),
            "تفتح الخريطة على": L("تفتح الخريطة على"),
            "قطار يمشي": L("قطار يمشي"),
            "القطارات": L("القطارات"),
            "خطوط السير": L("خطوط السير"),
            "أسماء المحطات": L("أسماء المحطات"),
            "على الطريق الآن": L("على الطريق الآن"),
            "أقرب انطلاق": L("أقرب انطلاق"),
            "واقف في %@": L("واقف في %@"),
            "واقفة في %@": L("واقفة في %@"),
            "%1$@ كم/س نحو %2$@": L("%1$@ كم/س نحو %2$@"),
            "%@ كم/س": L("%@ كم/س"),
            "لا رحلة من هنا اليوم ولا غدًا.": L("لا رحلة من هنا اليوم ولا غدًا."),
            "مباشر": L("مباشر"),
            "بلا إنترنت": L("بلا إنترنت"),
            "في وقته": L("في وقته"),
            "متأخر دقيقة": L("متأخر دقيقة"),
            "متأخر دقيقتين": L("متأخر دقيقتين"),
            "وصل": L("وصل"),
            "ينطلق بعد": L("ينطلق بعد"),
            "واقف في المحطة": L("واقف في المحطة"),
            "مباشر، في وقته": L("مباشر، في وقته"),
            "في محطتك الآن": L("في محطتك الآن"),
            "يصل إلى محطتك": L("يصل إلى محطتك"),
            "في وقتها": L("في وقتها"),
            "متأخرة دقيقة": L("متأخرة دقيقة"),
            "متأخرة دقيقتين": L("متأخرة دقيقتين"),
            "وصلت": L("وصلت"),
            "تنطلق بعد": L("تنطلق بعد"),
            "واقفة في الموقف": L("واقفة في الموقف"),
            "مباشر، في وقتها": L("مباشر، في وقتها"),
            "عند موقفك الآن": L("عند موقفك الآن"),
            "تصل إلى موقفك": L("تصل إلى موقفك"),
            "بعد %1$@ س و%2$@ د": L("بعد %1$@ س و%2$@ د"),
            "بعد %@ س": L("بعد %@ س"),
            "تبديل في %@": L("تبديل في %@"),
            "إلى %@": L("إلى %@"),
            "من %1$@ إلى %2$@": L("من %1$@ إلى %2$@"),
            "بعد دقيقة": L("بعد دقيقة"),
            "بعد دقيقتين": L("بعد دقيقتين"),
            "بعد %@ دقائق": L("بعد %@ دقائق"),
            "بعد %@ دقيقة": L("بعد %@ دقيقة"),
            "دقيقتان": L("دقيقتان"),
            "%@ دقائق": L("%@ دقائق"),
            "%@ دقيقة": L("%@ دقيقة"),
            "متأخر %@ دقائق": L("متأخر %@ دقائق"),
            "متأخر %@ دقيقة": L("متأخر %@ دقيقة"),
            "متأخرة %@ دقائق": L("متأخرة %@ دقائق"),
            "متأخرة %@ دقيقة": L("متأخرة %@ دقيقة"),
            "، ": Lingo.arabic ? "، " : ", "
        ]
    }
}

/// صفحة شركة النقل الرسمية، فوق الخريطة
private struct NetShop: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ v: SFSafariViewController, context: Context) {}
}

/// رحلة تتابعها: عدّ في الجزيرة وعلى شاشة القفل، وتنبيه قبل محطتك بدقيقتين
@MainActor
final class RideDesk {
    static let shared = RideDesk()
    private typealias A = Activity<RideActivity>
    private var last: Task<Void, Never>?

    func hear(_ o: [String: Any]?) {
        let before = last
        last = Task { await before?.value; if let o, let r = Ride(o) { await show(r) } else { await stop() } }
    }
    struct Ride {
        var line: String, rail: Bool, color: String, to: String, stop: String, goal: Date, mine: Bool, late: Int
        init?(_ o: [String: Any]) {
            guard let to = o["to"] as? String, let stop = o["stop"] as? String, let at = o["at"] as? Double, at > Date().timeIntervalSince1970 - 60, at < Date().timeIntervalSince1970 + 2 * 86400 else { return nil }
            line = o["line"] as? String ?? ""; rail = o["rail"] as? Bool ?? false; color = o["color"] as? String ?? "#2b7bff"
            self.to = to; self.stop = stop; goal = Date(timeIntervalSince1970: at); mine = o["mine"] as? Bool ?? false; late = o["late"] as? Int ?? 0
        }
    }
    private func show(_ r: Ride) async {
        await remind(r)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let c = ActivityContent(state: RideActivity.ContentState(stop: r.stop, goal: r.goal, late: r.late), staleDate: r.goal, relevanceScore: 90)
        var same: A?
        for a in A.activities {
            if same == nil, a.attributes.line == r.line, a.attributes.to == r.to, a.activityState == .active, a.content.state.stop == r.stop { same = a } else { await a.end(nil, dismissalPolicy: .immediate) }
        }
        if let same { await same.update(c) } else { _ = try? A.request(attributes: RideActivity(line: r.line, rail: r.rail, color: r.color, to: r.to, began: Date()), content: c) }
    }
    private func remind(_ r: Ride) async {
        let c = UNUserNotificationCenter.current(), wait = r.goal.timeIntervalSinceNow - 120
        c.removePendingNotificationRequests(withIdentifiers: ["ride"])
        guard wait > 5, (try? await c.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return }
        let n = UNMutableNotificationContent()
        n.title = L("%@ بعد دقيقتين", r.stop)
        n.body = r.mine ? L("اقترب من الموقف، وسيلتك إلى %@ على وشك الوصول.", r.to) : L("جهّز نفسك للنزول.")
        n.sound = .default
        n.interruptionLevel = .timeSensitive
        try? await c.add(UNNotificationRequest(identifier: "ride", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
    }
    private func stop() async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["ride"])
        for a in A.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }
    /// رحلة انتهت والتطبيق مغلق: لا تبقى في الجزيرة
    static func clean() { Task { for a in Activity<RideActivity>.activities where a.content.state.goal < Date().addingTimeInterval(-60) { await a.end(nil, dismissalPolicy: .immediate) } } }
}

/// مكانك، لأقرب موقف. يعمل والخريطة مفتوحة فقط، ولا يُحفظ ولا يُرسل
@MainActor
final class NetPlace: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var spot: CLLocationCoordinate2D?
    /// إلى أين ينظر الهاتف، بالدرجات
    @Published private(set) var way: Double?
    private(set) var asked = false
    private var mgr: CLLocationManager?

    func start() {
        guard mgr == nil, !Demo.on else { return }
        let m = CLLocationManager()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        m.headingFilter = 4
        mgr = m
        if allowed(m) { go(m) }
    }
    /// لمست زر مكاني: نسأل النظام مرة
    func ask() {
        guard let m = mgr else { return }
        asked = true
        if allowed(m) { go(m) } else if m.authorizationStatus == .notDetermined { m.requestWhenInUseAuthorization() }
    }
    func stop() { mgr?.stopUpdatingLocation(); mgr?.stopUpdatingHeading(); mgr = nil }
    private func go(_ m: CLLocationManager) {
        m.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { m.startUpdatingHeading() }
    }
    /// آخر مكان يعرفه النظام، لتفتح الخريطة عليك من أول لحظة
    static var last: CLLocationCoordinate2D? {
        guard !Demo.on else { return nil }
        let m = CLLocationManager()
        guard m.authorizationStatus == .authorizedAlways || m.authorizationStatus == .authorizedWhenInUse, let l = m.location, l.timestamp.timeIntervalSinceNow > -900 else { return nil }
        return l.coordinate
    }
    private func allowed(_ m: CLLocationManager) -> Bool { m.authorizationStatus == .authorizedAlways || m.authorizationStatus == .authorizedWhenInUse }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { let c = l.last?.coordinate; Task { @MainActor in if let c { self.spot = c } } }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { Task { @MainActor in if let m = self.mgr, self.allowed(m) { self.go(m) } } }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateHeading h: CLHeading) { let d = h.trueHeading >= 0 ? h.trueHeading : h.magneticHeading; Task { @MainActor in self.way = d } }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
}

/// الصفحة تطلب ملفاتها منا، والصور الجوية نجلبها لها ونحفظها، فلا تنزل مرتين
private final class NetDesk: NSObject, WKURLSchemeHandler {
    static let name = "khazna-net"
    static let home = URL(string: name + "://app/net.html")!
    private static let own: Set<String> = ["net.html", "net.js", "lines.json", "town.json", "relief.bin", "photo.bin", "plain.bin"]
    private static let sky: URLSession = {
        let c = URLSessionConfiguration.default
        c.urlCache = URLCache(memoryCapacity: 24 << 20, diskCapacity: 400 << 20, directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("net-sky"))
        c.requestCachePolicy = .returnCacheDataElseLoad
        c.httpMaximumConnectionsPerHost = 10
        c.timeoutIntervalForRequest = 20
        return URLSession(configuration: c)
    }()
    private var jobs: [ObjectIdentifier: Task<Void, Never>] = [:]

    func webView(_ v: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url else { return }
        let p = u.path.split(separator: "/").map(String.init)
        if p.count == 4, p[0] == "s", let z = Int(p[1]), let x = Int(p[2]), let y = Int(p[3]), let far = URL(string: "https://geoservices.buergernetz.bz.it/mapproxy/root/wmts/p_bz-Orthoimagery:Aerial-2023-RGB/EPSG_3857/\(z)/\(x)/\(y).png") {
            let id = ObjectIdentifier(t as AnyObject)
            jobs[id] = Task { @MainActor [weak self] in
                let r = try? await Self.sky.data(from: far)
                // توقفت الصفحة عن انتظارها: لا نردّ عليها
                guard let self, self.jobs.removeValue(forKey: id) != nil else { return }
                let good = (r?.1 as? HTTPURLResponse)?.statusCode == 200
                self.give(t, u, good ? r?.0 : nil, "image/jpeg")
            }
            return
        }
        guard let f = p.first, p.count == 1, Self.own.contains(f) else { give(t, u, nil, "text/plain"); return }
        let d = Bundle.main.url(forResource: (f as NSString).deletingPathExtension, withExtension: (f as NSString).pathExtension).flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }
        let kinds = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "json": "application/json"]
        give(t, u, d, kinds[(f as NSString).pathExtension] ?? "application/octet-stream")
    }
    func webView(_ v: WKWebView, stop t: WKURLSchemeTask) { jobs.removeValue(forKey: ObjectIdentifier(t as AnyObject))?.cancel() }

    private func give(_ t: WKURLSchemeTask, _ u: URL, _ d: Data?, _ type: String) {
        let head = ["Content-Type": type, "Content-Length": String(d?.count ?? 0), "Access-Control-Allow-Origin": "*"]
        guard let r = HTTPURLResponse(url: u, statusCode: d == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: head) else { return }
        t.didReceive(r)
        t.didReceive(d ?? Data())
        t.didFinish()
    }
}

private struct NetWeb: UIViewRepresentable {
    let spot: CLLocationCoordinate2D?
    let way: Double?
    let asked: Bool
    @Binding var ready: Bool
    let said: ([String: Any]) -> Void

    func makeCoordinator() -> Hand { Hand(self) }
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration(), h = context.coordinator
        c.websiteDataStore = .nonPersistent()
        c.setURLSchemeHandler(NetDesk(), forURLScheme: NetDesk.name)
        c.userContentController.add(Weak(h), name: "khazna")
        let top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.safeAreaInsets.top }.first ?? 59, near = NetPlace.last.map { ",spot:[\($0.latitude),\($0.longitude)]" } ?? ""
        let clock = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "", words = (try? JSONEncoder().encode(NetMap.words)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        c.userContentController.addUserScript(WKUserScript(source: "window.NET={words:\(words),arabic:\(phoneUsesArabicDigits),h24:\(!Lingo.arabic && !clock.contains("a")),latin:\(!Lingo.arabic),top:\(Int(top)),asked:false,prefs:\(NetMap.kept)\(near)\(Self.trial)};document.documentElement.dir='\(Lingo.arabic ? "rtl" : "ltr")'", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let v = WKWebView(frame: .zero, configuration: c), night = UIColor(red: 16 / 255, green: 26 / 255, blue: 38 / 255, alpha: 1)
        v.isOpaque = false; v.backgroundColor = night; v.scrollView.backgroundColor = night
        v.scrollView.isScrollEnabled = false; v.scrollView.contentInsetAdjustmentBehavior = .never
        v.navigationDelegate = h
        h.view = v
        v.load(URLRequest(url: NetDesk.home))
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {
        let h = context.coordinator
        h.parent = self
        h.tell()
    }
    /// في التجارب: ساعة ومشهد نختارهما
    private static var trial: String {
        #if DEBUG && targetEnvironment(simulator)
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-net"), i + 1 < a.count { return ",trial:'\(a[i + 1])'" }
        #endif
        return ""
    }

    @MainActor
    final class Hand: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: NetWeb
        weak var view: WKWebView?
        private var up = false
        private var told: CLLocationCoordinate2D?
        private var faced: Double?
        init(_ p: NetWeb) { parent = p }

        func tell() {
            if up, let w = parent.way, faced == nil || abs(faced! - w) > 3 { faced = w; view?.evaluateJavaScript("Net.head(\(w))") }
            guard up, let s = parent.spot, told == nil || abs(told!.latitude - s.latitude) + abs(told!.longitude - s.longitude) > 0.00008 else { return }
            told = s
            view?.evaluateJavaScript("NET.asked=\(parent.asked);Net.you(\(s.latitude),\(s.longitude))")
        }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard let o = m.body as? [String: Any] else { return }
            if o["ready"] != nil { up = true; parent.ready = true; tell() }
            parent.said(o)
        }
        /// أغلق النظام الصفحة ليوفّر الذاكرة ونحن في الخلفية
        func webViewWebContentProcessDidTerminate(_ v: WKWebView) { up = false; told = nil; faced = nil; v.load(URLRequest(url: NetDesk.home)) }
    }
    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var to: Hand?
        init(_ h: Hand) { to = h }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { to?.userContentController(c, didReceive: m) }
    }
}

/// مربع المواصلات في أول شاشة: يكبر فيصير الخريطة
struct NetDoor: View {
    var high: CGFloat = 96
    @State private var open = false
    @State private var spot = CGRect.zero

    var body: some View {
        Button {
            tap(.light)
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { open = true }
        } label: {
            Color.clear.frame(height: high).frame(maxWidth: .infinity)
                .overlay { art }
                .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: Color(red: 0.03, green: 0.07, blue: 0.16).opacity(0.93), location: 0.92)], startPoint: .top, endPoint: .bottom) }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("المواصلات")).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                        Text(L("أين حافلتك الآن")).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.86)).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .padding(.horizontal, 11).padding(.bottom, 9)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.7) }
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(Squeeze(by: 0.95))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { spot = $0 }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("door-net")
        .fullScreenCover(isPresented: $open) { Grow(from: spot, done: { open = false }) { art } page: { NetMap() }.presentationBackground(.clear) }
    }
    private var art: some View { Image("NetDoor").resizable().scaledToFill() }
}
