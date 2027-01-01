import SwiftUI

// محطة بطاقة المواصلات: لوحة ضوئية معلّقة تحت البطاقة، وبوابة ينفتح زجاجها لوجهك، وترام في أسفل الشاشة الرئيسية.
// كل شيء مرسوم على عرض ثابت ثم يُكبَّر. نموذجه في Design/station

private func ink(_ h: UInt32, _ a: Double = 1) -> Color { Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255).opacity(a) }
private func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

// MARK: اللوحة الضوئية

/// كلمة تصير نقاط ضوء، كلوحات المحطات
enum Led {
    static let amber = ink(0xFFB53D), green = ink(0x5FE889), red = ink(0xFF6455)
    enum Sign: Hashable { case tram, face(Int), go, no }

    struct Bits { let cols: Int, rows: Int; var on: [Bool]; subscript(_ x: Int, _ y: Int) -> Bool { on[y * cols + x] } }
    private final class Box { let bits: Bits; init(_ b: Bits) { bits = b } }
    private static let kept: NSCache<NSString, Box> = { let c = NSCache<NSString, Box>(); c.countLimit = 24; return c }()

    /// أكبر خط يسع الكلمة في سطر، أو في سطرين إن كان السطر الواحد يصغّرها كثيرًا
    static func bits(_ t: String, cols: Int, rows: Int, size: CGFloat) -> Bits {
        let key = "\(t)|\(cols)|\(rows)|\(size)" as NSString
        if let b = kept.object(forKey: key) { return b.bits }
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        p.baseWritingDirection = Lingo.arabic ? .rightToLeft : .leftToRight
        func ask(_ z: CGFloat) -> [NSAttributedString.Key: Any] { [.font: UIFont.systemFont(ofSize: z, weight: .bold), .paragraphStyle: p, .foregroundColor: UIColor.white] }
        let s = t as NSString, room = CGSize(width: CGFloat(cols) - 2, height: 400)
        func box(_ z: CGFloat) -> CGSize { s.boundingRect(with: room, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: ask(z), context: nil).size }
        var z = size
        while z > 7, s.size(withAttributes: ask(z)).width > room.width || t.contains("\n") && box(z).height > CGFloat(rows) + 3 { z -= 0.5 }
        if z < 15 {
            var two: CGFloat = 16
            while two > z, box(two).height > CGFloat(rows) + 3 || box(two).width > room.width { two -= 0.5 }
            z = max(z, two)
        }
        let high = box(z).height, f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let im = UIGraphicsImageRenderer(size: CGSize(width: cols, height: rows), format: f).image { _ in
            s.draw(with: CGRect(x: 1, y: (CGFloat(rows) - high) / 2, width: room.width, height: high + 2), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: ask(z), context: nil)
        }
        var px = [UInt8](repeating: 0, count: cols * rows)
        if let g = CGContext(data: &px, width: cols, height: rows, bitsPerComponent: 8, bytesPerRow: cols, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue), let c = im.cgImage { g.draw(c, in: CGRect(x: 0, y: 0, width: cols, height: rows)) }
        let b = Bits(cols: cols, rows: rows, on: px.map { $0 > 104 })
        kept.setObject(Box(b), forKey: key)
        return b
    }

