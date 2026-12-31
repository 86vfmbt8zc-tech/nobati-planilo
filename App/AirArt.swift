import SwiftUI

/// أشكال تذكرة الطائرة. تبدّلها من التذكرة نفسها، والبطاقة في أول شاشة تتبعها
enum AirLook: Int, CaseIterable, Identifiable {
    case map, window, board, tag, sky, cockpit, retro
    var id: Int { rawValue }
    var name: String { [L("الخريطة"), L("نافذة الطائرة"), L("لوحة المغادرة"), L("بطاقة الحقيبة"), L("الشروق والغروب"), L("شاشة الطيّار"), L("تذكرة زمان")][rawValue] }

    /// لون الكتابة على وجه البطاقة: أعلاها وأسفلها
    var title: Color { switch self { case .window: return hue(0x1B2140); case .board: return hue(0x17191C); case .retro: return hue(0x142468); default: return .white } }
    var foot: Color { self == .window ? hue(0x1B2140) : .white }
    /// خلف الرمز حين يكبر، والكتابة فوقه
    var tone: (base: Color, text: Color, line: Color) {
        switch self {
        case .map, .sky: return (hue(0x0A1038), .white, hue(0xC9B9D2))
        case .window: return (hue(0xE6E4DF), hue(0x1B2140), hue(0x7A7C86))
        case .board: return (hue(0x101215), hue(0xF4EFE2), hue(0xFFCB2E))
        case .tag: return (hue(0x142468), hue(0xF8F4E8), hue(0x7D7768))
        case .cockpit: return (hue(0x15181C), .white, hue(0x46D6E8))
        case .retro: return (hue(0xF6ECD4), hue(0x142468), hue(0xB3202C))
        }
    }
    /// حافتها من الصورة نفسها، فلا نقصّها
    var bare: Bool { self == .tag || self == .retro }
}

private func hue(_ h: UInt32) -> Color { Color(red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
/// المقاسات كلها على تذكرة عرضها 361، يمينها أولها في العربية. في غيرها تنعكس
private var mirror: CGFloat { Lingo.arabic ? 1 : -1 }
private func mx(_ x: CGFloat) -> CGFloat { Lingo.arabic ? x : 361 - x }

extension Doc {
    var air: AirLook { rail == nil ? form.flatMap { AirLook(rawValue: $0) } ?? .map : .map }
}

// MARK: كلمة في مكانها

/// x أول الكلمة أو آخرها، وy السطر الذي تقف عليه
private struct Glyph: View {
    let s: String
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat
    let color: Color
    let k: CGFloat
    var weight = Font.Weight.medium
    var end = false
    var mid = false
    var kufi = false
    var room: CGFloat = 170

    var body: some View {
        let right = Lingo.arabic != end, at = mx(x)
        let box: CGFloat = mid ? at : right ? at - room / 2 : at + room / 2
        Text(s).font(kufi ? .custom("KhaznaKufi-SemiBold", fixedSize: size * k) : .system(size: size * k, weight: weight)).monospacedDigit()
            .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.45)
            .environment(\.layoutDirection, Lingo.flow)
            .frame(width: room * k, alignment: mid ? .center : right ? .trailing : .leading)
            .position(x: box * k, y: (y - 0.355 * size) * k)
    }
}

/// خانات الرحلة: اسم صغير وتحته القيمة
private struct Cells: View {
    let l: [(String, String)]
    let y: CGFloat
    let k: CGFloat
    let dim: Color
    let ink: Color
    var from: CGFloat = 338
    var step: CGFloat = 108
    var row: CGFloat = 52
    var size: CGFloat = 18
    var body: some View {
        ForEach(Array(l.prefix(4).enumerated()), id: \.offset) { i, c in
            let x = from - CGFloat(i % 2) * step, t = y + CGFloat(i / 2) * row
            Glyph(s: c.0, x: x, y: t, size: 11.5, color: dim, k: k, room: step - 6)
            Glyph(s: c.1, x: x, y: t + 21, size: size, color: ink, k: k, weight: .semibold, room: step - 6)
        }
    }
}

// MARK: النافذة

/// السماء كما تراها من مقعدك في ساعة رحلتك، والغيم يمشي ببطء
private struct Clouds: View {
    let sky: RailSky
    let size: CGSize            // ما يظهر منها
    var still = false
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var far = false
    var body: some View {
        let w = size.height * 330 / 290
        Image("Air/sky-" + sky.rawValue).resizable().frame(width: max(w, size.width * 1.25), height: size.height)
            .offset(x: far ? -(max(w, size.width * 1.25) - size.width) : 0)
            .frame(width: size.width, height: size.height, alignment: .leading).clipped()
            .task {
                guard !still, !calm, !Demo.still else { return }
                withAnimation(.easeInOut(duration: 46).repeatForever(autoreverses: true)) { far = true }
            }
    }
}

private struct WindowScene: View {
    let sky: RailSky
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var up = false
    var body: some View {
        let h: CGFloat = 290
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .top) {
                Clouds(sky: sky, size: CGSize(width: 197 * k, height: h * k))
                Image("Air/wing").resizable().colorMultiply(sky == .night ? Color(white: 0.42) : .white)
                shade.offset(y: up ? -(h - 54) * k : 4 * k)
                // انعكاس خفيف على الزجاج
                LinearGradient(stops: [.init(color: .white.opacity(0.13), location: 0), .init(color: .clear, location: 0.42)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .frame(width: 197 * k, height: h * k)
            .clipShape(RoundedRectangle(cornerRadius: 92 * k, style: .circular))
            .offset(x: 82 * k, y: 34 * k)
            Image("Air/wall").resizable().allowsHitTesting(false)
        }
        .frame(width: 361 * k, height: 586 * k, alignment: .topLeading)
        .scaleEffect(x: mirror)
        .task {
            guard !up else { return }
            if calm { up = true; return }
            try? await Task.sleep(for: .seconds(0.55))
            guard !Task.isCancelled else { return }
            tap(.soft)
            withAnimation(.timingCurve(0.30, 0.02, 0.16, 1, duration: 1.15)) { up = true }
            try? await Task.sleep(for: .seconds(0.95))
            if !Task.isCancelled { tap(.light) }
        }
        .accessibilityHidden(true)
    }
    private var shade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [hue(0xE4E2DC), hue(0xEDEBE6)], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .bottom) { Capsule().fill(hue(0xC4C1BA)).overlay(alignment: .top) { Capsule().fill(hue(0xA8A59E)).frame(height: 2.4 * k) }.frame(width: 50 * k, height: 7 * k).padding(.bottom, 9 * k) }
            hue(0xCBC8C1).frame(height: 6 * k)
        }
        .frame(height: 290 * k)
        .shadow(color: .black.opacity(0.35), radius: 5 * k, y: 3 * k)
    }
}

// MARK: الشروق والغروب

