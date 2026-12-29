import CoreLocation
import SwiftUI
import WebKit

/// المطار من فوق: مجسم فيه طريق المسافر من الباب إلى البوابة. المكاتب والبوابة تأتي من لوحة المطار وتتبدّل معها
struct Terminal: Equatable {
    var desk = ""           // الصف كما على اللافتة: A أو B أو C
    var desks = ""          // «15-17»
    var gate = 0
    var schengen = false

    /// عندنا رسم مطار بولونيا وحده
    static func has(_ code: String) -> Bool { code == "BLQ" }

    init(_ up: Upcoming, _ s: FlightState) {
        if let m = s.desks.firstMatch(of: #/^([ABC])([0-9]{1,3}(?:-[0-9]{1,3})?)$/#) { desk = String(m.1); desks = String(m.2) }
        gate = Int(s.gate.filter(\.isNumber)) ?? 0
        if !(1...24).contains(gate) { gate = 0 }
        // البوابات 17 إلى 24 خلف ختم الجواز، فلا يصلها إلا من مرّ به
        schengen = Self.schengen(up.flight.end?.tz.identifier ?? "") && gate < 17
    }

    /// رحلة داخل منطقة شنغن لا يُختم فيها الجواز. نعرفها من توقيت مدينة الوصول
    static func schengen(_ zone: String) -> Bool { zones.contains(zone) }
    private static let zones: Set<String> = Set(["Amsterdam", "Andorra", "Athens", "Berlin", "Bratislava", "Brussels", "Bucharest", "Budapest", "Busingen", "Copenhagen", "Helsinki", "Lisbon", "Ljubljana", "Luxembourg", "Madrid", "Malta", "Mariehamn", "Monaco", "Oslo", "Paris", "Prague", "Riga", "Rome", "San_Marino", "Sofia", "Stockholm", "Tallinn", "Vaduz", "Vatican", "Vienna", "Vilnius", "Warsaw", "Zagreb", "Zurich"].map { "Europe/" + $0 } + ["Atlantic/Azores", "Atlantic/Canary", "Atlantic/Madeira", "Atlantic/Reykjavik"])

    /// كلام الصفحة بلغة التطبيق
    static func words(rail: Bool) -> String {
        var l = [
            "سلّم حقيبتك": L("سلّم حقيبتك"),
            "المكاتب %1$@ إلى %2$@، الصف %3$@": L("المكاتب %1$@ إلى %2$@، الصف %3$@"),
            "المكتب %1$@، الصف %2$@": L("المكتب %1$@، الصف %2$@"),
            "الصف %@": L("الصف %@"),
            "حولك: صرّاف آلي، وتغليف حقائب، ومقهى لا يغلق.": L("حولك: صرّاف آلي، وتغليف حقائب، ومقهى لا يغلق."),
            "اصعد السلّم": L("اصعد السلّم"),
            "ادخل واصعد السلّم": L("ادخل واصعد السلّم"),
            "السلّم الكهربائي إلى الطابق الأول": L("السلّم الكهربائي إلى الطابق الأول"),
            "المكاتب تظهر هنا حين يعلنها المطار": L("المكاتب تظهر هنا حين يعلنها المطار"),
            "بجانب السلّم فوق: مكتب صرف العملات.": L("بجانب السلّم فوق: مكتب صرف العملات."),
            "التفتيش": L("التفتيش"),
            "امشِ مع الواجهة حتى أجهزة التفتيش": L("امشِ مع الواجهة حتى أجهزة التفتيش"),
            "جهّز رمز بطاقة الصعود، فبه تفتح البوابات الآلية.": L("جهّز رمز بطاقة الصعود، فبه تفتح البوابات الآلية."),
            "در مع الممر حتى ختم الجواز": L("در مع الممر حتى ختم الجواز"),
            "اليسار لرحلات أوروبا، ليس طريقك": L("اليسار لرحلات أوروبا، ليس طريقك"),
            "جهّز الجواز وبطاقة الصعود معًا.": L("جهّز الجواز وبطاقة الصعود معًا."),
            "البوابة %@": L("البوابة %@"),
            "خذ اليسار بعد التفتيش": L("خذ اليسار بعد التفتيش"),
            "أمامك بعد التفتيش": L("أمامك بعد التفتيش"),
            "اعبر بين المحلات، والبوابة على يسارك": L("اعبر بين المحلات، والبوابة على يسارك"),
            "في هذه الصالة: السوق الحرة ومطاعم وشواحن.": L("في هذه الصالة: السوق الحرة ومطاعم وشواحن."),
            "في هذه الصالة: محلات وشواحن، وركن للأطفال عند البوابة %@.": L("في هذه الصالة: محلات وشواحن، وركن للأطفال عند البوابة %@."),
            "اتبع اللافتات إليها بعد ختم الجواز": L("اتبع اللافتات إليها بعد ختم الجواز"),
            "بوابتك بين %1$@ و%2$@": L("بوابتك بين %1$@ و%2$@"),
            "تضيء هنا حين يعلنها المطار": L("تضيء هنا حين يعلنها المطار"),
            "ليس طريقك": L("ليس طريقك"),
            "البوابات %1$@ إلى %2$@": L("البوابات %1$@ إلى %2$@"),
            "المدخل": L("المدخل"),
            "التسجيل %@": L("التسجيل %@"),
            "التسجيل": L("التسجيل"),
            "مقهى 24 ساعة": L("مقهى 24 ساعة"),
            "ختم الجوازات": L("ختم الجوازات"),
            "محلات ومطاعم": L("محلات ومطاعم"),
            "صالة الأعمال": L("صالة الأعمال"),
            "طريقك من الباب إلى البوابة": L("طريقك من الباب إلى البوابة"),
            "نحو %@ دقائق مشيًا دون الطوابير. الرمادي ليس طريقك.": L("نحو %@ دقائق مشيًا دون الطوابير. الرمادي ليس طريقك."),
            "من القطار المعلّق يوصلك ممر مغطّى إلى الطابق الأول. تسليم الحقيبة في الطابق الأرضي.": L("من القطار المعلّق يوصلك ممر مغطّى إلى الطابق الأول. تسليم الحقيبة في الطابق الأرضي."),
            "ابدأ": L("ابدأ"),
            "المطار كله": L("المطار كله"),
            "التالي": L("التالي"),
            "الطريق والأثاث تقريبيان داخل القاعات. المبنى © أوبن ستريت ماب": L("الطريق والأثاث تقريبيان داخل القاعات. المبنى © أوبن ستريت ماب")
        ]
        l.merge(finder) { a, _ in a }
        let j = (try? JSONSerialization.data(withJSONObject: l)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        return "{lang:'\(Lingo.code)',ltr:\(!Lingo.arabic),rail:\(rail),words:\(j)}"
    }

    private static var finder: [String: String] {
        [
            "أقرب حمام": L("أقرب حمام"),
            "حمام": L("حمام"),
            "أقرب ماء": L("أقرب ماء"),
            "ماء": L("ماء"),
            "أقرب شاحن": L("أقرب شاحن"),
            "شاحن": L("شاحن"),
            "أقرب مقهى": L("أقرب مقهى"),
            "مقهى": L("مقهى"),
            "أقرب مطعم": L("أقرب مطعم"),
            "مطعم": L("مطعم"),
            "أقرب محل": L("أقرب محل"),
            "محلات": L("محلات"),
            "أقرب صرّاف آلي": L("أقرب صرّاف آلي"),
            "صرّاف آلي": L("صرّاف آلي"),
            "صرف العملات": L("صرف العملات"),
            "صرف عملات": L("صرف عملات"),
            "أقرب مصعد": L("أقرب مصعد"),
            "مصعد": L("مصعد"),
            "الصيدلية": L("الصيدلية"),
            "صيدلية": L("صيدلية"),
            "ركن الأطفال": L("ركن الأطفال"),
            "أطفال": L("أطفال"),
            "مكتب المعلومات": L("مكتب المعلومات"),
            "معلومات": L("معلومات"),
            "مساعدة المسافرين": L("مساعدة المسافرين"),
            "مساعدة": L("مساعدة"),
            "الإسعاف": L("الإسعاف"),
            "إسعاف": L("إسعاف"),
            "تغليف الحقائب": L("تغليف الحقائب"),
            "تغليف حقائب": L("تغليف حقائب"),
            "الحقائب الكبيرة": L("الحقائب الكبيرة"),
            "حقائب كبيرة": L("حقائب كبيرة"),
            "التاكسي": L("التاكسي"),
            "تاكسي": L("تاكسي"),
            "الحافلات": L("الحافلات"),
            "حافلة": L("حافلة"),
            "القطار المعلّق": L("القطار المعلّق"),
            "القبلة": L("القبلة"),
            "جنوب شرق، %@ درجة من الشمال": L("جنوب شرق، %@ درجة من الشمال"),
            "أنت تستقبلها الآن": L("أنت تستقبلها الآن"),
            "در يمينًا %@ درجة": L("در يمينًا %@ درجة"),
            "در يسارًا %@ درجة": L("در يسارًا %@ درجة"),
            "خريطة المطار لا تذكر مصلّى. اسأل مكتب المعلومات في الطابق الأرضي.": L("خريطة المطار لا تذكر مصلّى. اسأل مكتب المعلومات في الطابق الأرضي."),
            "الطابق الأرضي": L("الطابق الأرضي"),
            "الطابق الأول، قبل التفتيش": L("الطابق الأول، قبل التفتيش"),
            "بعد التفتيش": L("بعد التفتيش"),
            "بعد ختم الجواز": L("بعد ختم الجواز"),
            "نحو %1$@ م، %2$@. %3$@": L("نحو %1$@ م، %2$@. %3$@"),
            "دقيقة مشيًا": L("دقيقة مشيًا"),
            "دقيقتان مشيًا": L("دقيقتان مشيًا"),
            "%@ دقائق مشيًا": L("%@ دقائق مشيًا"),
            "انزل بالسلّم أو المصعد إلى الطابق الأرضي.": L("انزل بالسلّم أو المصعد إلى الطابق الأرضي."),
            "اصعد بالسلّم أو المصعد إلى الطابق الأول.": L("اصعد بالسلّم أو المصعد إلى الطابق الأول."),
            "مكانها قبل التفتيش، فادخلها قبل أن تعبر.": L("مكانها قبل التفتيش، فادخلها قبل أن تعبر."),
            "وغيره في المطار: %@": L("وغيره في المطار: %@"),
            "ليس في الجهة التي أنت فيها. ارجع خطوة لتجده.": L("ليس في الجهة التي أنت فيها. ارجع خطوة لتجده."),
            "من هنا": L("من هنا"),
            "أنت هنا تقريبًا": L("أنت هنا تقريبًا"),
            "طريقي": L("طريقي"),
        ]
    }

    var script: String { "{arabic:\(phoneUsesArabicDigits),desk:'\(desk)',desks:'\(desks)',gate:\(gate),schengen:\(schengen),extra:62}" }
}

struct AirportMap: View {
    @EnvironmentObject private var vault: Vault
    @ObservedObject private var day = FlightDay.shared
    @StateObject private var here = Whereabouts()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.leave) private var leave
    let up: Upcoming
    @State private var ready = false
    @State private var code = false

    private var state: FlightState { (day.next?.key == up.key ? day.live : Live()).state(up) }
    private var plan: Terminal { Terminal(up, state) }
    private var doc: Doc? { vault.docs.first { $0.id == up.doc } }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Color(red: 20 / 255, green: 24 / 255, blue: 30 / 255).ignoresSafeArea()
                TerminalWeb(plan: plan, rail: up.rail != nil, me: here.script, ready: $ready).opacity(ready ? 1 : 0).animation(.easeOut(duration: 0.35), value: ready).ignoresSafeArea()
                ZStack { if !ready { Color.clear.overlay { Image("Terminal").resizable().scaledToFill() }.clipped().ignoresSafeArea().transition(.opacity) } }.animation(.easeOut(duration: 0.4), value: ready).allowsHitTesting(false).accessibilityHidden(true)
                strip
            }
            .navigationTitle(L("مطار %@", up.flight.fromCity)).navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar).toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { if let leave { leave() } else { dismiss() } } } }
        }
        .preference(key: PageReady.self, value: ready)
        .preferredColorScheme(.dark)
        .task { await day.refresh() }
        .onAppear { here.start(); UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { here.stop(); UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $code) { if let doc { CodeSheet(doc: doc) } }
    }

    /// تذكرتك فوق الخريطة: ما تُسأل عنه في كل خطوة، ورمزها بلمسة
    private var strip: some View {
        let s = state, z = up.flight.start?.tz, has = doc?.codes?.isEmpty == false
        return Button { if has { tap(); code = true } } label: {
            HStack(spacing: 0) {
                cell(L("البوابة"), s.gate.isEmpty ? L("لم تُعلن") : ltr(digits(s.gate)))
                cell(L("الصعود"), hourText(s.board, z))
                cell(L("تحرّك قبل"), hourText(s.board.addingTimeInterval(-FlightNow.walk), z))
                if !s.seat.isEmpty { cell(L("المقعد"), ltr(digits(s.seat))) }
                if has { Image(systemName: "qrcode").font(.system(size: 24, weight: .medium)).frame(width: 46).accessibilityLabel(L("رمز الصعود")) }
            }
            .foregroundStyle(.white)
            .padding(.vertical, 9).padding(.horizontal, 6)
            .background(Color(red: 27 / 255, green: 33 / 255, blue: 41 / 255).opacity(0.94), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12).padding(.top, 2)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine).accessibilityAddTraits(has ? .isButton : []).accessibilityIdentifier("airport-ticket")
    }
    private func cell(_ a: String, _ b: String) -> some View {
        VStack(spacing: 1) { Text(a).font(.caption2).foregroundStyle(.white.opacity(0.66)); Text(b).font(.subheadline.weight(.bold)).monospacedDigit() }
            .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
    }
}

