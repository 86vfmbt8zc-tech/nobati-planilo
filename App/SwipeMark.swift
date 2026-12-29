import SwiftUI

/// حركات «اسحب للأعلى». كل واحدة تُرسم في مربع ضلعه مئة، وتدور وحدها ما دمت لم تلمس،
/// فإذا سحبت تبعت إصبعك. وحول المربع هامش، فلا يُقص ما خرج منه
struct SwipeMark: View {
    var style: MarkStyle
    var lift: CGFloat
    var still: Bool
    @Environment(\.colorScheme) private var scheme
    /// الهامش حول المربع: على الجانبين، وفوقه، وتحته حتى الكلام
    static let room = EdgeInsets(top: 16, leading: 20, bottom: 24, trailing: 20)
    @State private var began = Date()

    /// p: كم صعد السحب. q: ذيل الأثر. k: كم تضغط الإصبع. a: ظهورها. r: دائرة اللمس. w: موجة الضوء.
    /// come: وصول اليد من أسفل. off: ارتفاعها عن الشاشة بعد السحب. g: لمعة تمر على البطاقة
    private struct Beat {
        var p = 0.0, q = 0.0, k = 1.0, a = 1.0, r = 1.0, w = 0.5, come = 1.0, off = 0.0, g = 0.0
        static let length = 2.4
        private static func ease(_ t: Double) -> Double { let t = min(1, max(0, t)); return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }
        private static func out(_ t: Double) -> Double { 1 - pow(1 - min(1, max(0, t)), 3) }
        private static func span(_ t: Double, _ a: Double, _ b: Double) -> Double { (t - a) / (b - a) }
        static func at(_ time: Double) -> Beat {
            let t = time.truncatingRemainder(dividingBy: length)
            return Beat(p: ease(span(t, 0.42, 1.12)) - ease(span(t, 1.62, 2.12)), q: ease(span(t, 0.66, 1.36)),
                        k: out(span(t, 0.12, 0.36)) - ease(span(t, 1.20, 1.42)), a: out(span(t, 0.02, 0.26)) - ease(span(t, 1.26, 1.52)),
                        r: span(t, 0.30, 0.86), w: time.truncatingRemainder(dividingBy: 1.6) / 1.6)
        }
        /// يتجاوز مكانه قليلًا ثم يستقر
        private static func spring(_ t: Double) -> Double { let t = min(1, max(0, t)); return 1 - exp(-6.2 * t) * cos(8.4 * t) * (1 - t * t * t) }
        /// اليد تأتي، تضغط، تسحب، ثم ترتفع وهي ماضية. والبطاقة تعود وحدها بعدها
        static func swipe(_ time: Double) -> Beat {
            let t = time.truncatingRemainder(dividingBy: 2.7)
            return Beat(p: ease(span(t, 0.52, 1.22)) - spring(span(t, 1.62, 2.42)), k: out(span(t, 0.36, 0.54)) - ease(span(t, 1.20, 1.42)), a: out(span(t, 0.04, 0.36)) - ease(span(t, 1.24, 1.56)),
                        r: span(t, 0.46, 1.04), come: out(span(t, 0.04, 0.46)), off: ease(span(t, 1.20, 1.60)), g: span(t, 0.70, 1.40))
        }
    }

    private func beat(_ t: Double) -> Beat { style == .finger ? .swipe(t) : .at(t) }
    private var held: Bool { lift > 0.01 }
    var body: some View {
        TimelineView(.animation(paused: still || held)) { line in
            let b = held ? Beat(p: Double(lift), w: 0.15 + 0.7 * Double(lift), g: Double(lift)) : still ? beat(0.95) : beat(max(0, line.date.timeIntervalSince(began)))
            Canvas { g, size in
                let m = Self.room, k = size.width / (100 + m.leading + m.trailing)
                g.scaleBy(x: k, y: k)
                g.translateBy(x: m.leading, y: m.top)
                draw(&g, b)
            }
        }
        // رفعت إصبعك قبل أن تُفتح: الحركة من أولها
        .onChange(of: held) { _, on in if !on { began = Date() } }
    }

