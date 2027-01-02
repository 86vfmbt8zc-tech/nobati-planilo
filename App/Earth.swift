import SwiftUI
import UIKit
import WebKit

/// الأرض كما صوّرتها الأقمار الصناعية: مربعات صغيرة في ملف واحد داخل التطبيق، فلا تحتاج إلى إنترنت.
/// اليابسة من «سنتينل ٢» عن طريق EOX، والبحر من ناسا
final class EarthPack: @unchecked Sendable {
    static let shared = EarthPack()
    private let data: Data
    let count: Int

    private init() {
        let d = Bundle.main.url(forResource: "earth", withExtension: "bin").flatMap { try? Data(contentsOf: $0, options: .alwaysMapped) } ?? Data()
        let good = d.count > 8 && d.prefix(4) == Data("KZE1".utf8)
        data = good ? d : Data()
        count = good ? Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self) }) : 0
    }
    private func word(_ i: Int) -> Int { Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: i, as: UInt32.self) }) }

    /// أرقام المربعات كلها، فتعرف الصفحة أين تجد التفاصيل
    var keys: Data { count == 0 ? Data() : data.subdata(in: 8..<(8 + count * 4)) }

    func tile(_ z: Int, _ x: Int, _ y: Int) -> Data? {
        let key = z << 26 | x << 13 | y
        var lo = 0, hi = count - 1
        while lo <= hi {
            let m = (lo + hi) / 2, k = word(8 + m * 4)
            if k == key {
                let at = 8 + count * 4 + m * 4, base = 8 + count * 4 + (count + 1) * 4
                return data.subdata(in: (base + word(at))..<(base + word(at + 4)))
            }
            if k < key { lo = m + 1 } else { hi = m - 1 }
        }
        return nil
    }
}

/// الصفحة تطلب مربعاتها منا، لا من الشبكة
private final class EarthDesk: NSObject, WKURLSchemeHandler {
    static let name = "khazna-earth"
    static let home = URL(string: name + "://app/earth.html")!

    func webView(_ v: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url else { return }
        let p = u.path.split(separator: "/").map(String.init)
        var d: Data?, type = "text/html; charset=utf-8"
        if p.first == "earth.html" { d = Bundle.main.url(forResource: "earth", withExtension: "html").flatMap { try? Data(contentsOf: $0) } }
        else if p.first == "keys.js" { d = Data("window.KEYS=\"\(EarthPack.shared.keys.base64EncodedString())\"".utf8); type = "text/javascript" }
        else if p.count == 4, p[0] == "t", let z = Int(p[1]), let x = Int(p[2]), let y = Int(p[3]) { d = EarthPack.shared.tile(z, x, y); type = "image/webp" }
        let head = ["Content-Type": type, "Content-Length": String(d?.count ?? 0), "Access-Control-Allow-Origin": "*"]
        guard let r = HTTPURLResponse(url: u, statusCode: d == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: head) else { return }
        t.didReceive(r)
        t.didReceive(d ?? Data())
        t.didFinish()
    }
    func webView(_ v: WKWebView, stop t: WKURLSchemeTask) {}
}

enum EarthLook: String, CaseIterable, Identifiable {
    case follow, route, top
    var id: String { rawValue }
    var name: String {
        switch self {
        case .follow: return L("الطائرة")
        case .route: return L("الطريق كله")
        case .top: return L("من فوق")
        }
    }
}

/// كل ما تحتاجه الصفحة عن الرحلة
struct EarthPlan: Equatable {
    var setup: String               // الطريق والأسماء، مرة واحدة
    var now: String                 // مكان الطائرة، كل ثانية
    var trail: String               // ما سجّله القمر من الطريق
    var ends: [String]              // وقت الإقلاع والوصول تحت اسم المدينتين
    var look: EarthLook
    var home: Int                   // يزيد كلما طلبت الرجوع إلى الطائرة
    var top: Int
    var bottom: Int