/// لون السماء على طول الطريق محسوب من ارتفاع الشمس في كل مكان وساعة تمر بها
private struct Heaven {
    let sun: [Double]           // خمسة أماكن من الإقلاع إلى الوصول
    let fromTown: String
    let toTown: String

    init(_ f: Flight) {
        let go = f.depart ?? Date(timeIntervalSince1970: 1_773_338_400), come = f.arrive ?? go.addingTimeInterval((f.way?.air ?? 120) * 60)
        let a = f.start, b = f.end
        sun = (0...4).map { i in
            let u = Double(i) / 4, lat = (a?.lat ?? 40) * (1 - u) + (b?.lat ?? 40) * u, lon = (a?.lon ?? 12) * (1 - u) + (b?.lon ?? 12) * u
            return RailSky.sun(go.addingTimeInterval(come.timeIntervalSince(go) * u), lat, lon)
        }
        fromTown = Self.town(a?.tz.identifier ?? "")
        toTown = Self.town(b?.tz.identifier ?? "")
    }
    /// أفق يشبه بلاد المدينة، لا مبنى بعينه
    private static func town(_ z: String) -> String {
        if ["Europe/Istanbul", "Asia/Tehran", "Asia/Karachi", "Asia/Jakarta", "Asia/Kuala_Lumpur", "Asia/Tashkent", "Asia/Samarkand", "Asia/Baku"].contains(z) { return "dome" }
        if ["Africa/Tunis", "Africa/Algiers", "Africa/Tripoli", "Africa/Cairo", "Africa/Casablanca", "Africa/Nouakchott", "Africa/Khartoum", "Asia/Riyadh", "Asia/Dubai", "Asia/Qatar", "Asia/Kuwait", "Asia/Bahrain", "Asia/Muscat", "Asia/Baghdad", "Asia/Amman", "Asia/Beirut", "Asia/Damascus", "Asia/Aden"].contains(z) { return "palm" }
        if ["Europe/Rome", "Europe/Athens", "Europe/Malta", "Europe/Madrid", "Europe/Lisbon"].contains(z) { return "arch" }
        return z.hasPrefix("Europe/") ? "gable" : "tower"
    }
    private static let scale: [(Double, UInt32)] = [(-14, 0x0A1038), (-8, 0x2C2A6B), (-4, 0x8F4A86), (-0.5, 0xEF7D6A), (4, 0xFFB36B), (11, 0xA9CFEF), (24, 0x5DA4E8), (90, 0x3E8ADC)]
    static func color(_ up: Double, dark: Double = 1) -> Color {
        let l = scale, i = l.lastIndex { $0.0 <= up } ?? 0, j = min(i + 1, l.count - 1)
        let u = i == j ? 0 : min(1, max(0, (up - l[i].0) / (l[j].0 - l[i].0)))
        func part(_ s: UInt32) -> Double { (Double(l[i].1 >> s & 255) * (1 - u) + Double(l[j].1 >> s & 255) * u) / 255 * dark }
        return Color(red: part(16), green: part(8), blue: part(0))
    }
    /// من اليمين إلى اليسار: المقاسات عربية، والمشهد كله ينعكس في غيرها
    func band(_ dark: Double = 1) -> LinearGradient {
        LinearGradient(colors: sun.map { Self.color($0, dark: dark) }, startPoint: UnitPoint(x: 0.92, y: 0), endPoint: UnitPoint(x: 0.06, y: 0))
    }
    func night(_ x: Double) -> Double {         // كم الليل هنا، من صفر إلى واحد
        let u = (1 - x) * 4, i = min(3, max(0, Int(u))), v = sun[i] + (sun[i + 1] - sun[i]) * (u - Double(i))
        return min(1, max(0, (-v - 3) / 7))
    }
}

private struct SkyScene: View, Animatable {
    let sky: Heaven
    let k: CGFloat
    var ground: CGFloat = 318       // خط الأفق
    var lift: CGFloat = 1           // كم يعلو الطريق
    let high: CGFloat
    var at: Double
    var animatableData: Double { get { at } set { at = newValue } }

    private func spot(_ t: CGFloat) -> CGPoint {
        let v = 1 - t, y = ground - 258 * lift
        let a = v * v * v, b = 3 * v * v * t, c = 3 * v * t * t, d = t * t * t
        return CGPoint(x: (a * 306 + b * 290 + c * 72 + d * 55) * k, y: (a * ground + b * y + c * y + d * ground) * k)
    }
    private var road: Path { Path { $0.move(to: spot(0)); $0.addCurve(to: spot(1), control1: CGPoint(x: 290 * k, y: (ground - 258 * lift) * k), control2: CGPoint(x: 72 * k, y: (ground - 258 * lift) * k)) } }

