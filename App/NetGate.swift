import SwiftUI

// الدخول إلى المواصلات: المربع ينفتح على الوادي كما يُرى من فوق براتو، بجباله الحقيقية،
// والطريق يمتد بقدر ما جهز من الخريطة، ثم تنفرج الجبال وننزل بينها إلى مكانك

/// ألوان المقدمة، على لباس الخريطة نفسه
struct NetHues {
    let top, low, peak, back, mid, near, road, line, ink: UInt32
    static func of(_ gown: String, dark: Bool) -> NetHues {
        switch gown {
        case "wax": .init(top: 0xF3E2BE, low: 0xE7C98F, peak: 0xFBF1DA, back: 0xD0A877, mid: 0x9C5B45, near: 0x4A1A16, road: 0x2C0E0C, line: 0xC4202A, ink: 0x4A1A16)
        case "gold": .init(top: 0x0A1230, low: 0x2B4A94, peak: 0xF3D48A, back: 0xB07F32, mid: 0x2A3F7C, near: 0x0A1230, road: 0x060B1E, line: 0xF0BB58, ink: 0xFFE7A6)
        case "dot": .init(top: 0x000000, low: 0x172226, peak: 0xF5F0E7, back: 0x58696E, mid: 0x26343A, near: 0x050708, road: 0x12181A, line: 0x2AB6D0, ink: 0xF5F0E7)
        case "paper": .init(top: 0xF3E7CF, low: 0xF0D9A6, peak: 0xFFFAF0, back: 0xE9B44C, mid: 0x2F6E9F, near: 0x1B4270, road: 0x102B4B, line: 0xD8563F, ink: 0x521E12)
        case "board": .init(top: 0x0F0F11, low: 0x2A2620, peak: 0xF2EAD4, back: 0x8C6A1E, mid: 0x3A3326, near: 0x0F0F11, road: 0x050506, line: 0xFFB400, ink: 0xF2EAD4)
        case "ice": .init(top: 0xDCEFFF, low: 0x9CCBEE, peak: 0xFFFFFF, back: 0xC2E0F6, mid: 0x6FA9D8, near: 0x1C4F86, road: 0x0E2F57, line: 0x7FD4FF, ink: 0x0A2A52)
        default: dark ? .init(top: 0x0A1430, low: 0x46659F, peak: 0xE3ECFB, back: 0x86A2CF, mid: 0x3E5A8E, near: 0x12203E, road: 0x0A1226, line: 0x4B86FF, ink: 0xFFFFFF)
            : .init(top: 0x9CC0EC, low: 0xE9F2FC, peak: 0xFFFFFF, back: 0xB7CAE5, mid: 0x6E8BB6, near: 0x2C4468, road: 0x1A2A45, line: 0x4B86FF, ink: 0x0D1B36)
        }
    }
    static func color(_ h: UInt32) -> Color { Color(red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
    static func blend(_ a: UInt32, _ b: UInt32, _ k: Double) -> Color {
        func c(_ s: UInt32) -> Double { (Double(a >> s & 255) * (1 - k) + Double(b >> s & 255) * k) / 255 }
        return Color(red: c(16), green: c(8), blue: c(0))
    }
}

/// جبل واحد: ارتفاعاته مقيسة من خريطة الارتفاعات، لا مرسومة
private struct Ridge: Shape {
    let h: [Double]
    let horizon: CGFloat, tall: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n = h.count - 1
        func at(_ i: Int) -> CGPoint { CGPoint(x: r.width * (CGFloat(i) / CGFloat(n) * 1.16 - 0.08), y: r.height * (horizon - CGFloat(h[i]) / 1000 * tall)) }
        p.move(to: CGPoint(x: at(0).x, y: r.height * 1.3))
        for i in 0...n { p.addLine(to: at(i)) }
        p.addLine(to: CGPoint(x: at(n).x, y: r.height * 1.3))
        p.closeSubpath()
        return p
    }
}

/// الطريق إلى الوادي: عريض تحت قدميك، خيط عند الجبال. والخط يمتد عليه بقدر ما جهز، والحافلة في رأسه
private struct Way: View, Animatable {
    var done: Double
    let hue: NetHues
    var animatableData: Double { get { done } set { done = newValue } }
    /// مكان نقطة من الطريق ونصف عرضه، من ٠ (تحتك) إلى ١ (عند الجبال)
    static func spot(_ t: Double, _ s: CGSize) -> (CGPoint, CGFloat) {
        let k = pow(1 - t, 1.7), y = 1.06 - 0.50 * (1 - pow(1 - t, 1.9))
        let x = 0.5 + 0.17 * sin(t * 5.4 + 0.5) * (0.30 + 0.9 * k) + 0.035 * t
        return (CGPoint(x: s.width * x, y: s.height * y), s.width * (0.006 + 0.17 * k))
    }
    private func band(_ b: Double, _ w: CGFloat, _ s: CGSize) -> Path {
        var l: [CGPoint] = [], r: [CGPoint] = []
        for i in 0...60 {
            let (c, h) = Self.spot(b * Double(i) / 60, s)
            l.append(CGPoint(x: c.x - h * w, y: c.y))
            r.append(CGPoint(x: c.x + h * w, y: c.y))
        }
        var p = Path()
        p.addLines(l + r.reversed())
        p.closeSubpath()
        return p
    }
    var body: some View {
        Canvas { g, s in
            g.fill(band(1, 1, s), with: .color(NetHues.color(hue.road)))
            let p = max(0.02, min(1, done))
            g.fill(band(p, 0.15, s), with: .color(NetHues.color(hue.line)))
            // الحافلة من خلفها، تصغر كلما ابتعدت
            let (c, h) = Self.spot(min(0.985, p), s), w = h * 1.05, t = w * 1.16
            guard w > 2 else { return }
            let x = c.x - w / 2, y = c.y - t
            func box(_ a: CGFloat, _ b: CGFloat, _ cw: CGFloat, _ ch: CGFloat, _ r: CGFloat) -> Path { Path(roundedRect: CGRect(x: x + w * a, y: y + t * b, width: w * cw, height: t * ch), cornerRadius: w * r, style: .continuous) }
            g.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.62, y: c.y - w * 0.10, width: w * 1.24, height: w * 0.22)), with: .color(.black.opacity(0.35)))
            g.fill(box(0, 0, 1, 1, 0.15), with: .color(NetHues.color(0xA9CF2F)))
            g.fill(box(0.10, 0.12, 0.80, 0.36, 0.07), with: .color(NetHues.color(0x17222C)))
            g.fill(box(0.05, 0.84, 0.90, 0.11, 0.04), with: .color(NetHues.color(0x4B5620)))
            g.fill(box(0.06, 0.58, 0.11, 0.17, 0.03), with: .color(NetHues.color(0xE2331F)))
            g.fill(box(0.83, 0.58, 0.11, 0.17, 0.03), with: .color(NetHues.color(0xE2331F)))
        }
    }
}