    static func setup(_ w: Airway, _ f: Flight) -> String {
        func cut(_ x: Double) -> Double { (x * 100_000).rounded() / 100_000 }
        func end(_ s: Airway.Spot, _ name: String, _ code: String, _ at: Double) -> [String: Any] {
            var o: [String: Any] = ["name": name, "lat": cut(s.lat), "lon": cut(s.lon)]
            // المدرج له اتجاهان: أقربهما إلى الطريق
            if let r = strips[code] { let d = abs((r - w.course(at) + 540).truncatingRemainder(dividingBy: 360) - 180); o["strip"] = d > 90 ? r + 180 : r }
            return o
        }
        let o: [String: Any] = [
            "a": end(w.a, f.fromCity, f.from, 0), "b": end(w.b, f.toCity, f.to, 1), "ltr": !Lingo.arabic,
            "line": (0...120).map { i -> [Double] in let k = Double(i) / 120, s = w.spot(k); return [cut(s.lat), cut(s.lon), w.height(w.minutes(k)).rounded()] },
            "places": Below.all.filter { $0.under < 900 }.map { ["name": $0.name, "lat": $0.spot.lat, "lon": $0.spot.lon, "kind": String($0.kind.rawValue), "under": $0.under, "see": $0.see] as [String: Any] }
        ]
        return (try? JSONSerialization.data(withJSONObject: o)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
    /// اتجاه المدرج بالدرجات، فتقف الطائرة عليه كما تقف
    private static let strips: [String: Double] = ["BLQ": 117, "TUN": 9, "DJE": 92, "NBE": 54, "MIR": 74, "VRN": 44, "BGY": 104, "MXP": 173, "VCE": 43, "FCO": 163, "ALG": 91]

    /// pure: المكان كله حساب بالوقت، فتُقلع وتهبط على خط المدرج. وإذا أعطانا القمر مكانًا رسمناه كما هو
    static func now(_ p: Airway.Place, clock: Date, air: Bool, pure: Bool = false) -> String {
        let pitch = p.phase == .climb ? 7.0 : p.phase == .descent ? -2.5 : p.phase == .cruise ? 1.5 : 0
        return "{lat:\(p.spot.lat),lon:\(p.spot.lon),h:\(p.height),course:\(p.course),done:\(p.done),air:\(air),real:\(p.real),pure:\(pure),pitch:\(pitch),clock:\((clock.timeIntervalSince1970 * 1000).rounded())}"
    }
    static func trail(_ l: [Trail.Dot]) -> String { l.count < 3 ? "null" : "[" + l.map { "[\($0.lat),\($0.lon),\($0.h),\($0.t * 1000)]" }.joined(separator: ",") + "]" }
}

/// الكرة الأرضية نفسها: صفحة مرسومة بالمعالج الرسومي، تعمل من داخل التطبيق
struct EarthWeb: UIViewRepresentable {
    let plan: EarthPlan
    @Binding var ready: Bool
    @Binding var free: Bool

    /// أول مرة تفتحها تنزل من الفضاء إلى طريقك. بعدها تفتح مباشرة
    private static var fresh = true

    func makeCoordinator() -> Hand { Hand(self) }
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration(), h = context.coordinator
        c.websiteDataStore = .nonPersistent()
        c.setURLSchemeHandler(EarthDesk(), forURLScheme: EarthDesk.name)
        c.userContentController.add(Weak(h), name: "khazna")
        let v = WKWebView(frame: .zero, configuration: c), night = UIColor(red: 10 / 255, green: 23 / 255, blue: 48 / 255, alpha: 1)
        v.isOpaque = false; v.backgroundColor = night; v.scrollView.backgroundColor = night
        v.scrollView.isScrollEnabled = false; v.scrollView.contentInsetAdjustmentBehavior = .never
        v.navigationDelegate = h
        h.view = v
        v.load(URLRequest(url: EarthDesk.home))
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.push()
    }

    @MainActor
    final class Hand: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: EarthWeb
        weak var view: WKWebView?
        private var up = false
        private var sent: EarthPlan?
        init(_ p: EarthWeb) { parent = p }

        /// نرسل ما تغيّر وحده
        func push() {
            guard up, let view else { return }
            let p = parent.plan
            guard let old = sent else {
                sent = p
                let intro = EarthWeb.fresh && p.look == .route ? 2300 : 0
                EarthWeb.fresh = false
                view.evaluateJavaScript("Earth.setup(Object.assign(\(p.setup),{view:'\(p.look.rawValue)',intro:\(intro),room:{top:\(p.top),bottom:\(p.bottom)}}));Earth.ends(\(Self.quote(p.ends[0])),\(Self.quote(p.ends[1])));Earth.now(Object.assign(\(p.now),{trail:\(p.trail),jump:true}))")
                return
            }
            guard old != p else { return }
            sent = p
            var js = ""
            if old.setup != p.setup { sent = nil; push(); return }
            if old.top != p.top || old.bottom != p.bottom { js += "Earth.room(\(p.top),\(p.bottom));" }
            if old.ends != p.ends { js += "Earth.ends(\(Self.quote(p.ends[0])),\(Self.quote(p.ends[1])));" }
            if old.trail != p.trail { js += "Earth.trail(\(p.trail));" }
            if old.now != p.now { js += "Earth.now(\(p.now));" }
            if old.look != p.look { js += "Earth.view('\(p.look.rawValue)');" } else if old.home != p.home { js += "Earth.home();" }
            view.evaluateJavaScript(js)
        }
        private static func quote(_ s: String) -> String { (try? JSONEncoder().encode(s)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\"" }

        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard let o = m.body as? [String: Any] else { return }
            if o["up"] != nil { up = true; sent = nil; push() }
            if o["ready"] != nil { parent.ready = true }
            if let f = o["free"] as? Bool, parent.free != f { parent.free = f }
            if o["lost"] != nil { again() }
        }
        private func again() { up = false; sent = nil; view?.load(URLRequest(url: EarthDesk.home)) }
        /// أغلق النظام الصفحة ليوفّر الذاكرة ونحن في الخلفية
        func webViewWebContentProcessDidTerminate(_ v: WKWebView) { again() }
    }
    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var to: Hand?
        init(_ h: Hand) { to = h }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { to?.userContentController(c, didReceive: m) }
    }
}