    var body: some View {
        let first = sky.sun[0], last = sky.sun[4], p = spot(CGFloat(at)), q = spot(CGFloat(at) + 0.01)
        ZStack(alignment: .topLeading) {
            sky.band().frame(height: ground * k)
            LinearGradient(stops: [.init(color: hue(0x0A1038).opacity(0.55), location: 0), .init(color: .clear, location: 0.62), .init(color: hue(0xFFD9A0).opacity(first > -6 || last > -6 ? 0.26 : 0.05), location: 1)], startPoint: .top, endPoint: .bottom).frame(height: ground * k)
            Canvas { c, s in
                var g = Lot(12)
                for _ in 0..<130 {
                    let x = g.next(), y = g.next(), r = 0.4 + g.next() * 1.0, o = 0.25 + g.next() * 0.7
                    let n = sky.night(x)
                    if n > 0.02 { c.fill(Path(ellipseIn: CGRect(x: x * s.width, y: y * s.height * 0.8, width: 2 * r * k, height: 2 * r * k)), with: .color(.white.opacity(o * n))) }
                }
            }
            .frame(height: ground * k)
            Group {
                if first > -3 { disc(first, 308) } else if last > -3 { disc(last, 52) }
                if last < -6 { moon(46) } else if first < -6 { moon(316) }
            }
            road.stroke(.white.opacity(0.75), style: StrokeStyle(lineWidth: 1.6 * k, lineCap: .round, dash: [1.2 * k, 6 * k]))
            road.trimmedPath(from: 0, to: max(0.001, at)).stroke(.white, style: StrokeStyle(lineWidth: 2.6 * k, lineCap: .round))
            PlaneShape().fill(.white).frame(width: 34 * k, height: 36 * k).rotationEffect(.radians(atan2(q.y - p.y, q.x - p.x) + .pi / 2)).position(p)
            town(sky.fromTown, first, 288, 0.98)
            town(sky.toTown, last, 70, 1.02)
            sky.band(0.30).frame(height: (high - ground + 1) * k).offset(y: (ground - 1) * k)
        }
        .frame(width: 361 * k, height: high * k, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
        .scaleEffect(x: mirror)
        .accessibilityHidden(true)
    }
    private func disc(_ up: Double, _ x: CGFloat) -> some View {
        let y = ground - 16 - min(max(CGFloat(up), 0), 42) / 42 * 150 * lift
        return ZStack {
            Circle().fill(RadialGradient(colors: [hue(0xFFF0B8).opacity(0.85), hue(0xFFF0B8).opacity(0)], center: .center, startRadius: 12 * k, endRadius: 78 * k)).frame(width: 156 * k, height: 156 * k)
            Circle().fill(hue(0xFFF3CD)).frame(width: 46 * k, height: 46 * k)
        }
        .position(x: x * k, y: y * k)
    }
    private func moon(_ x: CGFloat) -> some View {
        let d = 36 * k
        return Circle().fill(hue(0xFDF6DE)).frame(width: d, height: d)
            .mask { ZStack { Rectangle(); Circle().frame(width: d * 0.92, height: d * 0.92).offset(x: d * 0.32, y: -d * 0.12).blendMode(.destinationOut) }.compositingGroup() }
            .position(x: x * k, y: (ground - 222 * lift) * k)
    }
    private func town(_ n: String, _ up: Double, _ x: CGFloat, _ z: CGFloat) -> some View {
        Image("Air/city-" + n).resizable().foregroundStyle(Heaven.color(up, dark: 0.24)).frame(width: 132 * z * k, height: 70 * z * k)
            .position(x: x * k, y: (ground - 35 * z + 0.5) * k)
    }
}
/// أرقام مبعثرة، هي نفسها كل مرة
private struct Lot {
    private var s: UInt64
    init(_ n: UInt64) { s = n &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> Double { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Double(s % 100_000) / 100_000 }
}

// MARK: شاشة الطيّار

/// الساحل الحقيقي مرسومًا كما يراه الطيّار: وجهته أمامه دائمًا
private struct Scope: View {
    let flight: Flight
    let a: CGPoint              // أين الإقلاع على الشاشة
    let b: CGPoint              // وأين الوصول
    let size: CGSize
    let k: CGFloat
    @Environment(\.displayScale) private var scale
    @State private var im: UIImage?
    var body: some View {
        ZStack { hue(0x010204); if let im { Image(uiImage: im).resizable().transition(.opacity) } }
            .frame(width: size.width * k, height: size.height * k)
            .task(id: "\(flight.from)\(flight.to)\(Int(size.width * k))") {
                let f = flight, p = a, q = b, s = size, z = k * scale
                let u = await Task.detached(priority: .userInitiated) { Self.draw(f, p, q, s, z) }.value
                withAnimation(.easeOut(duration: 0.5)) { im = u }
            }
    }
    nonisolated private static func draw(_ f: Flight, _ a: CGPoint, _ b: CGPoint, _ size: CGSize, _ scale: CGFloat) -> UIImage? {
        guard let s = f.start, let e = f.end, s.code != e.code else { return nil }
        let p = Coast.flat(s.lon, s.lat), q = Coast.flat(e.lon, e.lat), m = q - p
        let far = (m.x * m.x + m.y * m.y).squareRoot()
        guard far > 1e-6 else { return nil }
        let dx = Double(b.x - a.x), dy = Double(b.y - a.y), z = (dx * dx + dy * dy).squareRoot() / far, turn = atan2(dy, dx) - atan2(m.y, m.x)
        let co = cos(turn) * z, si = sin(turn) * z
        func pt(_ v: SIMD2<Double>) -> CGPoint { let x = v.x - p.x, y = v.y - p.y; return CGPoint(x: Double(a.x) + x * co - y * si, y: Double(a.y) + x * si + y * co) }
        let reach = Double(max(size.width, size.height)) * 1.5 / z, mid = (p + q) / 2
        let land = CGMutablePath()
        for r in Coast.rings where r.high.x > mid.x - reach && r.low.x < mid.x + reach && r.high.y > mid.y - reach && r.low.y < mid.y + reach {
            var line: [CGPoint] = []
            for v in r.points {
                let c = pt(v)
                if let l = line.last, abs(l.x - c.x) + abs(l.y - c.y) < 0.8 { continue }
                line.append(c)
            }
            guard line.count > 2 else { continue }
            land.addLines(between: line)
            land.closeSubpath()
        }
        let g = UIGraphicsImageRendererFormat()
        g.scale = scale
        return UIGraphicsImageRenderer(size: size, format: g).image { x in
            let c = x.cgContext
            c.addPath(land)
            c.setFillColor(UIColor(red: 0.05, green: 0.27, blue: 0.13, alpha: 0.75).cgColor)
            c.fillPath(using: .evenOdd)
            c.addPath(land)
            c.setLineJoin(.round)
            c.setLineWidth(0.9)
            c.setStrokeColor(UIColor(red: 0.18, green: 0.68, blue: 0.36, alpha: 0.95).cgColor)
            c.strokePath()
        }
    }
    /// الاتجاه بالدرجات من الشمال
    static func course(_ f: Flight) -> Int? {
        guard let s = f.start, let e = f.end, s.code != e.code else { return nil }
        let m = Coast.flat(e.lon, e.lat) - Coast.flat(s.lon, s.lat)
        let d = Int((atan2(m.x, -m.y) * 180 / .pi).rounded())
        return (d + 360) % 360
    }
}

private struct Compass: Shape {
    let head: Int
    let big: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k = r.width / 361, c = CGPoint(x: 180.5 * k, y: 300 * k)
        for v in stride(from: (head - 70) / 5 * 5, through: head + 70, by: 5) where (v % 10 == 0) == big && abs(v - head) <= 70 {
            let a = CGFloat(v - head - 90) * .pi / 180, n = 226 * k, m = n - (big ? 12 : 6.5) * k
            p.move(to: CGPoint(x: c.x + n * cos(a), y: c.y + n * sin(a)))
            p.addLine(to: CGPoint(x: c.x + m * cos(a), y: c.y + m * sin(a)))
        }
        return p
    }
}

private struct CockpitScene: View, Animatable {
    let flight: Flight
    let k: CGFloat
    var at: Double                  // الطريق يُرسم حتى هنا
    var spin: Double                // البوصلة تدور حتى تقف على الوجهة
    var animatableData: AnimatablePair<Double, Double> { get { .init(at, spin) } set { at = newValue.first; spin = newValue.second } }
    private static let pink = Color(red: 1, green: 0.31, blue: 0.91)

