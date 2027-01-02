import SwiftUI

// الحركة في خزنة: ما تلمسه يستجيب في لحظته، وما تفتحه يخرج من مكانه ويرجع إليه

/// ينضغط تحت إصبعك ويرجع
struct Squeeze: ButtonStyle {
    var by: CGFloat = 0.97
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .scaleEffect(c.isPressed ? by : 1)
            .animation(c.isPressed ? .easeOut(duration: 0.11) : .spring(duration: 0.44, bounce: 0.52), value: c.isPressed)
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
    /// كم ننتظر الصفحة والصورة ظاهرة، بالثواني
    var patience = 0.9
    /// الصفحة نفسها تكبر من الباب وهي حيّة، والصورة ليست إلا غطاء حتى ترسم أول إطار
    var alive = false
    let done: () -> Void
    @ViewBuilder let art: Art
    @ViewBuilder let page: Page

    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var open = false         // الصورة تملأ الشاشة
    @State private var shown = false        // الصفحة ظاهرة والصورة ذابت
    @State private var full = false         // انتهى الكبر
    @State private var born = false         // الصفحة نفسها بدأت خلف الصورة
    @State private var ready = false
    @State private var long = false         // طال الانتظار: دائرة صغيرة على الصورة
    @State private var going = false

    var body: some View {
        GeometryReader { g in
            let i = g.safeAreaInsets
            let all = CGSize(width: g.size.width + i.leading + i.trailing, height: g.size.height + i.top + i.bottom)
            let r = open ? CGRect(origin: .zero, size: all) : from
            ZStack {
                Color.black.opacity(open ? 0.45 : 0).ignoresSafeArea()
                if born {
                    if alive {
                        page.environment(\.leave, leave).frame(width: all.width, height: all.height)
                            .scaleEffect(max(r.width / max(1, all.width), r.height / max(1, all.height)))
                            .frame(width: r.width, height: r.height)
                            .clipShape(RoundedRectangle(cornerRadius: open ? 0 : 20, style: .continuous))
                            .position(x: r.midX, y: r.midY)
                            .ignoresSafeArea()
                            .allowsHitTesting(full && !going)
                            .onPreferenceChange(PageReady.self) { v in if v { ready = true } }
                    } else {
                        page.environment(\.leave, leave).opacity(shown ? 1 : 0.001).allowsHitTesting(shown)
                            .onPreferenceChange(PageReady.self) { v in if v { ready = true } }
                    }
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
                if long, !shown, !going { ProgressView().controlSize(.regular).tint(.white).padding(13).background(.black.opacity(0.35), in: Circle()).transition(.opacity).allowsHitTesting(false) }
            }
            .environment(\.layoutDirection, Lingo.flow)
        }
        .task { await enter() }
        .onChange(of: ready) { _, _ in reveal() }
        .onChange(of: full) { _, _ in reveal() }
    }

    private func enter() async {
        if alive {
            born = true                         // جاهزة خلف الشاشة، فتظهر في الباب نفسه وهو يكبر
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.62, bounce: 0.06)) { open = true }
            try? await Task.sleep(for: .seconds(calm ? 0.2 : 0.45))
            full = true
            try? await Task.sleep(for: .seconds(0.9))
            if !ready { withAnimation(.easeOut(duration: 0.25)) { long = true } }
            try? await Task.sleep(for: .seconds(patience))
            ready = true
            return
        }
        withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.46, bounce: 0.08)) { open = true }
        // الصفحة ثقيلة: تبدأ حين تكاد الصورة تملأ الشاشة، فلا تتعثر الحركة
        try? await Task.sleep(for: .seconds(calm ? 0.1 : 0.34))
        born = true
        try? await Task.sleep(for: .seconds(0.1))
        full = true
        // لا ننتظر الصفحة طويلًا: تظهر ولو لم تكتمل، فزر الإغلاق فيها
        try? await Task.sleep(for: .seconds(min(0.9, patience)))
        if patience > 0.9 {
            if !ready { withAnimation(.easeOut(duration: 0.25)) { long = true } }
            try? await Task.sleep(for: .seconds(patience - 0.9))
        }
        ready = true
    }
    private func reveal() {
        guard full || alive, ready, !shown, !going else { return }
        withAnimation(.easeInOut(duration: alive ? 0.24 : 0.38)) { shown = true }
    }
    private func leave() {
        guard !going else { return }
        going = true
        // الصفحة الحيّة ترجع إلى بابها كما خرجت منه، والصورة تحل محلها في آخر الطريق
        withAnimation(alive ? .easeIn(duration: 0.22).delay(0.1) : .easeOut(duration: 0.15)) { shown = false }
        Task {
            if !alive { try? await Task.sleep(for: .seconds(0.13)) }
            withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.40, bounce: 0.10)) { open = false }
            try? await Task.sleep(for: .seconds(calm ? 0.2 : 0.36))
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { done() }
        }
    }
}

/// ما تحت الوثيقة يصعد إلى مكانه جزءًا بعد جزء، والفرق يصغر كلما نزلت
struct Cascade: ViewModifier {
    let turn: Int
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .offset(y: on || calm ? 0 : 30 + CGFloat(turn) * 12)
            .scaleEffect(on || calm ? 1 : 0.965, anchor: .top)
            .opacity(on ? 1 : 0)
            .onAppear { withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.50, bounce: 0.20).delay([0, 0.055, 0.095, 0.125][min(turn, 3)])) { on = true } }
    }
}

extension View {
    /// الزر الذي تخرج منه الصفحة، والصفحة التي تكبر منه وترجع إليه. في الهواتف الأقدم تصعد من أسفل كالمعتاد
    @ViewBuilder func source(of id: String?, in space: Namespace.ID, round: CGFloat) -> some View {
        if #available(iOS 18.0, *), let id { matchedTransitionSource(id: id, in: space) { $0.clipShape(RoundedRectangle(cornerRadius: round, style: .continuous)) } } else { self }
    }
    @ViewBuilder func grown(from id: String?, in space: Namespace.ID) -> some View {
        if #available(iOS 18.0, *), let id, !Demo.still { navigationTransition(.zoom(sourceID: id, in: space)) } else { self }
    }
}

/// لمعة تعبر الغلاف مرة حين يستقر أمامك
struct Gleam: ViewModifier {
    let run: Int
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var live = false
    func body(content: Content) -> some View {
        content
            .overlay { if live { Sweep().blendMode(.plusLighter).mask { content }.allowsHitTesting(false).accessibilityHidden(true) } }
            .onChange(of: run) { _, _ in
                guard !calm, !Demo.still, !live else { return }
                live = true
                Task { try? await Task.sleep(for: .seconds(0.95)); live = false }
            }
    }
    private struct Sweep: View {
        @State private var on = false
        var body: some View {
            GeometryReader { g in
                LinearGradient(colors: [.clear, .white.opacity(0.05), .white.opacity(0.34), .white.opacity(0.05), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: g.size.width * 0.5, height: g.size.height * 1.6).rotationEffect(.degrees(18))
                    .position(x: on ? g.size.width * 1.4 : -g.size.width * 0.4, y: g.size.height / 2)
            }
            .environment(\.layoutDirection, .leftToRight)
            .onAppear { withAnimation(.easeInOut(duration: 0.85)) { on = true } }
        }
    }
}