    /// الرمز بجانب الكلمة، في مربع من ٢٢ نقطة
    static func sign(_ k: Sign) -> Bits {
        var b = Bits(cols: 22, rows: 22, on: [Bool](repeating: false, count: 484))
        func s(_ x: Int, _ y: Int) { if (0..<22).contains(x), (0..<22).contains(y) { b.on[y * 22 + x] = true } }
        switch k {
        case .face(let look):
            for i in 2..<7 { s(i, 0); s(21 - i, 0); s(i, 21); s(21 - i, 21); s(0, i); s(21, i); s(0, 21 - i); s(21, 21 - i) }
            s(1, 1); s(20, 1); s(1, 20); s(20, 20)
            for y in 7..<10 { s(7 + look, y); s(14 + look, y) }
            for y in 8..<12 { s(11 + look, y) }
            s(10 + look, 12); s(11 + look, 12); s(7, 14); s(8, 15); s(13, 15); s(14, 14)
            for x in 9..<13 { s(x, 16) }
        case .go:
            for i in 0..<8 { for d in 0..<3 { s(10 - i, 2 + i + d); s(11 + i, 2 + i + d) } }
            for y in 4..<20 { for x in 9..<13 { s(x, y) } }
        case .no:
            for i in 3..<19 { for d in -1..<2 { s(i + d, i); s(21 - i + d, i) } }
        case .tram:
            for x in 6..<16 { s(x, 1); s(x, 15) }
            for y in 3..<14 { s(3, y); s(18, y) }
            s(5, 1); s(16, 1); s(4, 2); s(17, 2); s(4, 14); s(17, 14)
            for x in 6..<16 { s(x, 4); s(x, 9) }
            for y in 5..<9 { s(5, y); s(16, y) }
            for x in 6..<8 { s(x, 12); s(x + 8, 12) }
            for i in 0..<4 { s(7 - i, 17 + i); s(14 + i, 17 + i) }
            for x in 6..<16 { s(x, 19) }
        }
        return b
    }

    /// نقاط كلمة في مكانها: المضاءة في مسار، والمطفأة في مسار، فترسم كلها مرتين لا آلاف المرات
    static func draw(_ g: GraphicsContext, _ b: Bits, at o: CGPoint, pitch p: CGFloat, color: Color, faint: Double, shown: CGFloat = 1, fromRight: Bool = false) {
        var lit = Path(), dim = Path()
        let edge = Int(CGFloat(b.cols) * shown)
        for y in 0..<b.rows { for x in 0..<b.cols {
            let on = b[x, y] && (fromRight ? b.cols - 1 - x : x) < edge, r = p * (on ? 0.45 : 0.29)
            let c = CGRect(x: o.x + (CGFloat(x) + 0.5) * p - r, y: o.y + (CGFloat(y) + 0.5) * p - r, width: 2 * r, height: 2 * r)
            if on { lit.addEllipse(in: c) } else if faint > 0 { dim.addEllipse(in: c) }
        } }
        if faint > 0 { g.fill(dim, with: .color(.white.opacity(faint))) }
        g.fill(lit, with: .color(color))
    }
}

/// اللوحة المعلّقة من أسفل البطاقة. تتبدّل كلمتها عمودًا بعد عمود
struct StationSign: View {
    static let W: CGFloat = 361, H: CGFloat = 112
    let text: String
    let sign: Led.Sign
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shown: CGFloat = 1