/// غابة على كتف الجبل القريب
private struct Firs: View {
    let hue: NetHues
    var body: some View {
        Canvas { g, s in
            var q: UInt64 = 71
            func r() -> Double { q = q &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Double(q >> 40) / Double(1 << 24) }
            for i in 0..<64 {
                let left = i % 2 == 0, u = r(), x = left ? u * 0.36 - 0.04 : 0.68 + u * 0.36
                let edge = left ? 1 - u : u
                let y = 0.665 + 0.26 * r() - edge * 0.075
                let h = s.height * (0.032 + 0.18 * (y - 0.58)) * (0.8 + 0.5 * r())
                let b = CGPoint(x: s.width * x, y: s.height * y)
                var p = Path()
                for k in 0..<3 {
                    let yy = b.y - h * (0.16 + 0.26 * CGFloat(k)), w = h * (0.22 - 0.05 * CGFloat(k))
                    p.move(to: CGPoint(x: b.x - w, y: yy))
                    p.addLine(to: CGPoint(x: b.x, y: yy - h * 0.44))
                    p.addLine(to: CGPoint(x: b.x + w, y: yy))
                    p.closeSubpath()
                }
                p.addRect(CGRect(x: b.x - h * 0.02, y: b.y - h * 0.17, width: h * 0.04, height: h * 0.19))
                g.fill(p, with: .color(NetHues.blend(hue.near, 0x000000, 0.12 + 0.28 * r())))
            }
        }
    }
}