    private var ink: Color { .accentColor }
    private var ground: Color { Color(.systemBackground) }

    private func draw(_ g: inout GraphicsContext, _ b: Beat) {
        switch style {
        case .finger: finger(&g, b)
        case .pocket: pocket(&g, b)
        case .cover: cover(&g, b)
        case .light: light(&g, b)
        case .dial: dial(&g, b)
        case .touch: touch(&g, b)
        }
    }

    // MARK: قطع مشتركة

    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous) }
    private func disc(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
    private func pen(_ w: Double) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
    /// سطح معتم بلون خفيف وحافة واضحة
    private func plate(_ g: GraphicsContext, _ p: Path, _ depth: Double, edge: Double = 2) {
        g.fill(p, with: .color(ground))
        g.fill(p, with: .color(ink.opacity(depth)))
        g.stroke(p, with: .color(ink), style: pen(edge))
    }
    private func card(_ g: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        plate(g, box(x, y, w, h, 5), 0.20)
        g.fill(box(x + w - 17, y + 6, 11, 13, 2.5), with: .color(ink.opacity(0.85)))
        g.fill(box(x + 6, y + 8, w * 0.42, 2.6, 1.3), with: .color(ink.opacity(0.6)))
        g.fill(box(x + 6, y + 15, w * 0.30, 2.6, 1.3), with: .color(ink.opacity(0.6)))
    }
    private func ripple(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double) {
        guard k > 0, k < 1 else { return }
        g.stroke(disc(x, y, 5 + 17 * k), with: .color(ink.opacity((1 - k) * 0.9)), lineWidth: 2.2 * (1 - k) + 0.4)
    }

    // MARK: الحركات

    private func finger(_ g: inout GraphicsContext, _ b: Beat) {
        let y = 38 - 26 * b.p, press = 1 - 0.035 * b.k * (1 - min(1, max(0, b.p * 1.2)))
        var c = g
        c.translateBy(x: 50, y: y + 16.5)
        c.scaleBy(x: press, y: press)
        c.translateBy(x: -50, y: -16.5)
        card(c, 24, 0, 52, 33)
        if b.g > 0, b.g < 1 {
            // لمعة تمر عليها وهي تصعد
            let x = -10 + 130 * b.g, light = scheme == .dark ? ink : ground
            var l = c
            l.clip(to: box(24, 0, 52, 33, 5))
            l.fill(Path(CGRect(x: 24, y: 0, width: 52, height: 33)), with: .linearGradient(Gradient(colors: [light.opacity(0), light.opacity(0.42 * sin(.pi * b.g)), light.opacity(0)]), startPoint: CGPoint(x: x - 16, y: 0), endPoint: CGPoint(x: x + 16, y: 12)))
        }
        ripple(g, 50, y + 26, b.r)
        guard b.a > 0.005 else { return }
        var h = g
        h.opacity = min(1, b.a)
        melt(h) { i, l in
            l.translateBy(x: 50 + 3 * (1 - b.come) + 2.5 * b.off, y: y + 20 + 16 * (1 - b.come) + 3 * (1 - b.k) - 7 * b.off)
            let near = 1.10 - 0.10 * b.k
            l.scaleBy(x: near, y: near)
            l.rotate(by: .radians(-0.10 - 0.10 * min(1, max(0, b.p)) + 0.10 * (1 - b.come)))
            l.draw(Image("Cards/hand-\(scheme == .dark ? "d" : "l")\(i)"), in: CGRect(x: -40, y: -20, width: 100, height: 120))
        }
    }
    /// تذوب نحو الأسفل كحافة القوائم في الآيفون: ضباب يزيد طبقة بعد طبقة، ثم لا شيء قبل الكلام.
    /// الضباب محسوب من قبل في أربع صور، فلا يُحسب في كل لحظة. مصدرها في Design/hand
    private func melt(_ g: GraphicsContext, _ draw: (Int, inout GraphicsContext) -> Void) {
        let from = [(-16.0, -16.0), (74, 88), (84, 98), (94, 109)], top = -16.0, all = 140.0
        func at(_ y: Double) -> Double { min(1, max(0, (y - top) / all)) }
        func away(_ y: Double) -> Double { y < 80 ? 1 : y < 96 ? 1 - 0.20 * (y - 80) / 16 : y < 108 ? 0.80 - 0.46 * (y - 96) / 12 : max(0, 0.34 * (120 - y) / 12) }
        for i in from.indices {
            let (a, z) = from[i], next = i + 1 < from.count ? from[i + 1].1 : 200
            func see(_ y: Double) -> Double { (i == 0 ? 1 : min(1, max(0, (y - a) / (z - a)))) * min(1, max(0, 1 - (y - next) / 10)) * away(y) }
            let stops = stride(from: 70.0, through: 124, by: 3).map { Gradient.Stop(color: .black.opacity(see($0)), location: at($0)) }
            g.drawLayer { l in
                l.clipToLayer { m in m.fill(Path(CGRect(x: -20, y: top, width: 140, height: all)), with: .linearGradient(Gradient(stops: stops), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: top + all))) }
                draw(i, &l)
            }
        }
    }

    private func pocket(_ g: inout GraphicsContext, _ b: Beat) {
        card(g, 25, 40 - 27 * b.p, 50, 40)
        var p = Path()
        p.move(to: CGPoint(x: 14, y: 50))
        p.addQuadCurve(to: CGPoint(x: 18, y: 46), control: CGPoint(x: 14, y: 46))
        p.addLine(to: CGPoint(x: 36, y: 46))
        p.addCurve(to: CGPoint(x: 50, y: 55), control1: CGPoint(x: 41, y: 46), control2: CGPoint(x: 41, y: 55))
        p.addCurve(to: CGPoint(x: 64, y: 46), control1: CGPoint(x: 59, y: 55), control2: CGPoint(x: 59, y: 46))
        p.addLine(to: CGPoint(x: 82, y: 46))
        p.addQuadCurve(to: CGPoint(x: 86, y: 50), control: CGPoint(x: 86, y: 46))
        p.addLine(to: CGPoint(x: 86, y: 80))
        p.addQuadCurve(to: CGPoint(x: 76, y: 90), control: CGPoint(x: 86, y: 90))
        p.addLine(to: CGPoint(x: 24, y: 90))
        p.addQuadCurve(to: CGPoint(x: 14, y: 80), control: CGPoint(x: 14, y: 90))
        p.closeSubpath()
        plate(g, p, 0.32, edge: 2.2)
        g.stroke(Path { $0.move(to: CGPoint(x: 20, y: 83)); $0.addLine(to: CGPoint(x: 80, y: 83)) }, with: .color(ink.opacity(0.5)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
    }

    private func cover(_ g: inout GraphicsContext, _ b: Beat) {
        let top = 46.0, h = 44.0, x = 20.0, w = 60.0
        plate(g, box(x, top, w, h, 5), 0.12)
        g.fill(box(x + w - 20, top + 8, 13, 16, 2.5), with: .color(ink.opacity(0.8)))
        for (i, l) in [26.0, 20, 24, 14].enumerated() { g.fill(box(x + 8, top + 9 + Double(i) * 7.5, l, 2.6, 1.3), with: .color(ink.opacity(0.55))) }
        // الغلاف يدور حول حافته العليا، وطرفه يقترب منك فيتّسع
        let t = b.p * .pi * 0.86, fall = cos(t) * h, near = sin(t), s = 1 + 0.22 * near, end = top + fall * (1 + 0.10 * near)
        var p = Path()
        p.addLines([CGPoint(x: x, y: top), CGPoint(x: x + w, y: top), CGPoint(x: 50 + w / 2 * s, y: end), CGPoint(x: 50 - w / 2 * s, y: end)])
        p.closeSubpath()
        plate(g, p, fall > 0 ? 0.95 - 0.35 * near : 0.25 + 0.2 * (1 - near))
        guard fall > 14 else { return }
        var c = g
        c.translateBy(x: 50, y: top + fall * 0.5)
        c.scaleBy(x: 1 + 0.1 * near, y: fall / h)
        c.stroke(disc(0, 0, 9), with: .color(ground), lineWidth: 2.2)
        var m = Path()
        m.move(to: CGPoint(x: -9, y: 0)); m.addLine(to: CGPoint(x: 9, y: 0))
        for k in [-6.0, 6] { m.move(to: CGPoint(x: 0, y: -9)); m.addCurve(to: CGPoint(x: 0, y: 9), control1: CGPoint(x: k, y: -4), control2: CGPoint(x: k, y: 4)) }
        c.stroke(m, with: .color(ground), lineWidth: 1.5)
    }

    private func light(_ g: inout GraphicsContext, _ b: Beat) {
        for i in 0..<5 {
            let n = Double(i), d = b.w * 7 - 1 - n, glow = exp(-d * d * 0.9), y = 86 - n * 16, q = 15 + glow * 3 + (4 - n) * 1.6
            let p = Path { $0.move(to: CGPoint(x: 50 - q, y: y + q * 0.42)); $0.addLine(to: CGPoint(x: 50, y: y - q * 0.28)); $0.addLine(to: CGPoint(x: 50 + q, y: y + q * 0.42)) }
            g.stroke(p, with: .color(ink.opacity(0.14 + 0.86 * glow)), style: pen(4.2 + glow * 1.6))
        }
    }

    private func dial(_ g: inout GraphicsContext, _ b: Beat) {
        g.translateBy(x: 50, y: 50)
        // المزاليج تدخل حين يدور المقبض
        for i in 0..<8 {
            var c = g
            c.rotate(by: .degrees(Double(i) * 45 + 22.5))
            c.fill(box(39 - 7 * b.p, -3.5, 10, 7, 2.5), with: .color(ink.opacity(0.95 - 0.45 * b.p)))
        }
        plate(g, disc(0, 0, 37), 0.14, edge: 2.6)
        for i in 0..<24 {
            var c = g
            c.rotate(by: .degrees(Double(i) * 15))
            let major = i % 6 == 0
            c.stroke(Path { $0.move(to: CGPoint(x: 0, y: -32)); $0.addLine(to: CGPoint(x: 0, y: major ? -26.5 : -29)) }, with: .color(ink.opacity(major ? 0.9 : 0.45)), lineWidth: 1.5)
        }
        g.rotate(by: .degrees(135 * b.p))
        for i in 0..<3 {
            var c = g
            c.rotate(by: .degrees(Double(i) * 120))
            c.stroke(Path { $0.move(to: CGPoint(x: 0, y: -5)); $0.addLine(to: CGPoint(x: 0, y: -18)) }, with: .color(ink), style: pen(4.6))
            c.fill(disc(0, -19.5, 4.3), with: .color(ink))
        }
        g.fill(disc(0, 0, 8), with: .color(ink))
        g.fill(disc(0, 0, 3), with: .color(ground))
    }

    private func touch(_ g: inout GraphicsContext, _ b: Beat) {
        let y = 76 - 52 * b.p, z = max(y, 76 - 52 * b.q), a = max(0, min(1, b.a))
        g.fill(box(35, y - 15, 30, z - y + 30, 15), with: .linearGradient(Gradient(colors: [ink.opacity(0.6 * a), ink.opacity(0)]), startPoint: CGPoint(x: 50, y: y - 14), endPoint: CGPoint(x: 50, y: z + 16)))
        ripple(g, 50, 76, b.r)
        let d = disc(50, y, 15 * (1.35 - 0.35 * b.k))
        g.fill(d, with: .color(ink.opacity(0.42 * a)))
        g.stroke(d, with: .color(ink.opacity(a)), lineWidth: 2.4)
    }
}
