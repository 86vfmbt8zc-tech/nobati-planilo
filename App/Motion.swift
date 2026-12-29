import SwiftUI

// الحركة في خزنة: ما تلمسه يستجيب في لحظته، وما تفتحه يخرج من مكانه ويرجع إليه

/// ينضغط تحت إصبعك ويرجع
struct Squeeze: ButtonStyle {
    var by: CGFloat = 0.97
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .scaleEffect(c.isPressed ? by : 1)
            .animation(c.isPressed ? .easeOut(duration: 0.11) : .spring(duration: 0.32, bounce: 0.34), value: c.isPressed)
    }
}

/// بطاقات أول شاشة ترتفع إلى أماكنها، واحدة خلف أخرى، مرة عند فتح التطبيق
struct Rise: ViewModifier {
    let up: Bool
    let turn: Int
    var from: CGFloat = 54
    @Environment(\.accessibilityReduceMotion) private var calm
    func body(content: Content) -> some View {
        content
            .offset(y: up || calm ? 0 : from + CGFloat(min(turn, 7)) * 9)
            .opacity(up ? 1 : 0)
            .animation(.spring(duration: 0.52, bounce: 0.16).delay(Double(min(turn, 7)) * 0.032), value: up)
    }
}

extension EnvironmentValues {
    /// يغلق صفحة خرجت من مكانها، فترجع إليه. فارغ: صفحة عادية
    var leave: (() -> Void)? {
        get { self[LeaveKey.self] }
        set { self[LeaveKey.self] = newValue }
    }
}
private struct LeaveKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }

/// الصفحة تقول إنها جهزت، فتذوب الصورة التي كبرت فوقها
struct PageReady: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// صورة الباب تكبر من مكانها حتى تملأ الشاشة، ثم تظهر الصفحة نفسها. وعند الإغلاق ترجع كما خرجت
struct Grow<Art: View, Page: View>: View {
    let from: CGRect
    let done: () -> Void
    @ViewBuilder let art: Art
    @ViewBuilder let page: Page

    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var open = false         // الصورة تملأ الشاشة
    @State private var shown = false        // الصفحة ظاهرة والصورة ذابت
    @State private var full = false         // انتهى الكبر
    @State private var born = false         // الصفحة نفسها بدأت خلف الصورة
    @State private var ready = false
    @State private var going = false

    var body: some View {
        GeometryReader { g in
            let i = g.safeAreaInsets
            let all = CGSize(width: g.size.width + i.leading + i.trailing, height: g.size.height + i.top + i.bottom)
            let r = open ? CGRect(origin: .zero, size: all) : from
            ZStack {
                Color.black.opacity(open ? 0.45 : 0).ignoresSafeArea()
                if born {
                    page.environment(\.leave, leave).opacity(shown ? 1 : 0.001).allowsHitTesting(shown)
                        .onPreferenceChange(PageReady.self) { v in if v { ready = true } }
                }
                art.frame(width: all.width, height: all.height)
                    .scaleEffect(max(r.width / max(1, all.width), r.height / max(1, all.height)))
                    .frame(width: r.width, height: r.height)
                    .clipShape(RoundedRectangle(cornerRadius: open ? 0 : 20, style: .continuous))
                    .position(x: r.midX, y: r.midY)
                    .environment(\.layoutDirection, .leftToRight)
                    .opacity(shown ? 0 : calm && !open ? 0 : 1)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .environment(\.layoutDirection, Lingo.flow)
        }
        .task { await enter() }
        .onChange(of: ready) { _, _ in reveal() }
        .onChange(of: full) { _, _ in reveal() }
    }

    private func enter() async {
        withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.46, bounce: 0.08)) { open = true }
        // الصفحة ثقيلة: تبدأ حين تكاد الصورة تملأ الشاشة، فلا تتعثر الحركة
        try? await Task.sleep(for: .seconds(calm ? 0.1 : 0.34))
        born = true
        try? await Task.sleep(for: .seconds(0.1))
        full = true
        // لا ننتظر الصفحة طويلًا: تظهر ولو لم تكتمل، فزر الإغلاق فيها
        try? await Task.sleep(for: .seconds(0.9))
        ready = true
    }
    private func reveal() {
        guard full, ready, !shown, !going else { return }
        withAnimation(.easeOut(duration: 0.3)) { shown = true }
    }
    private func leave() {
        guard !going else { return }
        going = true
        withAnimation(.easeOut(duration: 0.15)) { shown = false }
        Task {
            try? await Task.sleep(for: .seconds(0.13))
            withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.40, bounce: 0.10)) { open = false }
            try? await Task.sleep(for: .seconds(calm ? 0.2 : 0.36))
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { done() }
        }
    }
}