/// ندف قليلة، يراها من ينتظر
private struct Flakes: View {
    let hue: NetHues
    var body: some View {
        TimelineView(.animation) { t in
            Canvas { g, s in
                let now = t.date.timeIntervalSinceReferenceDate, c = NetHues.color(hue.peak)
                for i in 0..<38 {
                    let n = Double(i), x = (n * 0.6180339887).truncatingRemainder(dividingBy: 1), d = 0.35 + 0.065 * Double(i * 7 % 11), v = 0.045 + 0.085 * d
                    let y = (now * v + x * 7).truncatingRemainder(dividingBy: 1.1) - 0.05, sway = sin(now * 0.7 + n) * 0.014, z = 1.3 + 2.6 * d
                    g.fill(Path(ellipseIn: CGRect(x: s.width * (x + sway), y: s.height * y, width: z, height: z)), with: .color(c.opacity(0.28 + 0.5 * d)))
                }
            }
        }
    }
}

/// المشهد كله. go: انفرج الوادي ومررنا
struct NetIntro: View {
    let hue: NetHues
    let done: Double
    let word: String
    let go: Bool
    let wide: Bool
    @Environment(\.accessibilityReduceMotion) private var calm

    // الجبال الأربعة من فوق تسّ نحو أورتلر: كل نقطة أعلى ما يُرى في اتجاهها
    private static let near: [Double] = [159, 128, 138, 127, 104, 68, 104, 144, 162, 180, 181, 176, 158, 137, 124, 106, 83, 115, 119, 106, 94, 79, 64, 45, 19, 0, 11, 40, 97, 131, 184, 226, 246, 273, 306, 338, 370, 403, 427, 450, 470, 491, 512, 544, 574, 611, 641, 679, 693]
    private static let mid: [Double] = [938, 962, 925, 943, 935, 926, 900, 883, 878, 871, 838, 811, 804, 819, 791, 764, 735, 708, 680, 676, 665, 649, 619, 588, 547, 506, 469, 429, 379, 328, 270, 221, 150, 157, 143, 114, 79, 110, 164, 210, 249, 293, 344, 394, 409, 400, 385, 371, 396]
    private static let back: [Double] = [989, 1000, 984, 967, 943, 918, 892, 876, 861, 856, 822, 783, 749, 714, 669, 623, 568, 513, 474, 451, 424, 457, 509, 499, 520, 557, 602, 653, 698, 659, 687, 674, 624, 576, 522, 498, 480, 436, 384, 324, 268, 224, 264, 311, 374, 417, 431, 451, 469]
    private static let peak: [Double] = [670, 656, 624, 605, 564, 521, 487, 472, 454, 450, 448, 490, 523, 554, 561, 583, 638, 659, 690, 739, 758, 773, 825, 846, 887, 871, 849, 819, 785, 761, 716, 716, 694, 674, 673, 645, 649, 669, 676, 665, 634, 641, 572, 532, 477, 419, 445, 479, 502]
    private static let gap = UnitPoint(x: 0.53, y: 0.56)