    var body: some View {
        // العينان تنظران يمينًا ويسارًا ما دام يبحث عن وجهك
        let looks: Bool = { if case .face = sign { return !calm && !Demo.still } else { return false } }()
        return GeometryReader { g in
            TimelineView(.periodic(from: .now, by: looks ? 0.5 : 3600)) { t in
                Board(text: text, sign: looks ? .face([0, 1, 0, -1][Int(t.date.timeIntervalSinceReferenceDate * 2) & 3]) : sign, color: color, shown: shown)
                    .frame(width: Self.W, height: Self.H)
                    .scaleEffect(g.size.width / Self.W, anchor: .topLeading)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .aspectRatio(Self.W / Self.H, contentMode: .fit)
        .onChange(of: text) { _, _ in
            guard !calm, !Demo.still else { return }
            shown = 0
            withAnimation(.linear(duration: 0.24)) { shown = 1 }
        }
        .accessibilityElement().accessibilityLabel(text.replacingOccurrences(of: "\n", with: " "))
    }

    private struct Board: View, Animatable {
        let text: String
        let sign: Led.Sign
        let color: Color
        var shown: CGFloat
        var animatableData: CGFloat { get { shown } set { shown = newValue } }
        @Environment(\.colorScheme) private var scheme
        private static let off = Led.Bits(cols: 142, rows: 32, on: [Bool](repeating: false, count: 142 * 32))
        var body: some View {
            let dark = scheme == .dark, rtl = Lingo.arabic
            Canvas { g, _ in
                let rod = ink(dark ? 0x3A474B : 0x9FADAE)
                for x in [92.0, 269.0] { g.fill(Path(CGRect(x: x - 2, y: -2, width: 4, height: 26)), with: .color(rod)) }
                g.fill(Path(roundedRect: CGRect(x: 0, y: 20, width: 361, height: 92), cornerRadius: 20, style: .continuous),
                       with: .linearGradient(Gradient(colors: dark ? [ink(0x2C383C), ink(0x161E21)] : [ink(0x46565A), ink(0x2A373B)]), startPoint: CGPoint(x: 0, y: 20), endPoint: CGPoint(x: 0, y: 112)))
                g.fill(Path(roundedRect: CGRect(x: 5, y: 25, width: 351, height: 82), cornerRadius: 15.5, style: .continuous), with: .color(ink(0x07090A)))
                // ١٤٢ عمودًا: الكلمة ١١٢ والرمز ٢٢
                let p: CGFloat = 2.36, left = (361 - 142 * p) / 2, top = 66 - 16 * p
                let word = Led.bits(text, cols: 112, rows: 32, size: 25), mark = Led.sign(sign)
                let wx = rtl ? left : left + 30 * p, mx = rtl ? left + 120 * p : left
                // شبكة واحدة من النقاط المطفأة، ثم ما يضيء فوقها
                Led.draw(g, Self.off, at: CGPoint(x: left, y: top), pitch: p, color: .clear, faint: 0.055)
                Led.draw(g, word, at: CGPoint(x: wx, y: top), pitch: p, color: color, faint: 0, shown: shown, fromRight: rtl)
                Led.draw(g, mark, at: CGPoint(x: mx, y: top + 5 * p), pitch: p, color: color, faint: 0)
            }
        }
    }
}

// MARK: البوابة

/// بوابة المحطة ووراءها القطار: يقترب وخزنة تنظر إلى وجهك، وينفتح الزجاج حين تعرفك
struct StationGate: View {
    static let W: CGFloat = 361, H: CGFloat = 318
    enum Light { case wait, look, go, no }
    let light: Light
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var come: CGFloat = 0.03
    @State private var open: CGFloat = 0
    @State private var scan = false

    var body: some View {
        GeometryReader { g in
            Scene(light: light, come: come, open: open, scan: scan ? 1 : 0)
                .frame(width: Self.W, height: Self.H)
                .scaleEffect(g.size.width / Self.W, anchor: .topLeading)
        }
        .environment(\.layoutDirection, .leftToRight)
        .aspectRatio(Self.W / Self.H, contentMode: .fit)
        .onChange(of: light, initial: true) { _, l in move(l) }
        .accessibilityHidden(true)
    }

    private func move(_ l: Light) {
        if calm || Demo.still { come = l == .go ? 1 : 0.35; open = l == .go ? 0.78 : 0; return }
        switch l {
        case .wait: withAnimation(.easeInOut(duration: 0.5)) { come = 0.03; open = 0 }
        case .look:
            withAnimation(.easeOut(duration: 2.6)) { come = 0.52 }
            withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) { scan = true }
        case .go:
            withAnimation(.timingCurve(0.16, 0.84, 0.30, 1, duration: 0.62).speed(1 / Demo.pace)) { come = 1 }
            withAnimation(.timingCurve(0.55, 0, 0.25, 1, duration: 0.46).delay(0.14).speed(1 / Demo.pace)) { open = 0.78 }
        case .no: withAnimation(.easeInOut(duration: 0.6)) { come = 0.10; open = 0 }
        }
        if l != .look, scan { withAnimation(.linear(duration: 0.1)) { scan = false } }
    }

    private struct Scene: View, Animatable {
        let light: Light
        var come: CGFloat
        var open: CGFloat
        var scan: CGFloat
        var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
            get { AnimatablePair(come, AnimatablePair(open, scan)) }
            set { come = newValue.first; open = newValue.second.first; scan = newValue.second.second }
        }
        @Environment(\.colorScheme) private var scheme
        private var dark: Bool { scheme == .dark }
        private var tint: Color { light == .go ? Led.green : light == .no ? Led.red : Led.amber }

        var body: some View {
            Canvas { g, _ in
                var g = g
                g.translateBy(x: 0, y: -198)
                track(g)
                let t = come
                TrainFront.draw(g, x: 180.5, y: mix(256, 406, t), k: mix(0.13, 1.16, t), lamp: mix(0.7, 1, t))
                platform(g)
                for d in [-1.0, 1.0] { glass(g, d) }
                for d in [-1.0, 1.0] { post(g, d) }
            }
        }

        /// السكة إلى الأفق
        private func track(_ g: GraphicsContext) {
            let base = dark ? ink(0x96BEBE) : ink(0x14464C)
            var bed = Path()
            bed.addLines([CGPoint(x: 164.5, y: 250), CGPoint(x: 196.5, y: 250), CGPoint(x: 298.5, y: 418), CGPoint(x: 62.5, y: 418)])
            bed.closeSubpath()
            g.fill(bed, with: .linearGradient(Gradient(colors: [base.opacity(0), base.opacity(0.17)]), startPoint: CGPoint(x: 0, y: 250), endPoint: CGPoint(x: 0, y: 440)))
            for i in 0..<9 {
                let t = CGFloat(pow(Double(i) / 8, 2.1)), y = mix(254, 414, t), h = mix(1, 9, t), w = mix(18, 96, t)
                g.fill(Path(roundedRect: CGRect(x: 180.5 - w, y: y - h / 2, width: 2 * w, height: h), cornerRadius: h / 3), with: .color(base.opacity(Double(mix(0.05, 0.22, t)))))
            }
            for d in [-1.0, 1.0] {
                var rail = Path()
                rail.addLines([CGPoint(x: 180.5 + d * 9, y: 250), CGPoint(x: 180.5 + d * 70, y: 418), CGPoint(x: 180.5 + d * 76, y: 418), CGPoint(x: 180.5 + d * 10.3, y: 250)])
                rail.closeSubpath()
                g.fill(rail, with: .color(dark ? ink(0xD6E4E2, 0.6) : ink(0x284A50, 0.55)))
            }
        }

        /// حافة الرصيف وشريط اللمس الأصفر
        private func platform(_ g: GraphicsContext) {
            let stone = ink(dark ? 0x1B2528 : 0xC9D3D2)
            var slab = Path()
            slab.addLines([CGPoint(x: 14, y: 418), CGPoint(x: 347, y: 418), CGPoint(x: 380, y: 516), CGPoint(x: -19, y: 516)])
            slab.closeSubpath()
            g.fill(slab, with: .linearGradient(Gradient(colors: [stone, stone.opacity(0)]), startPoint: CGPoint(x: 0, y: 418), endPoint: CGPoint(x: 0, y: 512)))
            g.fill(Path(CGRect(x: 14, y: 416.5, width: 333, height: 2.6)), with: .color(ink(dark ? 0x2B383B : 0xE6ECEA)))
            var strip = Path()
            strip.addLines([CGPoint(x: 10, y: 428), CGPoint(x: 351, y: 428), CGPoint(x: 356, y: 446), CGPoint(x: 5, y: 446)])
            strip.closeSubpath()
            g.fill(strip, with: .color(ink(0xF0B429)))
            var dots = Path()
            for r in 0..<2 { for i in 0..<34 { dots.addEllipse(in: CGRect(x: mix(14, 347, CGFloat(i) / 33) - 2.5, y: 430.9 + CGFloat(r) * 8.5, width: 5, height: 3.2)) } }
            g.fill(dots, with: .color(ink(0x784A00, 0.42)))
        }

        /// مصراع زجاج يدخل في عموده
        private func glass(_ g: GraphicsContext, _ d: CGFloat) {
            let post = 180.5 + d * 106, edge = 180.5 + d * 3
            var c = g
            c.clip(to: Path(d < 0 ? CGRect(x: post + 11, y: 198, width: 400, height: 320) : CGRect(x: -40, y: 198, width: post - 11 + 40, height: 320)))
            c.translateBy(x: d * open * 88, y: 0)
            var rim = Path()
            rim.move(to: CGPoint(x: edge + d * 26, y: 246))
            rim.addQuadCurve(to: CGPoint(x: edge, y: 272), control: CGPoint(x: edge, y: 246))
            rim.addLine(to: CGPoint(x: edge, y: 388))
            rim.addQuadCurve(to: CGPoint(x: edge + d * 14, y: 402), control: CGPoint(x: edge, y: 402))
            var pane = rim
            pane.addLine(to: CGPoint(x: post, y: 402))
            pane.addLine(to: CGPoint(x: post, y: 246))
            pane.closeSubpath()
            c.fill(pane, with: .linearGradient(Gradient(colors: [ink(0x78D6D0, 0.34), ink(0x78D6D0, 0.16)]), startPoint: CGPoint(x: edge, y: 0), endPoint: CGPoint(x: post, y: 0)))
            var shine = c
            shine.clip(to: pane)
            var beam = Path()
            beam.addLines([CGPoint(x: 180.5 + d * 58, y: 240), CGPoint(x: 180.5 + d * 82, y: 240), CGPoint(x: 180.5 + d * 50, y: 410), CGPoint(x: 180.5 + d * 26, y: 410)])
            beam.closeSubpath()
            shine.fill(beam, with: .color(.white.opacity(0.13)))
            c.stroke(rim, with: .color(tint), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }

        /// عمود: شاشة سوداء فيها الإشارة أو القارئ، وشريط ضوء
        private func post(_ g: GraphicsContext, _ d: CGFloat) {
            let x = 180.5 + d * 128
            g.fill(Path(ellipseIn: CGRect(x: x - 40, y: 430, width: 80, height: 14)), with: .color(.black.opacity(0.28)))
            let body = Path(roundedRect: CGRect(x: x - 34, y: 206, width: 68, height: 232), cornerRadii: RectangleCornerRadii(topLeading: 24, bottomLeading: 7, bottomTrailing: 7, topTrailing: 24), style: .continuous)
            g.fill(body, with: .linearGradient(Gradient(stops: [.init(color: ink(dark ? 0x36474C : 0xDFE7E6), location: 0), .init(color: ink(dark ? 0x4D6167 : 0xFFFFFF), location: 0.35), .init(color: ink(dark ? 0x1F2C30 : 0xAEBCBD), location: 1)]),
                                               startPoint: CGPoint(x: x - 34, y: 0), endPoint: CGPoint(x: x + 34, y: 0)))
            g.stroke(body, with: .color(dark ? .white.opacity(0.14) : ink(0x0A3238, 0.22)), lineWidth: 1)
            g.fill(Path(roundedRect: CGRect(x: x - 26, y: 214, width: 52, height: 62), cornerRadius: 18, style: .continuous), with: .color(ink(0x0B1013)))
            let pen = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            var mark = Path()
            if d > 0 {
                for i in 0..<3 {
                    let r = 8 + CGFloat(i) * 7.5
                    mark.move(to: CGPoint(x: x - 13 + r * cos(0.75), y: 245 - r * sin(0.75)))
                    mark.addArc(center: CGPoint(x: x - 13, y: 245), radius: r, startAngle: .radians(-0.75), endAngle: .radians(0.75), clockwise: false)
                }
            } else if light == .go {
                mark.addLines([CGPoint(x: x, y: 257), CGPoint(x: x, y: 233)])
                mark.addLines([CGPoint(x: x - 10, y: 243), CGPoint(x: x, y: 233), CGPoint(x: x + 10, y: 243)])
            } else {
                mark.addEllipse(in: CGRect(x: x - 13, y: 232, width: 26, height: 26))
                mark.addLines([CGPoint(x: x - 6, y: 245), CGPoint(x: x + 6, y: 245)])
            }
            g.stroke(mark, with: .color(tint), style: pen)
            // الشريط: نقطة تصعد وتنزل وهو ينظر، ثم يمتلئ
            g.fill(Path(roundedRect: CGRect(x: x - 3, y: 292, width: 6, height: 104), cornerRadius: 3), with: .color(tint.opacity(0.28)))
            let full = light == .go || light == .no
            g.fill(Path(roundedRect: CGRect(x: x - 3, y: full ? 292 : mix(374, 292, light == .look ? scan : 0), width: 6, height: full ? 104 : 22), cornerRadius: 3), with: .color(tint))
        }
    }
}

/// واجهة القطار نفسه الذي على الغلاف، وقاعدته على السكة
private enum TrainFront {
    static func draw(_ base: GraphicsContext, x: CGFloat, y: CGFloat, k: CGFloat, lamp: CGFloat) {
        var g = base
        g.translateBy(x: x, y: y)
        g.scaleBy(x: k, y: k)
        g.fill(Path(roundedRect: CGRect(x: -52, y: -16, width: 104, height: 14), cornerRadius: 5), with: .color(ink(0x0C1A1E)))
        var body = Path()
        body.move(to: CGPoint(x: -60, y: -14))
        body.addLine(to: CGPoint(x: -62, y: -92))
        body.addCurve(to: CGPoint(x: 0, y: -147), control1: CGPoint(x: -61, y: -132), control2: CGPoint(x: -40, y: -146))
        body.addCurve(to: CGPoint(x: 62, y: -92), control1: CGPoint(x: 40, y: -146), control2: CGPoint(x: 61, y: -132))
        body.addLine(to: CGPoint(x: 60, y: -14))
        body.closeSubpath()
        g.fill(body, with: .linearGradient(Gradient(stops: [.init(color: ink(0xC9D6D6), location: 0), .init(color: ink(0xFBFDFC), location: 0.2), .init(color: ink(0xF4F8F7), location: 0.8), .init(color: ink(0xB9C8C9), location: 1)]),
                                           startPoint: CGPoint(x: -62, y: 0), endPoint: CGPoint(x: 62, y: 0)))
        var band = g
        band.clip(to: body)
        band.fill(Path(CGRect(x: -70, y: -46, width: 140, height: 18)), with: .color(Tram.teal))
        band.fill(Path(CGRect(x: -70, y: -28, width: 140, height: 20)), with: .color(Tram.deep))
        var pane = Path()
        pane.move(to: CGPoint(x: -50, y: -62))
        pane.addLine(to: CGPoint(x: -52, y: -96))
        pane.addCurve(to: CGPoint(x: 0, y: -133), control1: CGPoint(x: -50, y: -124), control2: CGPoint(x: -34, y: -132))
        pane.addCurve(to: CGPoint(x: 52, y: -96), control1: CGPoint(x: 34, y: -132), control2: CGPoint(x: 50, y: -124))
        pane.addLine(to: CGPoint(x: 50, y: -62))
        pane.addQuadCurve(to: CGPoint(x: -50, y: -62), control: CGPoint(x: 0, y: -54))
        pane.closeSubpath()
        g.fill(pane, with: .linearGradient(Gradient(colors: [ink(0x0A2029), ink(0x17404B)]), startPoint: CGPoint(x: 0, y: -133), endPoint: CGPoint(x: 0, y: -58)))
        var inside = g
        inside.clip(to: pane)
        var beam = Path()
        beam.addLines([CGPoint(x: -44, y: -140), CGPoint(x: -8, y: -140), CGPoint(x: -36, y: -50), CGPoint(x: -72, y: -50)])
        beam.closeSubpath()
        inside.fill(beam, with: .color(.white.opacity(0.10)))
        g.fill(Path(roundedRect: CGRect(x: -30, y: -128, width: 60, height: 15), cornerRadius: 3), with: .color(ink(0x0A0D0F)))
        var dots = Path()
        for i in 0..<9 { dots.addEllipse(in: CGRect(x: -21.35 + CGFloat(i) * 5, y: -121.85, width: 2.7, height: 2.7)) }
        g.fill(dots, with: .color(Led.amber))
        for s in [-41.0, 41.0] {
            g.fill(Path(roundedRect: CGRect(x: s - 11, y: -44, width: 22, height: 13), cornerRadius: 6.5), with: .color(ink(0x0B2B33)))
            let c = CGPoint(x: s, y: -37.5)
            g.fill(Path(ellipseIn: CGRect(x: s - 4.6, y: -42.1, width: 9.2, height: 9.2)), with: .color(ink(0xFFF7D6, Double(mix(0.35, 1, lamp)))))
            g.fill(Path(ellipseIn: CGRect(x: s - 30, y: -67.5, width: 60, height: 60)), with: .radialGradient(Gradient(colors: [ink(0xFFF0BE, 0.75 * Double(lamp)), ink(0xFFF0BE, 0)]), center: c, startRadius: 0, endRadius: 30))
        }
        g.fill(Path(roundedRect: CGRect(x: -9, y: -20, width: 18, height: 8), cornerRadius: 3), with: .color(ink(0x22343A)))
    }
}

// MARK: الترام في الشاشة الرئيسية

/// بطاقة المواصلات خارج الكومة: ترام واقف أسفل الشاشة. تلمسه فينطلق وتطلع البطاقة
struct TramDock: View {
    static let height: CGFloat = 88
    let doc: Doc
    let away: Bool          // وثيقة مفتوحة، فلا ترام على الشاشة
    let open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var x: CGFloat = 0
    @State private var near = false         // وصل أول مرة