/// صورة صغيرة لطريق الرحلة من القمر الصناعي، لأبواب السفر
struct EarthShot: View {
    let way: Airway
    var done: Double?               // أين الطائرة على الطريق. فارغ: لم تقلع
    /// كم يبقى فارغًا تحت الطريق للكتابة
    var foot: CGFloat = 40
    @State private var picture: UIImage?

    private struct Frame { var o: CGPoint; var k: CGFloat; func pt(_ s: Airway.Spot) -> CGPoint { let m = EarthShot.flat(s); return CGPoint(x: (m.x - o.x) * k, y: (m.y - o.y) * k) } }
    /// من صفر إلى واحد على خريطة العالم المعروفة
    nonisolated private static func flat(_ s: Airway.Spot) -> CGPoint { let la = s.lat * .pi / 180; return CGPoint(x: (s.lon + 180) / 360, y: (1 - asinh(tan(la)) / .pi) / 2) }
    private func frame(_ z: CGSize) -> Frame {
        let a = Self.flat(way.a), b = Self.flat(way.b), w = max(abs(a.x - b.x), 0.0006), h = max(abs(a.y - b.y), 0.0006), open = max(30, z.height - foot)
        let k = min(z.width * 0.56 / w, (open - 26) / h)
        return Frame(o: CGPoint(x: (a.x + b.x) / 2 - z.width / 2 / k, y: (a.y + b.y) / 2 - (open / 2 + 2) / k), k: k)
    }