    var body: some View {
        let head = Scope.course(flight) ?? 0, a = CGPoint(x: 180.5, y: 286), b = CGPoint(x: 180.5, y: 112), done = flight.progress() ?? 0
        ZStack(alignment: .topLeading) {
            Scope(flight: flight, a: a, b: b, size: CGSize(width: 361, height: 410), k: k)
            ForEach([75, 150], id: \.self) { (r: CGFloat) in
                Path { $0.addArc(center: CGPoint(x: 180.5 * k, y: 300 * k), radius: r * k, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false) }
                    .stroke(.white.opacity(0.42), style: StrokeStyle(lineWidth: k, dash: [5 * k, 7 * k]))
            }
            Group {
                Path { $0.addArc(center: CGPoint(x: 180.5 * k, y: 300 * k), radius: 226 * k, startAngle: .degrees(-160), endAngle: .degrees(-20), clockwise: false) }.stroke(.white, lineWidth: 1.6 * k)
                Compass(head: head, big: true).stroke(.white, lineWidth: 1.6 * k)
                Compass(head: head, big: false).stroke(.white, lineWidth: 1.3 * k)
                ForEach(Array(stride(from: (head - 60) / 30 * 30, through: head + 62, by: 30)), id: \.self) { v in
                    let t = CGFloat(v - head - 90) * .pi / 180
                    if abs(v - head) <= 62 {
                        Text(verbatim: digits(((v + 360) % 360) / 10)).font(.system(size: 15 * k, weight: .semibold)).foregroundStyle(.white).rotationEffect(.degrees(Double(v - head)))
                            .position(x: (180.5 + 201 * cos(t)) * k, y: (300 + 201 * sin(t)) * k)
                    }
                }
            }
            .rotationEffect(.degrees(spin), anchor: UnitPoint(x: 0.5, y: 300.0 / 410))
            Path { $0.move(to: CGPoint(x: a.x * k, y: a.y * k)); $0.addLine(to: CGPoint(x: b.x * k, y: b.y * k)) }.trimmedPath(from: 0, to: max(0.001, at)).stroke(Self.pink, style: StrokeStyle(lineWidth: 2.6 * k, lineCap: .round))
            // الوجهة: نجمة نقاط الطريق
            Star4().fill(hue(0x010204)).overlay { Star4().stroke(Self.pink, lineWidth: 1.7 * k) }.frame(width: 17 * k, height: 17 * k).scaleEffect(at > 0.97 ? 1 : 0.01).position(x: b.x * k, y: b.y * k)
            // نحن: مثلث الطيّار، على الطريق إن كنت في الجو
            Path { p in p.move(to: CGPoint(x: 11 * k, y: 0)); p.addLine(to: CGPoint(x: 22 * k, y: 30 * k)); p.addLine(to: CGPoint(x: 0, y: 30 * k)); p.closeSubpath() }
                .stroke(.white, style: StrokeStyle(lineWidth: 2 * k, lineJoin: .round)).frame(width: 22 * k, height: 30 * k)
                .position(x: a.x * k, y: (a.y + 13 + (b.y - a.y) * done) * k)
            // الاتجاه
            Path { p in p.move(to: CGPoint(x: 180.5 * k, y: 74 * k)); p.addLine(to: CGPoint(x: 173.5 * k, y: 61 * k)); p.addLine(to: CGPoint(x: 187.5 * k, y: 61 * k)); p.closeSubpath() }.stroke(.white, lineWidth: 1.6 * k)
            Text(verbatim: digits(String(format: "%03d", head))).font(.system(size: 16 * k, weight: .semibold)).monospacedDigit().foregroundStyle(hue(0x56F08A)).frame(width: 47 * k, height: 25 * k)
                .background(hue(0x010204)).overlay { Rectangle().strokeBorder(.white, lineWidth: 1.4 * k) }.position(x: 180.5 * k, y: 42 * k)
            // انعكاس على الزجاج
            LinearGradient(stops: [.init(color: .white.opacity(0.10), location: 0), .init(color: .white.opacity(0.02), location: 0.42), .init(color: .clear, location: 0.43)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .frame(width: 361 * k, height: 410 * k, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
    }
}
private struct Star4: Shape {
    func path(in r: CGRect) -> Path {
        let l = [CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.midY)], o = r.width * 0.11
        let c = [CGPoint(x: r.midX + o, y: r.midY - o), CGPoint(x: r.midX + o, y: r.midY + o), CGPoint(x: r.midX - o, y: r.midY + o), CGPoint(x: r.midX - o, y: r.midY - o)]
        return Path { p in p.move(to: l[0]); for i in 0..<4 { p.addQuadCurve(to: l[(i + 1) % 4], control: c[i]) }; p.closeSubpath() }
    }
}

// MARK: اللوحة

/// رمز المطار على ثلاث قلّابات
private struct Letters: View {
    let code: String
    let t: Double
    var delay = 0.0
    let size: CGSize
    var gap: CGFloat
    private static let pool = ["H", "K", "R", "E", "T", "N", "S", "A", "M", "O"]
    var body: some View {
        HStack(spacing: gap) {
            ForEach(Array(code.uppercased().prefix(3).enumerated()), id: \.offset) { i, c in
                Flap(t: t, delay: delay + Double(i) * 0.09, list: (0..<(5 + i)).map { Self.pool[($0 * 3 + i) % 10] } + [String(c)], size: size, font: .system(size: size.height * 0.74, weight: .bold))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: التذكرة

extension TicketView {
    private func say(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ c: Color, _ w: Font.Weight = .medium, end: Bool = false, kufi: Bool = false, room: CGFloat = 170) -> Glyph {
        Glyph(s: s, x: x, y: y, size: size, color: c, k: k, weight: w, end: end, kufi: kufi, room: room)
    }
    private func time(_ d: Date?, _ p: Airport?) -> String? { d.map { let c = clock($0, p?.tz); return ltr(c.time) + (c.mark.isEmpty ? "" : " " + c.mark) } }
    private var brand: String { flight.airline.isEmpty ? L("تذكرة سفر") : flight.airline }
    private var date: String { flight.depart.map { dayText($0, flight.start?.tz) } ?? "" }
    private var spoken: String {
        var l = [L("من %1$@ إلى %2$@", flight.fromCity, flight.toCity)]
        if let d = flight.depart { l.append(L("الانطلاق %@", hourText(d, flight.start?.tz))) }
        return (l + facts(length: true).map { $0.0 + " " + $0.1 }).joined(separator: L("، "))
    }
    /// الرمز في آخر التذكرة من أسفل
    private func corner(_ c: Color, _ side: CGFloat = 76, x: CGFloat = 23, y: CGFloat = 563) -> some View {
        let w: CGFloat = 156, h: CGFloat = 122
        return tile(side).foregroundStyle(c).environment(\.layoutDirection, Lingo.flow)
            .frame(width: w * k, height: h * k, alignment: Lingo.arabic ? .bottomLeading : .bottomTrailing)
            .position(x: (Lingo.arabic ? x + w / 2 : 361 - x - w / 2) * k, y: (y - h / 2) * k)
    }

    func air(_ look: AirLook) -> some View {
        ZStack {
            Group {
                switch look {
                case .map: Color.clear
                case .window: window
                case .board: departures
                case .tag: Swinging(k: k) { luggage }
                case .sky: horizon
                case .cockpit: cockpit
                case .retro: vintage
                }
            }
            .frame(width: width, height: 586 * k)
            .environment(\.layoutDirection, .leftToRight)
            .clipShape(RoundedRectangle(cornerRadius: look.bare ? 0 : 24 * k, style: .continuous))
            .id(look)
            .transition(.turned)
            if landed, stamped { arrived(look) }
            big.clipShape(RoundedRectangle(cornerRadius: 24 * k, style: .continuous))
        }
        .animation(.easeOut(duration: 0.3), value: look)
        .frame(width: width, height: 586 * k)
        .dynamicTypeSize(.large)
        .task(id: flight.over) { await press() }
    }
    private func arrived(_ look: AirLook) -> some View {
        let at: [AirLook: CGPoint] = [.window: CGPoint(x: 180, y: 250), .board: CGPoint(x: 180, y: 206), .tag: CGPoint(x: 180, y: 330), .sky: CGPoint(x: 180, y: 250), .cockpit: CGPoint(x: 90, y: 250), .retro: CGPoint(x: 258, y: 190)]
        let p = at[look] ?? CGPoint(x: 180, y: 250), dark = look == .tag || look == .retro
        return ArrivalStamp(city: flight.toCity, date: flight.arrive ?? Date(), zone: flight.end?.tz, ink: dark ? hue(0xB3202C) : .white, size: 118 * k)
            .rotationEffect(.degrees(-13)).shadow(color: dark ? .clear : .black.opacity(0.5), radius: 6 * k)
            .position(x: mx(p.x) * k, y: p.y * k)
            .environment(\.layoutDirection, .leftToRight)
            .transition(.scale(scale: 2.3).combined(with: .opacity)).allowsHitTesting(false)
    }

    // نافذة الطائرة
    private var window: some View {
        let ink = hue(0x1B2140), dim = hue(0x7A7C86)
        return ZStack {
            WindowScene(sky: RailSky(flight), k: k)
            Group {
                say(flight.fromCity, 338, 398, 31, ink, kufi: true, room: 128)
                say(flight.toCity, 23, 398, 31, ink, end: true, kufi: true, room: 128)
                if let t = time(flight.depart, flight.start) { say(t, 338, 421, 15.5, hue(0x4A5070), .semibold, room: 120) }
                if let t = time(flight.arrive, flight.end) { say(t, 23, 421, 15.5, hue(0x4A5070), .semibold, end: true, room: 120) }
                PlaneShape().fill(ink).frame(width: 21 * k, height: 23 * k).rotationEffect(.degrees(-90 * mirror)).position(x: 180.5 * k, y: 388 * k)
                Cells(l: facts(length: true), y: 468, k: k, dim: dim, ink: ink, step: 92)
                if !holder.isEmpty { say(holder, 338, 563, 13, ink, .semibold, room: 176) }
                corner(ink)
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(spoken)
    }

    // لوحة المغادرة
    private var departures: some View {
        BoardRun { t in
            ZStack(alignment: .top) {
                LinearGradient(colors: [hue(0x17191C), hue(0x0C0D0F)], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 0) {
                    HStack(spacing: 9 * k) {
                        Text(L("المغادرة")).font(.system(size: 20 * k, weight: .bold))
                        Image(systemName: "airplane.departure").font(.system(size: 18 * k, weight: .bold)).scaleEffect(x: -mirror)
                        Spacer(minLength: 6 * k)
                        Text(date).font(.system(size: 14.5 * k, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(hue(0x17191C)).padding(.horizontal, 23 * k).frame(height: 52 * k).background(hue(0xFFCB2E))
                    town(flight.from, flight.fromCity, flight.depart, flight.start, t, 0).padding(.top, 8 * k)
                    town(flight.to, flight.toCity, flight.arrive, flight.end, t, 0.18).padding(.top, 7 * k)
                    Rectangle().fill(.black).frame(height: 2 * k).overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.10)).frame(height: 1).offset(y: 1) }.padding(.top, 13 * k)
                    HStack(alignment: .bottom, spacing: 0) {
                        VStack(alignment: .leading, spacing: 9 * k) {
                            ForEach(Array(facts(length: true).prefix(4).enumerated()), id: \.offset) { i, c in
                                HStack(spacing: 8 * k) {
                                    Text(c.0).font(.system(size: 14 * k)).foregroundStyle(hue(0xA9ADB4)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 52 * k, alignment: .leading)
                                    value(c.1, t, 0.25 + Double(i) * 0.12)
                                }
                            }
                        }
                        Spacer(minLength: 6 * k)
                        VStack(alignment: .trailing, spacing: 8 * k) {
                            if !holder.isEmpty { Text(holder).font(.system(size: 13 * k, weight: .semibold)).lineLimit(2).multilineTextAlignment(.trailing).minimumScaleFactor(0.7).foregroundStyle(hue(0xF4EFE2)) }
                            tile(72).foregroundStyle(hue(0xFFCB2E))
                        }
                        .frame(maxWidth: 148 * k, alignment: .trailing)
                    }
                    .padding(.horizontal, 23 * k).padding(.top, 14 * k)
                }
                .environment(\.layoutDirection, Lingo.flow)
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(spoken)
    }
    private func town(_ code: String, _ city: String, _ d: Date?, _ p: Airport?, _ t: Double, _ wait: Double) -> some View {
        VStack(spacing: 5 * k) {
            HStack(alignment: .center) {
                Text(city).font(.custom("KhaznaKufi-SemiBold", fixedSize: 19 * k)).foregroundStyle(hue(0xFFCB2E)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 8 * k)
                if let d { FlapTime(date: d, zone: p?.tz, t: t, delay: wait + 0.1, tall: 30 * k) }
            }
            .frame(height: 32 * k)
            Letters(code: code, t: t, delay: wait, size: CGSize(width: 101 * k, height: 90 * k), gap: 6 * k)
        }
        .padding(.horizontal, 23 * k)
    }
    /// حرف لكل قلّابة، وإذا طال النص فقلّابة واحدة له
    private func value(_ s: String, _ t: Double, _ wait: Double) -> some View {
        let clean = s.filter { !"\u{2066}\u{2069} ".contains($0) }, l = clean.count <= 6 ? clean.map { String($0) } : [clean]
        let one: CGFloat = clean.count <= 5 ? 23 : 19
        return HStack(spacing: 2 * k) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                if c == ":" { Text(verbatim: ":").font(.system(size: 21 * k, weight: .semibold)).foregroundStyle(hue(0xF4EFE2)).frame(width: 8 * k).offset(y: -1.5 * k) }
                else { Flap(t: t, delay: wait + Double(i) * 0.04, list: c.count == 1 ? Flap.roll(Character(c), 4) : [" ", c], size: CGSize(width: (l.count == 1 ? 118 : one) * k, height: 36 * k), font: .system(size: 21 * k, weight: .semibold).monospacedDigit()) }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    // بطاقة الحقيبة
    private var luggage: some View {
        let ink = hue(0x10131F), dim = hue(0x7D7768)
        let strip = code.map { $0.shape == .pdf417 || $0.shape == .bars } ?? false
        return ZStack {
            Image("Air/tag").resizable().scaleEffect(x: mirror)
            Group {
                say(brand, 283, 162, 14, .white, .semibold, room: 112)
                say(date, 78, 161, 12, .white, end: true, room: 100)
                Text(verbatim: flight.to.uppercased()).font(.system(size: 94 * k, weight: .black)).tracking(-2 * k).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.5).frame(width: 216 * k).position(x: 180.5 * k, y: 219 * k)
                say(L("إلى %@", flight.toCity), 283, 286, 18, ink, kufi: true, room: 134)
                if let t = time(flight.arrive, flight.end) { say(t, 78, 285, 16.5, ink, .semibold, end: true, room: 78) }
            }
            Group {
                // الرمز العريض مكانه هنا، وإلا فرقم الرحلة نفسه خطوطًا
                if strip { tile().environment(\.layoutDirection, Lingo.flow).position(x: 180.5 * k, y: 326 * k) }
                else if !flight.number.isEmpty, let im = CodeArt.image(DocCode(shape: .bars, text: flight.number)) {
                    Image(uiImage: im).interpolation(.none).resizable().colorMultiply(hue(0xF8F4E8)).frame(width: 212 * k, height: 50 * k).clipped().position(x: 180.5 * k, y: 327 * k).accessibilityHidden(true)
                }
                Path { $0.move(to: CGPoint(x: 65 * k, y: 367 * k)); $0.addLine(to: CGPoint(x: 296 * k, y: 367 * k)) }.stroke(ink.opacity(0.5), style: StrokeStyle(lineWidth: 1.2 * k, dash: [4 * k, 4 * k]))
                say(L("من %@", flight.fromCity), 283, 394, 17, ink, kufi: true, room: 134)
                if let t = time(flight.depart, flight.start) { say(t, 78, 393, 16.5, ink, .semibold, end: true, room: 78) }
                Cells(l: facts(length: true), y: 424, k: k, dim: dim, ink: ink, from: 283, step: strip ? 104 : 62, row: 48, size: 16)
                if !holder.isEmpty { say(holder, 283, 537, 14.5, ink, .semibold, room: strip ? 200 : 118) }
                if !strip { corner(ink, 62, x: 74, y: 543) }
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(spoken)
    }

    // الشروق والغروب
    private var horizon: some View {
        let h = Heaven(flight), dim = Color.white.opacity(0.72)
        return ZStack {
            Moving(to: flight.progress() ?? 0.6, slow: 2.4) { SkyScene(sky: h, k: k, high: 586, at: $0) }
            Group {
                say(date, 338, 33, 14, .white, room: 190)
                say([flight.airline, ltr(digits(flight.number))].filter { !$0.isEmpty }.joined(separator: " "), 23, 33, 14, .white, .semibold, end: true, room: 150)
                if let a = flight.depart, let b = flight.arrive {
                    Glyph(s: ltr(lengthText(a, b)), x: 180.5, y: 172, size: 24, color: .white, k: k, weight: .bold, mid: true)
                    Glyph(s: L("المدة"), x: 180.5, y: 193, size: 12.5, color: .white.opacity(0.85), k: k, mid: true)
                }
            }
            .shadow(color: .black.opacity(0.28), radius: 3 * k)
            Group {
                say(flight.fromCity, 338, 367, 33, .white, kufi: true, room: 154)
                say(flight.toCity, 23, 367, 33, .white, end: true, kufi: true, room: 154)
                if let t = time(flight.depart, flight.start) { say(t, 338, 392, 19, hue(0xFFD9A0), .semibold) }
                if let t = time(flight.arrive, flight.end) { say(t, 23, 392, 19, h.sun[4] < -3 ? hue(0xB9C2FF) : hue(0xFFD9A0), .semibold, end: true) }
                Rectangle().fill(.white.opacity(0.18)).frame(width: 315 * k, height: 1).position(x: 180.5 * k, y: 412 * k)
                Cells(l: facts(length: false), y: 440, k: k, dim: dim, ink: .white, step: 92, row: 50, size: 19)
                if !holder.isEmpty { say(holder, 338, 553, 15, .white, .semibold, room: 178) }
                corner(.white, 82)
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(spoken)
    }

    // شاشة الطيّار
    private var cockpit: some View {
        let dim = hue(0x9AA1AB), cyan = hue(0x46D6E8), green = hue(0x56F08A)
        var l: [(String, String, Color)] = []
        if let w = flight.way { l.append((L("المسافة"), L("%@ كم", ltr(grouped(Int(w.km.rounded())))), green)) }
        if let a = flight.depart, let b = flight.arrive { l.append((L("المدة"), ltr(lengthText(a, b)), green)) }
        if let t = time(flight.arrive, flight.end) { l.append((L("الوصول"), t, Color(red: 1, green: 0.42, blue: 0.94))) }
        return ZStack {
            LinearGradient(colors: [hue(0x4B5058), hue(0x2B2F35), hue(0x1B1E22)], startPoint: .topLeading, endPoint: .bottomTrailing)
            CockpitRun { at, spin in CockpitScene(flight: flight, k: k, at: at, spin: spin) }
                .frame(width: 335 * k, height: 396 * k, alignment: .top).background(hue(0x010204)).clipShape(RoundedRectangle(cornerRadius: 14 * k, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 16 * k, style: .continuous).stroke(hue(0x0A0B0D), lineWidth: 3 * k).padding(-1.5 * k) }
                .position(x: 180.5 * k, y: 211 * k)
            Group {
                say(date, 334, 35, 12.5, cyan, room: 126)
                say(ltr(digits(flight.number)), 26, 35, 13, green, .semibold, end: true, room: 126)
                Glyph(s: flight.toCity, x: Lingo.arabic ? 193 : 168, y: 129, size: 15.5, color: Color(red: 1, green: 0.60, blue: 0.96), k: k, weight: .semibold, end: Lingo.arabic, room: 130)
                Glyph(s: flight.fromCity, x: Lingo.arabic ? 200 : 161, y: 324, size: 14, color: hue(0xC9CDD3), k: k, weight: .semibold, end: Lingo.arabic, room: 130)
                Rectangle().fill(hue(0x010204)).frame(width: 335 * k, height: 66 * k).overlay(alignment: .top) { Rectangle().fill(hue(0x3A3F46)).frame(height: 1) }.position(x: 180.5 * k, y: 376 * k)
                ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                    let x = 334 - CGFloat(i) * 111
                    Glyph(s: c.0, x: x, y: 364, size: 11.5, color: cyan, k: k, room: 104)
                    Glyph(s: c.1, x: x, y: 388, size: 19, color: c.2, k: k, weight: .semibold, room: 104)
                }
            }
            Group {
                HStack(spacing: 8 * k) {
                    Text(flight.fromCity)
                    Image(systemName: "airplane").font(.system(size: 14 * k)).foregroundStyle(hue(0xFFCB2E)).rotationEffect(.degrees(Lingo.arabic ? 180 : 0))
                    Text(flight.toCity)
                }
                .font(.custom("KhaznaKufi-SemiBold", fixedSize: 24 * k)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
                .environment(\.layoutDirection, Lingo.flow).frame(width: 196 * k, alignment: Lingo.arabic ? .trailing : .leading).position(x: mx(240) * k, y: 441 * k)
                Cells(l: facts(length: false), y: 480, k: k, dim: dim, ink: .white, step: 96, row: 47, size: 18.5)
                if !holder.isEmpty { say(holder, 338, 568, 12.5, dim, .semibold, room: 190) }
                corner(cyan, 76, y: 566)
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(spoken)
    }

    // تذكرة زمان
    private var vintage: some View {
        let blue = hue(0x142468), red = hue(0xB3202C), l = Array(facts(length: true).prefix(4)), n = CGFloat(max(1, l.count)), w = 315 / n
        return ZStack {
            Image("Air/retro").resizable().scaleEffect(x: mirror)
            JetIn(k: k).scaleEffect(x: mirror)
            Group {
                say(L("تذكرة سفر"), 338, 45, 24, red, kufi: true, room: 160)
                say(date, 23, 42, 14, blue, .semibold, end: true, room: 150)
                say(flight.fromCity, 338, 317, 34, blue, kufi: true, room: 134)
                say(flight.toCity, 23, 317, 34, blue, end: true, kufi: true, room: 134)
                if let t = time(flight.depart, flight.start) { say(t, 338, 343, 18, red, .bold, room: 130) }
                if let t = time(flight.arrive, flight.end) { say(t, 23, 343, 18, red, .bold, end: true, room: 130) }
                Path { p in
                    p.move(to: CGPoint(x: 199 * k, y: 305 * k)); p.addLine(to: CGPoint(x: 162 * k, y: 305 * k))
                    p.move(to: CGPoint(x: 169 * k, y: 299 * k)); p.addLine(to: CGPoint(x: 161 * k, y: 305 * k)); p.addLine(to: CGPoint(x: 169 * k, y: 311 * k))
                }
                .stroke(red, style: StrokeStyle(lineWidth: 2.2 * k, lineCap: .round, lineJoin: .round)).scaleEffect(x: mirror)
            }
            Group {
                if !l.isEmpty {
                    Path { p in
                        p.addRect(CGRect(x: 23 * k, y: 362 * k, width: 315 * k, height: 54 * k))
                        for i in 1..<max(2, l.count) where l.count > 1 { p.move(to: CGPoint(x: (23 + CGFloat(i) * w) * k, y: 362 * k)); p.addLine(to: CGPoint(x: (23 + CGFloat(i) * w) * k, y: 416 * k)) }
                    }
                    .stroke(blue, lineWidth: 1.3 * k)
                }
                ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                    let x = 338 - (CGFloat(i) + 0.5) * w
                    Glyph(s: c.0, x: x, y: 381, size: 11.5, color: blue, k: k, mid: true, room: w - 6)
                    Glyph(s: c.1, x: x, y: 404, size: 17, color: red, k: k, weight: .bold, mid: true, room: w - 6)
                }
                if !holder.isEmpty { say(holder, 338, 479, 19, blue, kufi: true, room: 176) }
                if !flight.airline.isEmpty { say(flight.airline, 338, 503, 13.5, blue, room: 170) }
                if let s = flight.status() { say(s, 338, 524, 13.5, blue, room: 120) }
                corner(blue, 84)
                if !landed { Postmark(code: flight.from, date: flight.depart, zone: flight.start?.tz, ink: red, k: k).position(x: mx(206) * k, y: 527 * k) }
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(spoken)
    }
}

// MARK: الحركة

/// وقت اللوحة: تدور القلّابات مرة حين تُفتح التذكرة
private struct BoardRun<V: View>: View {
    @ViewBuilder let view: (Double) -> V
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var t = 0.0
    var body: some View {
        view(t).task {
            guard t == 0 else { return }
            guard !calm else { t = 1.6; return }
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.linear(duration: 2.1)) { t = 1.6 }
            for _ in 0..<6 { try? await Task.sleep(for: .seconds(0.17)); if Task.isCancelled { return }; tap(.soft) }
        }
    }
}
/// البطاقة معلقة من حزامها، فتتأرجح قليلًا ثم تهدأ
private struct Swinging<V: View>: View {
    let k: CGFloat
    @ViewBuilder let view: V
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var swung = false
    var body: some View {
        view.rotationEffect(.degrees(swung || calm ? 0 : 5 * Double(mirror)), anchor: UnitPoint(x: 0.5, y: 0.01))
            .task {
                guard !swung else { return }
                try? await Task.sleep(for: .seconds(0.3))
                withAnimation(.interpolatingSpring(mass: 1, stiffness: 34, damping: 2.6)) { swung = true }
            }
    }
}
private struct Moving<V: View>: View {
    let to: Double
    let slow: Double
    @ViewBuilder let view: (Double) -> V
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var at = 0.0
    var body: some View {
        view(at).task(id: to) {
            if calm { at = to; return }
            try? await Task.sleep(for: .seconds(at == 0 ? 0.35 : 0))
            withAnimation(.easeInOut(duration: slow)) { at = to }
        }
    }
}
private struct CockpitRun<V: View>: View {
    @ViewBuilder let view: (Double, Double) -> V
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var at = 0.0
    @State private var spin = 46.0
    var body: some View {
        view(at, spin).task {
            if calm { at = 1; spin = 0; return }
            guard at == 0 else { return }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.spring(duration: 1.5, bounce: 0.18)) { spin = 0 }
            try? await Task.sleep(for: .seconds(0.7))
            tap(.light)
            withAnimation(.easeInOut(duration: 1.2)) { at = 1 }
        }
    }
}
/// الطائرة القديمة تدخل الملصق ثم تطفو في مكانها
private struct JetIn: View {
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var inside = false
    @State private var float = false
    var body: some View {
        Image("Air/jet").resizable().frame(width: 350 * k, height: 200 * k)
            .position(x: (179 + (inside || calm ? 0 : 390)) * k, y: (170 + (inside || calm ? 0 : 58) + (float ? -3.5 : 0)) * k)
            .frame(width: 361 * k, height: 586 * k)
            .mask(alignment: .topLeading) { RoundedRectangle(cornerRadius: 4 * k).frame(width: 317 * k, height: 210 * k).offset(x: 22 * k, y: 62 * k) }
            .task {
                guard !inside, !calm else { return }
                try? await Task.sleep(for: .seconds(0.4))
                withAnimation(.timingCurve(0.10, 0.70, 0.18, 1, duration: 1.7)) { inside = true }
                try? await Task.sleep(for: .seconds(1.7))
                guard !Task.isCancelled, !Demo.still else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { float = true }
            }
            .accessibilityHidden(true)
    }
}
/// ختم البريد: رمز مدينة الإقلاع ويومه
private struct Postmark: View {
    let code: String
    let date: Date?
    let zone: TimeZone?
    let ink: Color
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var down = false
    private var day: String {
        guard let date else { return "" }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone ?? .current
        return digits(String(format: "%02d.%02d", c.component(.day, from: date), c.component(.month, from: date)))
    }
    var body: some View {
        ZStack {
            Circle().strokeBorder(ink, lineWidth: 2.4 * k)
            Circle().inset(by: 6 * k).strokeBorder(ink, lineWidth: 1 * k)
            VStack(spacing: -1 * k) {
                Text(verbatim: code.uppercased()).font(.system(size: 14 * k, weight: .heavy))
                Text(verbatim: day).font(.system(size: 13 * k, weight: .bold)).monospacedDigit()
            }
            .foregroundStyle(ink)
        }
        .frame(width: 66 * k, height: 66 * k).opacity(0.8).rotationEffect(.degrees(-14))
        .scaleEffect(down || calm ? 1 : 2.2).opacity(down || calm ? 1 : 0)
        .task {
            guard !down, !calm else { return }
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.3, bounce: 0.2)) { down = true }
            try? await Task.sleep(for: .seconds(0.14))
            tap(.heavy)
        }
        .accessibilityHidden(true)
    }
}

// MARK: الغلاف

/// صورة كل شكل: لوجه البطاقة، ولأزرار الاختيار
struct AirBack: View {
    let look: AirLook
    let flight: Flight
    let k: CGFloat
    var body: some View {
        Group {
            switch look {
            case .map: Color.clear
            case .window:
                ZStack {
                    Clouds(sky: RailSky(flight), size: CGSize(width: 310 * k, height: 128 * k), still: true).position(x: 180.5 * k, y: 129 * k)
                    Image("Air/wall-wide").resizable()
                }
                .scaleEffect(x: mirror)
            case .board: board
            case .tag: tag
            case .sky: SkyScene(sky: Heaven(flight), k: k, ground: 186, lift: 0.60, high: 228, at: flight.progress() ?? 0.6)
            case .cockpit: scope
            case .retro:
                ZStack {
                    Image("Air/retro-wide").resizable()
                    Image("Air/jet").resizable().frame(width: 266 * k, height: 152 * k).position(x: 198 * k, y: 128 * k)
                }
                .scaleEffect(x: mirror)
            }
        }
        .frame(width: 361 * k, height: 228 * k).clipped()
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
    private var board: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [hue(0x17191C), hue(0x0C0D0F)], startPoint: .top, endPoint: .bottom)
            hue(0xFFCB2E).frame(height: 53 * k)
            HStack(spacing: 0) {
                Letters(code: flight.from, t: 2, size: CGSize(width: 46 * k, height: 72 * k), gap: 3 * k)
                Spacer(minLength: 0)
                Image(systemName: Lingo.arabic ? "arrow.left" : "arrow.right").font(.system(size: 18 * k, weight: .bold)).foregroundStyle(hue(0xFFCB2E))
                Spacer(minLength: 0)
                Letters(code: flight.to, t: 2, size: CGSize(width: 46 * k, height: 72 * k), gap: 3 * k)
            }
            .environment(\.layoutDirection, Lingo.flow)
            .padding(.horizontal, 17 * k).padding(.top, 80 * k)
        }
    }
    private var tag: some View {
        ZStack {
            Image("Air/tag-wide").resizable()
            Text(verbatim: flight.to.uppercased()).font(.system(size: 100 * k, weight: .black)).tracking(-2 * k).foregroundStyle(hue(0x10131F)).lineLimit(1).minimumScaleFactor(0.5).frame(width: 214 * k).position(x: mx(224) * k, y: 125 * k)
            VStack(alignment: .leading, spacing: 5 * k) {
                Text(verbatim: digits(flight.number)).font(.system(size: 17 * k, weight: .bold))
                if let d = flight.depart { Text(ltr(clock(d, flight.start?.tz).time)).font(.system(size: 17 * k, weight: .semibold)).monospacedDigit() }
                Text(verbatim: flight.from.uppercased()).font(.system(size: 17 * k, weight: .bold)).opacity(0.55)
            }
            .foregroundStyle(hue(0x10131F)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 84 * k).position(x: mx(68) * k, y: 125 * k)
        }
    }
    private var scope: some View {
        let a = CGPoint(x: mx(300), y: 132), b = CGPoint(x: mx(62), y: 132), pink = Color(red: 1, green: 0.31, blue: 0.91), done = CGFloat(flight.progress() ?? 0)
        return ZStack {
            Scope(flight: flight, a: a, b: b, size: CGSize(width: 361, height: 228), k: k)
            ForEach([60, 120, 180], id: \.self) { (r: CGFloat) in Circle().stroke(.white.opacity(0.28), style: StrokeStyle(lineWidth: k, dash: [4 * k, 6 * k])).frame(width: 2 * r * k, height: 2 * r * k).position(x: a.x * k, y: a.y * k) }
            Path { $0.move(to: CGPoint(x: a.x * k, y: a.y * k)); $0.addLine(to: CGPoint(x: b.x * k, y: b.y * k)) }.stroke(pink, lineWidth: 2.4 * k)
            Star4().fill(hue(0x010204)).overlay { Star4().stroke(pink, lineWidth: 1.6 * k) }.frame(width: 17 * k, height: 17 * k).position(x: b.x * k, y: b.y * k)
            PlaneShape().fill(.white).frame(width: 26 * k, height: 28 * k).rotationEffect(.degrees(-90 * mirror)).position(x: (a.x + (b.x - a.x) * done) * k, y: a.y * k)
            LinearGradient(colors: [hue(0x010204).opacity(0.85), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.36))
            LinearGradient(colors: [hue(0x010204).opacity(0.8), .clear], startPoint: .bottom, endPoint: UnitPoint(x: 0.5, y: 0.74))
        }
    }
}

/// وجه تذكرة الطائرة في كومة البطاقات
struct AirFace: View {
    let doc: Doc
    let flight: Flight
    let look: AirLook
    let twin: Bool
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .top) {
                AirBack(look: look, flight: flight, k: g.size.width / 361)
                VStack(alignment: .leading, spacing: 0) {
                    FaceTitle(flight: flight, who: twin ? doc.holder : "").foregroundStyle(look.title)
                    Spacer(minLength: 0)
                    if look != .tag { foot.foregroundStyle(look.foot).padding(.bottom, look == .window ? 9 : 13) }
                }
                .shadow(color: .black.opacity(look == .sky || look == .cockpit ? 0.4 : 0), radius: 3)
                .padding(.horizontal, 17)
            }
        }
    }
    private var foot: some View {
        HStack(alignment: .firstTextBaseline) {
            Text([flight.airline, ltr(digits(flight.number))].filter { !$0.isEmpty }.joined(separator: " ")).font(.subheadline.weight(.medium))
            Spacer(minLength: 6)
            if let s = flight.status() { Text(s).font(.footnote).opacity(0.9) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }
}
