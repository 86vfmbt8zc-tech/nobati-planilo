import SwiftUI

/// العلامة تحت البطاقة بعد بصمة الوجه: تتحرك لتدعوك إلى السحب. تختارها من الإعدادات
enum MarkStyle: Int, CaseIterable, Identifiable {
    case finger = 10, pocket, cover, light, dial, touch
    var id: Int { rawValue }
    static let store = "mark"
    static let alone = "alone"      // تُفتح الوثيقة وحدها بعد البصمة

    var name: String {
        switch self {
        case .finger: return "إصبع يسحب"
        case .pocket: return "بطاقة من الجيب"
        case .cover: return "غلاف يُفتح"
        case .light: return "ضوء يصعد"
        case .dial: return "قرص الخزنة"
        case .touch: return "لمسة"
        }
    }
}

struct OpenMark: View {
    /// ينظر إلى وجهك، نجح، اسحب لتفتح، لم ينجح، مقفلة
    enum Face { case look, ok, go, no, shut }
    var style: MarkStyle
    var face: Face
    var lift: CGFloat           // من صفر إلى واحد مع سحب الإصبع
    var side: CGFloat = 72      // ضلع المربع الذي تتحرك فيه
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        ZStack {
            Lock(face: face, still: calm || Demo.still, side: side).scaleEffect(1 + 0.08 * lift)
            // العلامة السابقة تخرج أولًا، ثم تدخل هذه. لا تلتقيان
            if face == .go {
                SwipeMark(style: style, lift: lift, still: calm || Demo.still)
                    .transition(.asymmetric(insertion: .scale(scale: 0.72).combined(with: .opacity).animation(.spring(duration: 0.46, bounce: 0.32).delay(0.15)), removal: .opacity.animation(.easeOut(duration: 0.12))))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// رسم واحد يتبدّل ولا يُستبدل: قفل في حلقة، تنفتح الحلقة أربع زوايا وفيها وجه، ثم تنغلق على علامة النجاح أو الخطأ.
/// كل جزء يبدأ حين ينتهي ما قبله، فلا شكل فوق شكل. نموذجه وصور حركته في Design/mark
private struct Lock: View {
    let face: OpenMark.Face
    let still: Bool
    let side: CGFloat
    @Environment(\.colorScheme) private var scheme
    @State private var from: Pose
    @State private var began = Date.distantPast
    @State private var rest = false         // خرجت من الشاشة، فلا حاجة إلى الرسم

    init(face: OpenMark.Face, still: Bool, side: CGFloat) {
        self.face = face
        self.still = still
        self.side = side
        _from = State(initialValue: Pose.goal(face))
    }

    var body: some View {
        TimelineView(.animation(paused: still || rest)) { line in
            Canvas { g, size in
                let t = still ? 0.80 : max(0, line.date.timeIntervalSince(began))
                g.translateBy(x: size.width / 2, y: size.height / 2)
                g.scaleBy(x: side / 100, y: side / 100)
                Drawing(face: face, v: Pose.at(t, from: from, to: face), t: t, still: still, dark: scheme == .dark).draw(g)
            }
        }
        .frame(width: side * 1.5, height: side * 1.5)
        .frame(width: side, height: side)
        .onChange(of: face) { old, _ in
            // من حيث وصلت، لا من أولها: قد تتبدّل الحالة والحركة في منتصفها
            let now = Date()
            from = still ? Pose.goal(old) : Pose.at(now.timeIntervalSince(began), from: from, to: old)
            began = now
        }
        .task(id: face) {
            rest = false
            guard face == .go else { return }
            try? await Task.sleep(for: .seconds(0.4))
            if !Task.isCancelled { rest = true }
        }
    }
}

/// مقدار كل جزء، من صفر (لا يُرى) إلى واحد
private struct Pose {
    enum Part: Int, CaseIterable { case frame, lock, eyes, nose, mouth, check, first, second, green, red, gone }
    private var a = [Double](repeating: 0, count: Part.allCases.count)
    subscript(_ p: Part) -> Double { get { a[p.rawValue] } set { a[p.rawValue] = newValue } }

    static func goal(_ f: OpenMark.Face) -> Pose {
        var p = Pose()
        let on: [Part]
        switch f {
        case .shut: on = [.lock]
        case .look: on = [.frame, .eyes, .nose, .mouth]
        case .ok: on = [.check, .green]
        case .no: on = [.first, .second, .red]
        case .go: on = [.check, .green, .gone]
        }
        for k in on { p[k] = 1 }
        return p
    }

    // MARK: التوقيت

    private struct Beat { var delay: Double, length: Double, curve: (Double) -> Double }
    static func ease(_ t: Double) -> Double { let t = min(1, max(0, t)); return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }
    static func out(_ t: Double) -> Double { 1 - pow(1 - min(1, max(0, t)), 3) }
    /// يتجاوز مكانه قليلًا ثم يستقر
    static func spring(_ t: Double) -> Double { let t = min(1, max(0, t)); return 1 - exp(-7 * t) * cos(9.5 * t) * (1 - t * t * t) }

    private static func beat(_ f: OpenMark.Face, _ p: Part) -> Beat {
        switch (f, p) {
        case (.look, .lock): return Beat(delay: 0, length: 0.16, curve: ease)
        case (.look, .frame): return Beat(delay: 0.06, length: 0.46, curve: ease)
        case (.look, .eyes): return Beat(delay: 0.26, length: 0.36, curve: spring)
        case (.look, .nose): return Beat(delay: 0.36, length: 0.26, curve: ease)
        case (.look, .mouth): return Beat(delay: 0.46, length: 0.34, curve: ease)
        case (.shut, .frame): return Beat(delay: 0.08, length: 0.34, curve: ease)
        case (.shut, .lock): return Beat(delay: 0.22, length: 0.50, curve: spring)
        case (.ok, .frame): return Beat(delay: 0.03, length: 0.27, curve: ease)
        case (.ok, .green): return Beat(delay: 0.06, length: 0.20, curve: out)
        case (.ok, .check): return Beat(delay: 0.22, length: 0.26, curve: ease)
        case (.no, .frame): return Beat(delay: 0.03, length: 0.25, curve: ease)
        case (.no, .red): return Beat(delay: 0.02, length: 0.16, curve: out)
        case (.no, .first): return Beat(delay: 0.20, length: 0.15, curve: ease)
        case (.no, .second): return Beat(delay: 0.32, length: 0.15, curve: ease)
        case (.go, _): return Beat(delay: 0, length: 0.18, curve: ease)
        default: return Beat(delay: 0, length: 0.12, curve: ease)
        }
    }
    static func at(_ t: Double, from: Pose, to f: OpenMark.Face) -> Pose {
        let end = goal(f)
        var p = from
        for k in Part.allCases where from[k] != end[k] {
            let b = beat(f, k)
            if t > b.delay { p[k] = from[k] + (end[k] - from[k]) * b.curve((t - b.delay) / b.length) }
        }
        return p
    }
}

/// المركز صفر، ونصف الضلع خمسون. الحلقة والزوايا والوجه في هذا المربع، وما ينفجر عند النجاح يخرج منه
private struct Drawing {
    let face: OpenMark.Face, v: Pose, t: Double, still: Bool, dark: Bool

    private typealias Tone = (Double, Double, Double)
    private var base: Tone { dark ? (0.89, 0.79, 0.54) : (0.49, 0.05, 0.085) }
    private var gold: Color { dark ? Color(red: 1, green: 0.93, blue: 0.75) : Color(red: 0.77, green: 0.59, blue: 0.26) }
    private var ink: Color {
        func mix(_ a: Tone, _ b: Tone, _ k: Double) -> Tone { (a.0 + (b.0 - a.0) * k, a.1 + (b.1 - a.1) * k, a.2 + (b.2 - a.2) * k) }
        let c = mix(mix(base, (0.157, 0.655, 0.314), v[.green]), (0.886, 0.173, 0.173), v[.red])
        return Color(red: c.0, green: c.1, blue: c.2)
    }
    private func pen(_ w: Double) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
    private func disc(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)) }
    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
    private func faded(_ g: GraphicsContext, _ a: Double) -> GraphicsContext { var c = g; c.opacity = g.opacity * min(1, max(0, a)); return c }

    func draw(_ canvas: GraphicsContext) {
        var g = canvas
        if face == .no, t > 0.16, t < 0.76 { g.translateBy(x: 9 * exp(-5.2 * (t - 0.16)) * sin((t - 0.16) * 34), y: 0) }
        // ضغطة خفيفة لحظة تكتمل العلامة
        let big = (1 + (face == .ok ? 0.10 * exp(-pow((t - 0.40) / 0.09, 2)) : 0)) * (1 - 0.35 * v[.gone])
        g.scaleBy(x: big, y: big)
        g.opacity = 1 - v[.gone]
        guard g.opacity > 0.01 else { return }
        if face == .shut { invite(g, after: 0.9) }
        if face == .no { invite(g, after: 1.4) }
        if face == .ok { burst(g) }
        frame(g)
        lock(g)
        look(g)
        let ink = GraphicsContext.Shading.color(ink)
        if v[.check] > 0.01 { g.stroke(Path { $0.addLines([CGPoint(x: -14.5, y: 1.5), CGPoint(x: -4.5, y: 11.5), CGPoint(x: 15.5, y: -10.5)]) }.trimmedPath(from: 0, to: v[.check]), with: ink, style: pen(6)) }
        if v[.first] > 0.01 { g.stroke(Path { $0.addLines([CGPoint(x: -10.5, y: -10.5), CGPoint(x: 10.5, y: 10.5)]) }.trimmedPath(from: 0, to: v[.first]), with: ink, style: pen(6)) }
        if v[.second] > 0.01 { g.stroke(Path { $0.addLines([CGPoint(x: 10.5, y: -10.5), CGPoint(x: -10.5, y: 10.5)]) }.trimmedPath(from: 0, to: v[.second]), with: ink, style: pen(6)) }
    }

    /// تنتظر لمستك: دائرة تتسع وتذوب
    private func invite(_ g: GraphicsContext, after: Double) {
        guard !still, t > after else { return }
        let w = (t - after).truncatingRemainder(dividingBy: 2.6) / 1.3
        if w < 1 { g.stroke(disc(36 + 20 * Pose.out(w)), with: .color(ink.opacity(0.45 * (1 - w))), lineWidth: 3.2 * (1 - w) + 0.4) }
    }

    /// النجاح: نجمة الشعار تنفتح من الحلقة، ومعها ثمانية أشعة
    private func burst(_ g: GraphicsContext) {
        let p = (t - 0.34) / 0.62
        guard !still, p > 0, p < 1 else { return }
        let e = Pose.out(p), r = 38 + 26 * e
        var c = g
        c.rotate(by: .radians(0.39 * e))
        let star = Path { s in
            s.addLines((0..<16).map { i in let a = -Double.pi / 2 + Double(i) * .pi / 8, k = i % 2 == 0 ? r : r * 0.765; return CGPoint(x: cos(a) * k, y: sin(a) * k) })
            s.closeSubpath()
        }
        c.stroke(star, with: .color(gold.opacity(1 - p)), style: pen(3.4 * (1 - p) + 0.6))
        let near = 42 + 20 * e, far = near + 11 * sin(.pi * min(1, p * 1.15))
        for i in 0..<8 {
            let a = Double(i) * .pi / 4 + .pi / 8
            g.stroke(Path { $0.move(to: CGPoint(x: cos(a) * near, y: sin(a) * near)); $0.addLine(to: CGPoint(x: cos(a) * far, y: sin(a) * far)) }, with: .color(ink.opacity(1 - p)), style: pen(4 * (1 - p) + 0.5))
        }
    }

    /// حلقة تنفتح أربع زوايا، وتدور ربع دورة وهي تتبدّل
    private func frame(_ g: GraphicsContext) {
        let m = v[.frame], s = 36 - m, r = 36 - 23 * m, e = 8 * m, c = s - r, k = r * 0.5523
        g.fill(disc(36), with: .color(ink.opacity(0.11 * (1 - m))))
        g.stroke(disc(30.5), with: .color(gold.opacity(0.9 * pow(max(0, 1 - m), 3))), lineWidth: 1.3)
        var q = g
        q.rotate(by: .degrees((face == .look ? -90 : 90) * (1 - m)))
        let corner = Path { p in
            p.move(to: CGPoint(x: e - c, y: -s))
            p.addLine(to: CGPoint(x: -c, y: -s))
            p.addCurve(to: CGPoint(x: -s, y: -c), control1: CGPoint(x: -c - k, y: -s), control2: CGPoint(x: -s, y: -c - k))
            p.addLine(to: CGPoint(x: -s, y: e - c))
        }
        for _ in 0..<4 {
            q.stroke(corner, with: .color(ink), style: pen(4.4 + m))
            q.rotate(by: .degrees(90))
        }
    }

    private func lock(_ g: GraphicsContext) {
        let a = v[.lock]
        guard a > 0.01 else { return }
        var c = faded(g, a * 1.4)
        c.scaleBy(x: 0.55 + 0.45 * a, y: 0.55 + 0.45 * a)
        let up = (1 - min(1, max(0, a))) * 7, y = -8 - up, k = 8 * 0.5523      // الحلقة تنزل في القفل حين يُقفل
        c.stroke(Path { p in
            p.move(to: CGPoint(x: -8, y: -3 - up * 0.2))
            p.addLine(to: CGPoint(x: -8, y: y))
            p.addCurve(to: CGPoint(x: 0, y: y - 8), control1: CGPoint(x: -8, y: y - k), control2: CGPoint(x: -k, y: y - 8))
            p.addCurve(to: CGPoint(x: 8, y: y), control1: CGPoint(x: k, y: y - 8), control2: CGPoint(x: 8, y: y - k))
            p.addLine(to: CGPoint(x: 8, y: -3 - up))
        }, with: .color(ink), style: pen(4.4))
        c.fill(box(-13, -3, 26, 20, 5), with: .color(ink))
        let hole = GraphicsContext.Shading.color(dark ? .black : .white)
        c.fill(Path(ellipseIn: CGRect(x: -2.7, y: 2.3, width: 5.4, height: 5.4)), with: hole)
        c.fill(Path { $0.addLines([CGPoint(x: -1.3, y: 5), CGPoint(x: 1.3, y: 5), CGPoint(x: 2.3, y: 11.5), CGPoint(x: -2.3, y: 11.5)]) }, with: hole)
    }

    /// يلتفت يمينًا ويسارًا ويرمش، وخط ضوء يمر عليه صعودًا ونزولًا
    private func look(_ g: GraphicsContext) {
        guard max(v[.eyes], v[.nose], v[.mouth]) > 0.01 else { return }
        let live = face == .look && !still ? max(0, t - 0.80) : 0
        let turn = 0.42 * sin(live * 2.4) * min(1, live * 2)
        let blink = 1 - 0.88 * exp(-pow((live.truncatingRemainder(dividingBy: 2.6) - 1.25) / 0.055, 2))
        func at(_ x: Double, _ depth: Double) -> Double { x * cos(turn) + depth * sin(turn) }      // ما اقترب منك تحرك أكثر
        var c = g
        if face != .look { let k = 0.7 + 0.3 * v[.eyes]; c.scaleBy(x: k, y: k) }
        c.translateBy(x: 0, y: 1.6 * sin(live * 1.7))
        let shade = GraphicsContext.Shading.color(ink), w = pen(5.2)
        let eyes = faded(c, v[.eyes] * 1.5), h = 4.2 * v[.eyes] * blink
        for x in [-12.0, 12] where v[.eyes] > 0.01 { eyes.stroke(Path { $0.move(to: CGPoint(x: at(x, 5), y: -10 - h)); $0.addLine(to: CGPoint(x: at(x, 5), y: -10 + h)) }, with: shade, style: w) }
        if v[.nose] > 0.01 {
            let nose = Path { $0.addLines((0...16).map { i in
                let q = Double(i) / 16, z = max(0, (q - 0.62) / 0.38)
                return z == 0 ? CGPoint(x: at(1.6, 9), y: -12 + 13.5 * q / 0.62) : CGPoint(x: at(1.6 - 5 * z, 9), y: 1.5 + 2.4 * sin(z * .pi / 2))
            }) }
            faded(c, v[.nose] * 2).stroke(nose.trimmedPath(from: 0, to: min(1, v[.nose])), with: shade, style: w)
        }
        if v[.mouth] > 0.01 {
            let mouth = Path { $0.addLines((0...20).map { i in let q = Double(i) / 10 - 1; return CGPoint(x: at(13 * q, 6), y: 11 + 7.5 * (1 - q * q)) }) }
            let half = min(1, v[.mouth]) / 2                                                          // تُرسم من وسطها إلى طرفيها
            faded(c, v[.mouth] * 2).stroke(mouth.trimmedPath(from: 0.5 - half, to: 0.5 + half), with: shade, style: w)
        }
        guard live > 0 else { return }
        let a = min(1, live * 3), y = 30 * cos(live * 3.1 - .pi), tail = sin(live * 3.1 - .pi) < 0 ? -22.0 : 22
        var s = g
        s.clip(to: box(-32, -32, 64, 64, 12))
        s.fill(Path(CGRect(x: -32, y: min(y, y + tail), width: 64, height: 22)), with: .linearGradient(Gradient(colors: [gold.opacity(0.5 * a), gold.opacity(0)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y + tail)))
        s.fill(Path(CGRect(x: -32, y: y - 0.9, width: 64, height: 1.8)), with: .color(gold.opacity(0.95 * a)))
    }
}

/// كلام تحت العلامة: القديم يصعد ويختفي أولًا، ثم يطلع الجديد مكانه. لا كتابة فوق كتابة
struct SwapText: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        ZStack {
            Text(text).id(text)
                .transition(.asymmetric(insertion: .offset(y: calm ? 0 : 14).combined(with: .opacity).animation(.spring(duration: 0.44, bounce: 0.24).delay(0.14)),
                                        removal: .offset(y: calm ? 0 : -9).combined(with: .opacity).animation(.easeIn(duration: 0.12))))
        }
    }
}

/// كل العلامات مرقّمة وتتحرك أمامك، تلمس واحدة فتصير علامتك
struct MarkPicker: View {
    @AppStorage(MarkStyle.store) private var mark = MarkStyle.finger
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(Array(MarkStyle.allCases.enumerated()), id: \.element) { i, m in
                let on = mark == m
                Button { mark = m; tap(.light) } label: {
                    VStack(spacing: 8) {
                        OpenMark(style: m, face: .go, lift: 0)
                        Text(digits(i + 1) + ". " + m.name).font(.caption).foregroundStyle(on ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 4)
                    .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? Color.accentColor.opacity(0.12) : Color(.tertiarySystemFill).opacity(0.5)) }
                    .overlay { if on { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 2) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(m.name).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}