    var body: some View {
        GeometryReader { g in
            let f = frame(g.size), a = f.pt(way.a), b = f.pt(way.b)
            ZStack {
                Color(red: 0.05, green: 0.12, blue: 0.25)
                if let picture = picture ?? Self.kept[Self.key(way, g.size, foot)] { Image(uiImage: picture).resizable().frame(width: g.size.width, height: g.size.height).transition(.opacity) }
                Path { p in p.move(to: a); p.addLine(to: b) }.stroke(.white.opacity(0.95), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.5, 5]))
                if let done { Path { p in p.move(to: a); p.addLine(to: f.pt(way.spot(done))) }.stroke(Color(red: 1, green: 0.82, blue: 0.42), style: StrokeStyle(lineWidth: 2.6, lineCap: .round)) }
                ForEach(0..<2, id: \.self) { i in Circle().fill(Color(red: 1, green: 0.82, blue: 0.42)).frame(width: 7).overlay { Circle().strokeBorder(.white, lineWidth: 1.4) }.position(i == 0 ? a : b) }
                Image(systemName: "airplane").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 2, y: 1)
                    .rotationEffect(.degrees(way.course(done ?? 0.5) - 90)).position(f.pt(way.spot(done ?? 0.5)))
            }
            .task(id: g.size) { await load(g.size) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private static var kept: [String: UIImage] = [:]
    static func drop() { kept = [:] }
    private static func key(_ w: Airway, _ z: CGSize, _ foot: CGFloat) -> String { "\(w.a) \(w.b) \(Int(z.width))x\(Int(z.height)) \(Int(foot))" }
    private func load(_ z: CGSize) async {
        if let p = Self.kept[Self.key(way, z, foot)] { picture = p; return }
        await make(z, .userInitiated)
        withAnimation(.easeOut(duration: 0.25)) { picture = Self.kept[Self.key(way, z, foot)] }
    }
    /// يرسمها قبل أن تُطلب، فتكبر من بابها جاهزة
    func warm(_ z: CGSize) async { if Self.kept[Self.key(way, z, foot)] == nil { await make(z, .utility) } }
    private func make(_ z: CGSize, _ hurry: TaskPriority) async {
        guard z.width > 10, z.height > 10 else { return }
        let f = frame(z), im = await Task.detached(priority: hurry) { Self.draw(o: f.o, k: f.k, size: z) }.value
        Self.kept[Self.key(way, z, foot)] = im
    }
    nonisolated private static func draw(o: CGPoint, k: CGFloat, size: CGSize) -> UIImage {
        let scale: CGFloat = 3, z = max(1, min(9, Int(log2(k * scale / 256).rounded(.up)))), n = CGFloat(1 << z), side = k / n
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale; format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { c in
            c.cgContext.interpolationQuality = .high
            for x in Int(floor(o.x * n))...Int(floor((o.x + size.width / k) * n)) {
                for y in max(0, Int(floor(o.y * n)))...min(Int(n) - 1, max(0, Int(floor((o.y + size.height / k) * n)))) {
                    let r = CGRect(x: (CGFloat(x) / n - o.x) * k, y: (CGFloat(y) / n - o.y) * k, width: side, height: side)
                    // الأدق إن وجد، وإلا جزء من الصورة الأوسع
                    for up in 0...z {
                        guard let d = EarthPack.shared.tile(z - up, x >> up, y >> up), let im = UIImage(data: d)?.cgImage else { continue }
                        let part = CGFloat(256 >> up), m = (1 << up) - 1
                        if let cut = im.cropping(to: CGRect(x: CGFloat(x & m) * part, y: CGFloat(y & m) * part, width: part, height: part)) { UIImage(cgImage: cut).draw(in: r.insetBy(dx: -0.17, dy: -0.17)) }
                        break
                    }
                }
            }
        }
    }
}