    var body: some View {
        GeometryReader { g in
            let H = g.size.height
            ZStack {
                LinearGradient(colors: [NetHues.color(hue.top), NetHues.color(hue.low)], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.6))
                    .opacity(go ? 0 : 1).animation(.easeIn(duration: 0.30), value: go)
                layer(ridge(Self.peak, 0.555, 0.235, hue.peak, hue.back), 0.20, 0, H, 0.44)
                layer(ridge(Self.back, 0.585, 0.205, hue.back, hue.mid), 0.62, 0.06, H, 0.50)
                layer(ridge(Self.mid, 0.625, 0.185, hue.mid, hue.near), 1.35, 0.20, H, 0.58)
                layer(ZStack { ridge(Self.near, 0.665, 0.105, hue.near, hue.near); Firs(hue: hue); Way(done: done, hue: hue) }, 3.0, 0.62, H, 0.66)
                if !calm { Flakes(hue: hue).opacity(go ? 0 : 1).animation(.easeOut(duration: 0.25), value: go) }
                title.position(x: g.size.width / 2, y: H * 0.215)
                    .opacity(go || !wide ? 0 : 1)
                    .scaleEffect(go ? 1.25 : wide ? 1 : 0.9, anchor: Self.gap)
                    .animation(.spring(duration: 0.5, bounce: 0.12).delay(0.12), value: wide)
                    .animation(.easeIn(duration: 0.22), value: go)
            }
            .frame(width: g.size.width, height: H)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L("المواصلات") + " " + word))
    }
    private var title: some View {
        VStack(spacing: 7) {
            Text(L("المواصلات")).font(.custom("KhaznaKufi-SemiBold", fixedSize: 46)).foregroundStyle(NetHues.color(hue.ink))
            Text(word).font(.system(size: 17, weight: .semibold)).foregroundStyle(NetHues.color(hue.ink).opacity(0.72))
                .contentTransition(.opacity).animation(.easeOut(duration: 0.2), value: word)
        }
        .environment(\.layoutDirection, Lingo.flow)
    }
    private func ridge(_ h: [Double], _ y: CGFloat, _ tall: CGFloat, _ a: UInt32, _ b: UInt32) -> some View {
        let stops: [Gradient.Stop] = [.init(color: NetHues.color(a), location: max(0, y - tall)), .init(color: NetHues.blend(a, b, 0.55), location: min(1, y + 0.10))]
        return Ridge(h: h, horizon: y, tall: tall).fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
    }
    /// القريب يكبر أسرع وينزل أكثر: كذلك تراه وأنت تمرّ بين الجبال
    private func layer(_ v: some View, _ zoom: CGFloat, _ drop: CGFloat, _ H: CGFloat, _ time: Double) -> some View {
        v.drawingGroup()
            .scaleEffect(calm ? 1 : go ? 1 + zoom : wide ? 1 : 1 + zoom * 0.07, anchor: Self.gap)
            .offset(y: go && !calm ? drop * H : 0)
            .opacity(go ? 0 : 1)
            .animation(.spring(duration: 0.75, bounce: 0), value: wide)
            .animation(.timingCurve(0.45, 0, 0.35, 1, duration: time + 0.08), value: go)
    }
}

/// الباب: المربع يكبر من مكانه ويصير المشهد، والخريطة تجهز خلفه، ثم تنفرج الجبال عنها. وعند الخروج ترجع صورتها إلى مربعها
struct NetGate<Art: View>: View {
    let from: CGRect
    let done: () -> Void
    @ViewBuilder let art: Art

    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var load = NetLoad.shared
    @State private var open = false         // المشهد يملأ الشاشة
    @State private var born = false         // الخريطة بدأت خلفه
    @State private var ready = false
    @State private var long = false         // مضى أقل وقت للمقدمة
    @State private var go = false           // انفرجت الجبال
    @State private var clear = false        // ذهب المشهد كله
    @State private var late = false         // طال الانتظار: زر يخرجك
    @State private var going = false
    @State private var shot = false         // صورة الخريطة فوقها، لنطويها