/// مكانك داخل المطار، واتجاه الهاتف للقبلة. يعمل والصفحة مفتوحة فقط، ولا يُحفظ
@MainActor
final class Whereabouts: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var script = ""
    private var mgr: CLLocationManager?
    private var place: CLLocation?
    private var turn = -1.0

    func start() {
        guard mgr == nil, !Demo.on else { return }
        let m = CLLocationManager()
        guard m.authorizationStatus == .authorizedAlways || m.authorizationStatus == .authorizedWhenInUse else { return }
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyBest
        m.headingFilter = 4
        m.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { m.startUpdatingHeading() }
        mgr = m
    }
    func stop() { mgr?.stopUpdatingLocation(); mgr?.stopUpdatingHeading(); mgr = nil }

    /// بالأمتار من وسط المبنى، كما في المجسم
    private func tell() {
        var l: [String] = []
        if let p = place, p.horizontalAccuracy >= 0, abs(p.timestamp.timeIntervalSinceNow) < 60 {
            let x = (p.coordinate.longitude - 11.2931843) * 79340, y = (p.coordinate.latitude - 44.5298) * 111_132
            if abs(x) < 240, abs(y) < 240 { l = ["x:\(Int(x.rounded()))", "y:\(Int(y.rounded()))", "r:\(Int(p.horizontalAccuracy.rounded()))"] }
        }
        let s = "{" + (l + ["a:\(Int(turn.rounded()))"]).joined(separator: ",") + "}"
        if s != script { script = s }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { Task { @MainActor in self.place = l.last; self.tell() } }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateHeading h: CLHeading) {
        let a = h.trueHeading >= 0 ? h.trueHeading : h.magneticHeading
        Task { @MainActor in self.turn = a; self.tell() }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
}

