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
                Color(red: 58 / 255, green: 4 / 255, blue: 10 / 255)
                TerminalWeb(plan: plan, ready: $ready).opacity(ready ? 1 : 0).animation(.easeOut(duration: 0.35), value: ready)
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
            c.addUserScript(WKUserScript(source: "window.KHAZNA=" + parent.plan.script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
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
                LinearGradient(colors: [.clear, Color(red: 58 / 255, green: 4 / 255, blue: 10 / 255).opacity(0.92)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("طريقك في المطار")).font(.headline).foregroundStyle(Gold.ink)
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