    private var warn: Bool { doc.validity?.warn == true }
    private var line: String { warn ? doc.validity?.text ?? doc.name : doc.name }

    var body: some View {
        GeometryReader { g in
            let far = g.size.width + 70
            Button(action: open) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(Doors(word: line, warn: warn))
                .offset(x: calm ? 0 : x)
                .opacity(calm && away ? 0 : 1)
                .onChange(of: away) { _, gone in
                    guard !calm, !Demo.still else { x = 0; return }
                    // ينطلق إلى اليسار حيث مصباحه، ويأتي من اليمين
                    if gone { withAnimation(.timingCurve(0.6, 0, 0.9, 0.5, duration: 0.40).speed(1 / Demo.pace)) { x = -far } } else { arrive(far, 0.10) }
                }
                .onAppear {
                    guard !near else { return }
                    near = true
                    if !calm, !Demo.still, !away { arrive(far, 0.25) }
                }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: Self.height)
        .simultaneousGesture(DragGesture(minimumDistance: 18).onEnded { if $0.translation.height < -24 { open() } })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(warn ? L("%1$@، %2$@", doc.name, line) : doc.name).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("card-transit")
        .accessibilityAction { open() }
    }
    private func arrive(_ far: CGFloat, _ wait: Double) {
        x = far
        withAnimation(.timingCurve(0.08, 0.78, 0.18, 1, duration: 0.85).delay(wait).speed(1 / Demo.pace)) { x = 0 }
    }