private struct TerminalWeb: UIViewRepresentable {
    let plan: Terminal
    let rail: Bool
    let me: String
    @Binding var ready: Bool

    func makeCoordinator() -> Hand { Hand(self) }
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration(), h = context.coordinator
        c.websiteDataStore = .nonPersistent()
        c.userContentController.add(Weak(h), name: "khazna")
        let v = WKWebView(frame: .zero, configuration: c)
        v.isOpaque = false; v.backgroundColor = .clear; v.scrollView.backgroundColor = .clear
        v.scrollView.isScrollEnabled = false; v.scrollView.contentInsetAdjustmentBehavior = .never
        v.navigationDelegate = h
        h.view = v
        h.load()
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {
        let h = context.coordinator
        h.parent = self
        if ready, h.told != me, !me.isEmpty { h.told = me; v.evaluateJavaScript("Khazna.you(\(me))") }
        guard h.shown != plan else { return }
        h.shown = plan
        if ready { v.evaluateJavaScript("Khazna.update(\(plan.script))") } else { h.load() }
    }

    @MainActor
    final class Hand: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: TerminalWeb
        var shown: Terminal?
        var told = ""
        weak var view: WKWebView?
        init(_ p: TerminalWeb) { parent = p }

        func load() {
            guard let view, let u = Bundle.main.url(forResource: "terminal", withExtension: "html") else { return }
            shown = parent.plan
            let c = view.configuration.userContentController
            c.removeAllUserScripts()
            c.addUserScript(WKUserScript(source: "window.KHAZNA=" + parent.plan.script + ";window.KHAZNA_TEXT=" + Terminal.words(rail: parent.rail), injectionTime: .atDocumentStart, forMainFrameOnly: true))
            view.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
        }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { parent.ready = true }
        /// أغلق النظام الصفحة ليوفّر الذاكرة ونحن في الخلفية
        func webViewWebContentProcessDidTerminate(_ v: WKWebView) { load() }
    }
    /// المتصفح يمسك من يستمع إليه بقوة، فنعطيه وسيطًا
    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var to: Hand?
        init(_ h: Hand) { to = h }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { to?.userContentController(c, didReceive: m) }
    }
}
