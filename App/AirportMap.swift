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
        let l = [
            "سلّم حقيبتك": L("سلّم حقيبتك"),
            "المكاتب %1$@ إلى %2$@، الصف %3$@": L("المكاتب %1$@ إلى %2$@، الصف %3$@"),
            "المكتب %1$@، الصف %2$@": L("المكتب %1$@، الصف %2$@"),
            "الصف %@": L("الصف %@"),
            "حولك: صيدلية، صرّاف آلي، ومقهى لا يغلق.": L("حولك: صيدلية، صرّاف آلي، ومقهى لا يغلق."),
            "اصعد السلّم": L("اصعد السلّم"),
            "ادخل واصعد السلّم": L("ادخل واصعد السلّم"),
            "السلّم الكهربائي إلى الطابق الأول": L("السلّم الكهربائي إلى الطابق الأول"),
            "المكاتب تظهر هنا حين يعلنها المطار": L("المكاتب تظهر هنا حين يعلنها المطار"),
            "بجانب السلّم فوق: مكتب صرف العملات.": L("بجانب السلّم فوق: مكتب صرف العملات."),
            "التفتيش": L("التفتيش"),
            "امشِ مع الواجهة حتى أجهزة التفتيش": L("امشِ مع الواجهة حتى أجهزة التفتيش"),
            "جهّز رمز بطاقة الصعود، فبه تفتح البوابات الآلية.": L("جهّز رمز بطاقة الصعود، فبه تفتح البوابات الآلية."),
            "خذ اليمين لختم الجواز": L("خذ اليمين لختم الجواز"),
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
        let j = (try? JSONSerialization.data(withJSONObject: l)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        return "{lang:'\(Lingo.code)',ltr:\(!Lingo.arabic),rail:\(rail),words:\(j)}"
    }

    var script: String { "{arabic:\(phoneUsesArabicDigits),desk:'\(desk)',desks:'\(desks)',gate:\(gate),schengen:\(schengen)}" }
}

struct AirportMap: View {
    @ObservedObject private var day = FlightDay.shared
    @Environment(\.dismiss) private var dismiss
    let up: Upcoming
    @State private var ready = false

    private var plan: Terminal { Terminal(up, (day.next?.key == up.key ? day.live : Live()).state(up)) }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 20 / 255, green: 24 / 255, blue: 30 / 255)
                TerminalWeb(plan: plan, rail: up.rail != nil, ready: $ready).opacity(ready ? 1 : 0).animation(.easeOut(duration: 0.35), value: ready)
                if !ready { ProgressView().tint(Gold.ink).controlSize(.large) }
            }
            .ignoresSafeArea()
            .navigationTitle(L("مطار %@", up.flight.fromCity)).navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar).toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
        .preferredColorScheme(.dark)
        .task { await day.refresh() }
    }
}

private struct TerminalWeb: UIViewRepresentable {
    let plan: Terminal
    let rail: Bool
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
        guard h.shown != plan else { return }
        h.shown = plan
        if ready { v.evaluateJavaScript("Khazna.update(\(plan.script))") } else { h.load() }
    }

    @MainActor
    final class Hand: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: TerminalWeb
        var shown: Terminal?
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

/// بطاقته في صفحة يوم السفر
struct AirportMapCard: View {
    let up: Upcoming
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            ZStack(alignment: .bottomLeading) {
                Image("Terminal").resizable().scaledToFill().frame(height: 168).frame(maxWidth: .infinity).clipped()
                LinearGradient(colors: [.clear, Color(red: 20 / 255, green: 24 / 255, blue: 30 / 255).opacity(0.94)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("طريقك في المطار")).font(.headline).foregroundStyle(.white)
                    Text(L("من الباب إلى البوابة خطوة بخطوة")).font(.subheadline).foregroundStyle(.white.opacity(0.82))
                }
                .padding(16)
            }
            .frame(height: 168)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("airport-map")
        .fullScreenCover(isPresented: $open) { AirportMap(up: up) }
    }
}
