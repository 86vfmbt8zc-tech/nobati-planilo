import SwiftUI

/// حركات «اسحب للأعلى». كل واحدة تُرسم في مربع ضلعه مئة، وتدور وحدها ما دمت لم تلمس،
/// فإذا سحبت تبعت إصبعك
struct SwipeMark: View {
    var style: MarkStyle
    var lift: CGFloat
    var still: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var began = Date()

    /// p: كم صعد السحب. q: ذيل الأثر. k: كم تضغط الإصبع. a: ظهورها. r: دائرة اللمس. w: موجة الضوء
    private struct Beat {
        var p = 0.0, q = 0.0, k = 1.0, a = 1.0, r = 1.0, w = 0.5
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
    }

    private var held: Bool { lift > 0.01 }
    var body: some View {
        TimelineView(.animation(paused: still || held)) { line in
            let b = held ? Beat(p: Double(lift), w: 0.15 + 0.7 * Double(lift)) : still ? Beat.at(0.95) : Beat.at(max(0, line.date.timeIntervalSince(began)))
            Canvas { g, size in
                g.scaleBy(x: size.width / 100, y: size.height / 100)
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
        let y = 44 - 26 * b.p
        card(g, 24, y, 52, 33)
        ripple(g, 50, y + 27, b.r)
        hand(g, 50, y + 22 + (1 - b.k) * 7, b)
    }
    /// يد تشير بسبابتها، وطرف السبابة عند النقطة
    private func hand(_ canvas: GraphicsContext, _ x: Double, _ y: Double, _ b: Beat) {
        guard b.a > 0 else { return }
        let dark = scheme == .dark
        let skin = dark ? Color(red: 0.945, green: 0.863, blue: 0.682) : Color(red: 0.49, green: 0.05, blue: 0.085)
        let line = dark ? Color(red: 0.55, green: 0.42, blue: 0.18) : .white
        let nail = dark ? Color(red: 1, green: 0.965, blue: 0.875) : Color(red: 0.98, green: 0.87, blue: 0.83)
        var g = canvas
        g.opacity = min(1, b.a)
        g.translateBy(x: x, y: y)
        g.scaleBy(x: 1.12 - 0.12 * b.k, y: 1.12 - 0.12 * b.k)
        g.rotate(by: .radians(-0.14))
        var p = Path()
        p.move(to: CGPoint(x: -6.5, y: 6.5))
        p.addArc(center: CGPoint(x: 0, y: 6.5), radius: 6.5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: 6.5, y: 26))
        func bend(_ a: (Double, Double), _ c: (Double, Double), _ to: (Double, Double)) { p.addCurve(to: CGPoint(x: to.0, y: to.1), control1: CGPoint(x: a.0, y: a.1), control2: CGPoint(x: c.0, y: c.1)) }
        bend((8, 22.5), (17, 22.5), (18, 28))
        bend((20, 25), (28, 26), (28.5, 31.5))
        bend((31, 29.5), (37.5, 31), (37.5, 36.5))
        bend((38, 48), (36, 56), (31, 64))
        p.addLine(to: CGPoint(x: 3, y: 64))
        bend((-3, 57), (-10, 50), (-15.5, 42))
        bend((-19, 36.5), (-12.5, 31.5), (-6.5, 37.5))
        p.closeSubpath()
        // تذوب عند المعصم
        func fade(_ c: Color, _ at: Double) -> GraphicsContext.Shading { .linearGradient(Gradient(stops: [.init(color: c, location: 0), .init(color: c, location: at), .init(color: c.opacity(0), location: 1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 62)) }
        g.fill(p, with: fade(skin, 0.55))
        for (x, a, z) in [(6.5, 26.0, 36.0), (18, 28.5, 37), (28.5, 32, 39)] { p.move(to: CGPoint(x: x, y: a)); p.addLine(to: CGPoint(x: x, y: z)) }
        g.stroke(p, with: fade(line, 0.6), style: pen(1.8))
        g.fill(box(-3.4, 2.6, 6.8, 8, 3.2), with: .color(nail))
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