    /// أبوابه تنفتح تحت إصبعك
    private struct Doors: ButtonStyle {
        let word: String
        let warn: Bool
        func makeBody(configuration: Configuration) -> some View {
            ZStack {
                TramSide(word: word, warn: warn, door: configuration.isPressed ? 1 : 0)
                configuration.label
            }
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.spring(duration: 0.28, bounce: 0.1), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, on in if on { tap(.soft) } }
        }
    }
}

private struct TramSide: View, Animatable {
    let word: String
    let warn: Bool
    var door: CGFloat
    var animatableData: CGFloat { get { door } set { door = newValue } }
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        Canvas { g, size in
            let w = size.width
            // السكة والعجلات
            g.fill(Path(roundedRect: CGRect(x: -20, y: 82, width: w + 40, height: 2), cornerRadius: 1), with: .color(dark ? ink(0xD6E4E2, 0.55) : ink(0x284A50, 0.5)))
            for x in [54, 86, w - 86, w - 54] {
                g.fill(Path(ellipseIn: CGRect(x: x - 7.5, y: 67, width: 15, height: 15)), with: .color(ink(0x10272D)))
                g.fill(Path(ellipseIn: CGRect(x: x - 2.8, y: 71.7, width: 5.6, height: 5.6)), with: .color(ink(0x8FA5A8)))
            }
            for x in [37, w - 103] { g.fill(Path(roundedRect: CGRect(x: x, y: 65, width: 66, height: 9), cornerRadius: 4), with: .color(ink(0x10272D))) }
            var body = Path()
            body.move(to: CGPoint(x: 8, y: 69))
            body.addCurve(to: CGPoint(x: 3, y: 55), control1: CGPoint(x: 0, y: 69), control2: CGPoint(x: 0, y: 60))
            body.addLine(to: CGPoint(x: 23, y: 15))
            body.addCurve(to: CGPoint(x: 48, y: 3), control1: CGPoint(x: 28, y: 5), control2: CGPoint(x: 36, y: 3))
            body.addLine(to: CGPoint(x: w - 48, y: 3))
            body.addCurve(to: CGPoint(x: w - 23, y: 15), control1: CGPoint(x: w - 36, y: 3), control2: CGPoint(x: w - 28, y: 5))
            body.addLine(to: CGPoint(x: w - 3, y: 55))
            body.addCurve(to: CGPoint(x: w - 8, y: 69), control1: CGPoint(x: w, y: 60), control2: CGPoint(x: w, y: 69))
            body.closeSubpath()
            var lifted = g
            lifted.addFilter(.shadow(color: .black.opacity(0.42), radius: 8, y: 4))
            lifted.fill(body, with: .linearGradient(Gradient(stops: [.init(color: .white, location: 0), .init(color: ink(0xEDF3F2), location: 0.7), .init(color: ink(0xD3DEDD), location: 1)]), startPoint: CGPoint(x: 0, y: 3), endPoint: CGPoint(x: 0, y: 69)))
            var band = g
            band.clip(to: body)
            band.fill(Path(CGRect(x: 0, y: 55, width: w, height: 7.5)), with: .color(Tram.teal))
            band.fill(Path(CGRect(x: 0, y: 62.5, width: w, height: 8)), with: .color(Tram.deep))
            // شريط النوافذ
            var glass = Path()
            glass.move(to: CGPoint(x: 16, y: 50))
            glass.addLine(to: CGPoint(x: 33, y: 16.5))
            glass.addQuadCurve(to: CGPoint(x: 43, y: 11), control: CGPoint(x: 36, y: 11))
            glass.addLine(to: CGPoint(x: w - 43, y: 11))
            glass.addQuadCurve(to: CGPoint(x: w - 33, y: 16.5), control: CGPoint(x: w - 36, y: 11))
            glass.addLine(to: CGPoint(x: w - 16, y: 50))
            glass.closeSubpath()
            g.fill(glass, with: .color(ink(0x08161A)))
            var inside = g
            inside.clip(to: glass)
            for x in [46, w * 0.42, w * 0.66] {
                var beam = Path()
                beam.addLines([CGPoint(x: x, y: 5), CGPoint(x: x + 24, y: 5), CGPoint(x: x - 4, y: 54), CGPoint(x: x - 28, y: 54)])
                beam.closeSubpath()
                inside.fill(beam, with: .color(.white.opacity(0.06)))
            }
            // الباب، وهو مكان اللمس: رمز التقريب عليه
            let d = w - 84
            g.fill(Path(roundedRect: CGRect(x: d - 21, y: 9, width: 42, height: 57), cornerRadius: 3), with: .color(ink(0xFFE3A0)))
            for s in [-1.0, 1.0] {
                let x = d + (s < 0 ? -20.6 : 0.6) + s * door * 13
                g.fill(Path(roundedRect: CGRect(x: x, y: 9.5, width: 20, height: 56), cornerRadius: 2.5), with: .color(ink(0xF0B429)))
                g.fill(Path(roundedRect: CGRect(x: x + 3.6, y: 15, width: 12.8, height: 28), cornerRadius: 3), with: .color(ink(0x0C2026)))
            }
            // المصباحان
            g.fill(Path(ellipseIn: CGRect(x: -18, y: 29, width: 60, height: 60)), with: .radialGradient(Gradient(colors: [ink(0xFFF0BE, 0.7), ink(0xFFF0BE, 0)]), center: CGPoint(x: 12, y: 59), startRadius: 0, endRadius: 30))
            g.fill(Path(ellipseIn: CGRect(x: 7.5, y: 55.2, width: 10, height: 7.6)), with: .color(ink(0xFFF3C4)))
            g.fill(Path(ellipseIn: CGRect(x: w - 17, y: 56, width: 8.4, height: 6.4)), with: .color(ink(0xEF4E3E)))
            // الكلمة في النوافذ
            let p: CGFloat = 1.5, from: CGFloat = 42, cols = max(40, Int((d - 21 - 8 - from) / p))
            Led.draw(g, Led.bits(word, cols: cols, rows: 24, size: 23), at: CGPoint(x: from, y: 12.6), pitch: p, color: warn ? Led.red : Led.amber, faint: 0.05)
        }
    }
}