    var body: some View {
        GeometryReader { g in
            let i = g.safeAreaInsets
            let all = CGSize(width: g.size.width + i.leading + i.trailing, height: g.size.height + i.top + i.bottom)
            let r = open ? CGRect(origin: .zero, size: all) : from
            ZStack(alignment: .topLeading) {
                Color.black.opacity(open && !going ? 0.5 : 0).ignoresSafeArea()
                if born {
                    NetMap().environment(\.leave, leave).environment(\.layoutDirection, Lingo.flow)
                        .opacity(go && !shot ? 1 : 0.001).allowsHitTesting(go && !going)
                        .onPreferenceChange(PageReady.self) { v in if v { ready = true } }
                }
                if !clear {
                    NetIntro(hue: .of(NetMap.gown, dark: scheme == .dark), done: load.done, word: load.word, go: go, wide: open)
                        .frame(width: all.width, height: all.height)
                        .mask(alignment: .topLeading) { RoundedRectangle(cornerRadius: open ? 0 : 20, style: .continuous).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY) }
                        .overlay(alignment: .topLeading) { tile(r, all).opacity(open ? 0 : 1).animation(.easeOut(duration: 0.22), value: open) }
                        .ignoresSafeArea().allowsHitTesting(false)
                }
                if going { tile(r, all).opacity(shot ? 1 : 0).ignoresSafeArea().allowsHitTesting(false) }
                if late, !go, !going {
                    Button { leave() } label: {
                        Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(width: 48, height: 48).background(.black.opacity(0.35), in: Circle())
                    }
                    .padding(.leading, 14).padding(.top, 8).transition(.opacity).accessibilityLabel(Text(L("إغلاق")))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .task { await enter() }
        .onChange(of: ready) { _, _ in reveal() }
        .onChange(of: long) { _, _ in reveal() }
    }

    private func tile(_ r: CGRect, _ all: CGSize) -> some View {
        art.frame(width: all.width, height: all.height)
            .scaleEffect(max(r.width / max(1, all.width), r.height / max(1, all.height)))
            .frame(width: r.width, height: r.height)
            .clipShape(RoundedRectangle(cornerRadius: open ? 0 : 20, style: .continuous))
            .offset(x: r.minX, y: r.minY)
    }

    private func enter() async {
        load.begin()
        born = true
        try? await Task.sleep(for: .milliseconds(20))
        withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.52, bounce: 0)) { open = true }
        try? await Task.sleep(for: .seconds(calm ? 0.4 : 1.15))
        long = true
        try? await Task.sleep(for: .seconds(2.6))
        if !go { withAnimation(.easeOut(duration: 0.25)) { late = true } }
        try? await Task.sleep(for: .seconds(30))
        ready = true
    }
    private func reveal() {
        guard ready, long, !go, !going else { return }
        load.finish()
        Task {
            try? await Task.sleep(for: .seconds(calm ? 0 : 0.20))   // الحافلة تبلغ الجبال
            guard !going, !go else { return }
            NetCue.enter()
            go = true
            tap(.soft)
            try? await Task.sleep(for: .seconds(0.85))
            clear = true
        }
    }
    private func leave() {
        guard !going else { return }
        going = true
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.easeOut(duration: 0.14)) { shot = true }
            try? await Task.sleep(for: .seconds(0.14))
            clear = true
            withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.08)) { open = false }
            try? await Task.sleep(for: .seconds(calm ? 0.2 : 0.37))
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { done() }
        }
    }
}

/// كم جهز من الخريطة، وماذا نجهّز الآن. الصفحة نفسها تقوله
@MainActor
final class NetLoad: ObservableObject {
    static let shared = NetLoad()
    @Published private(set) var done = 0.03
    @Published private(set) var word = ""
    private init() {}
    func begin() {
        done = 0.03
        word = L("الأرض والثلج")
        withAnimation(.easeOut(duration: 1.1)) { done = 0.38 }
    }
    func stage(_ n: Int) {
        word = n < 2 ? L("الأرض والثلج") : n < 3 ? L("البيوت والشوارع") : L("الحافلات والقطارات")
        withAnimation(.easeOut(duration: 0.7)) { done = max(done, [0.38, 0.52, 0.70, 0.86][min(3, max(0, n))]) }
    }
    func finish() {
        word = L("الحافلات والقطارات")
        withAnimation(.easeIn(duration: 0.26)) { done = 1 }
    }
}
