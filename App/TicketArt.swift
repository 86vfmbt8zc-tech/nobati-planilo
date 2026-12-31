import SwiftUI
import UIKit

/// ألوان الخريطة. تبدّلها من التذكرة نفسها
enum TicketInk: Int, CaseIterable, Identifiable {
    case royal, night, paper, sea
    var id: Int { rawValue }
    static let store = "ticket-ink"

    var name: String { [L("الملكي"), L("الليل"), L("الورق"), L("البحر")][rawValue] }
    /// عمق البحر، وسطه، اليابسة، الخطوط، الكتابة، الجزء السفلي
    private var hex: [UInt32] {
        switch self {
        case .royal: return [0x3A0308, 0x5A0810, 0x7A111A, 0xE3C98A, 0xF6E2AE, 0x4A040A]
        case .night: return [0x060708, 0x111417, 0x1D2126, 0x9FB4C7, 0xF2F5F7, 0x0B0D0F]
        case .paper: return [0xE3D6BA, 0xEBDFC6, 0xF7F0E0, 0x8A6A3C, 0x4A2F16, 0xF7F0E0]
        case .sea: return [0x05383F, 0x0A525A, 0x0F6A6E, 0xF0C9A0, 0xFFE9CF, 0x07424A]
        }
    }
    func ui(_ i: Int) -> UIColor {
        let h = hex[i]
        return UIColor(red: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
    }
    var line: Color { Color(uiColor: ui(3)) }
    var text: Color { Color(uiColor: ui(4)) }
    var base: Color { Color(uiColor: ui(5)) }
    var halo: Color { Color(uiColor: ui(2)) }
}

/// خريطة رحلة واحدة: صورتها، ومكان المدينتين، وأين يُكتب اسماهما دون أن يغطيا الساحل أو الطريق
struct RouteMap {
    enum Side { case left, right, center }
    struct Label { var rect: CGRect; var side: Side }
    let image: UIImage
    let a: CGPoint
    let b: CGPoint
    let bend: CGPoint
    let labelA: Label
    let labelB: Label

    var path: Path {
        var p = Path()
        p.move(to: a)
        p.addQuadCurve(to: b, control: bend)
        return p
    }

    // خريطة رُسمت مرة لا تُرسم ثانية، فتطلع البطاقة من القائمة وخريطتها عليها
    // مخزننا نحن: مخزن النظام يُفرغ كلما خرجت من التطبيق، فتطلع البطاقة فارغة ثم تمتلئ
    private final class Shelf: @unchecked Sendable {
        private let lock = NSLock()
        private var maps: [String: RouteMap] = [:], order: [String] = []
        init() { NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil) { [weak self] _ in self?.clear() } }
        private func clear() { lock.lock(); maps = [:]; order = []; lock.unlock() }
        subscript(_ k: String) -> RouteMap? {
            get { lock.lock(); defer { lock.unlock() }; return maps[k] }
            set {
                lock.lock(); defer { lock.unlock() }
                order.removeAll { $0 == k }
                maps[k] = newValue
                if newValue != nil { order.append(k) }
                while order.count > 10 { maps[order.removeFirst()] = nil }
            }
        }
    }
    private static let shelf = Shelf()
    private static func key(_ f: Flight, _ ink: TicketInk, _ size: CGSize, _ compact: Bool, _ scale: CGFloat) -> String {
        "\(f.from)-\(f.to)-\(ink.rawValue)-\(Int((size.width * scale).rounded()))-\(compact)"
    }
    static func kept(_ f: Flight, ink: TicketInk, size: CGSize, compact: Bool, scale: CGFloat) -> RouteMap? {
        shelf[key(f, ink, size, compact, scale)]
    }
    static func drawn(_ f: Flight, ink: TicketInk, size: CGSize, k: CGFloat, compact: Bool, scale: CGFloat, calmly: Bool = false) async -> RouteMap? {
        if let m = kept(f, ink: ink, size: size, compact: compact, scale: scale) { return m }
        let m = await Task.detached(priority: calmly ? .utility : .userInitiated) { make(f, ink: ink, size: size, k: k, compact: compact, scale: scale) }.value
        if let m { shelf[key(f, ink, size, compact, scale)] = m }
        return m
    }

    /// k: تكبير بالنسبة إلى تذكرة عرضها 361
    static func make(_ f: Flight, ink: TicketInk, size: CGSize, k: CGFloat, compact: Bool, scale: CGFloat) -> RouteMap? {
        guard let s = f.start, let e = f.end, s.code != e.code else { return nil }
        let p = Coast.flat(s.lon, s.lat), q = Coast.flat(e.lon, e.lat)
        // إطار يضم المدينتين، ولا يقترب أكثر من اللازم في الرحلات القصيرة
        let side = Double(compact ? 60 * k : 104 * k), top = Double(compact ? 74 * k : 96 * k), low = Double(compact ? 46 * k : 82 * k)
        let zx: Double = (Double(size.width) - 2 * side) / max(abs(p.x - q.x), 1e-6)
        let zy: Double = (Double(size.height) - top - low) / max(abs(p.y - q.y), 1e-6)
        let zoom: Double = min(zx, zy, Double(2300 * k))
        let mid = (p + q) / 2, at = SIMD2(Double(size.width) / 2, (top + Double(size.height) - low) / 2)
        func pt(_ m: SIMD2<Double>) -> CGPoint { CGPoint(x: (m.x - mid.x) * zoom + at.x, y: (m.y - mid.y) * zoom + at.y) }
        let a = pt(p), b = pt(q)

        // الساحل الظاهر فقط
        let land = CGMutablePath(), box = CGRect(origin: .zero, size: size).insetBy(dx: -40 * k, dy: -40 * k)
        var shore: [CGPoint] = []
        for r in Coast.rings {
            let lo = pt(r.low), hi = pt(r.high)
            guard hi.x > box.minX, lo.x < box.maxX, hi.y > box.minY, lo.y < box.maxY else { continue }
            // نقاط أقرب من نصف بكسل لا يراها أحد
            var line: [CGPoint] = []
            line.reserveCapacity(r.points.count)
            for m in r.points {
                let q = pt(m)
                if let l = line.last, abs(l.x - q.x) + abs(l.y - q.y) < 0.7 { continue }
                line.append(q)
            }
            guard line.count > 2 else { continue }
            land.addLines(between: line)
            land.closeSubpath()
            for q in line where box.contains(q) { shore.append(q) }
        }

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = scale
        fmt.opaque = true
        func draw(_ gaps: [CGRect]) -> UIImage { UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            let c = ctx.cgContext, line = ink.ui(3)
            let sea = CGGradient(colorsSpace: nil, colors: [ink.ui(1).cgColor, ink.ui(0).cgColor] as CFArray, locations: [0, 1])!
            c.drawRadialGradient(sea, startCenter: CGPoint(x: size.width / 2, y: size.height * 0.45), startRadius: 0,
                                 endCenter: CGPoint(x: size.width / 2, y: size.height * 0.45), endRadius: max(size.width, size.height) * 0.75, options: .drawsAfterEndLocation)
            // خطوط الطول والعرض
            let span = Double(size.width) / zoom * 180 / .pi
            let step: Double = span < 40 ? 2 : span < 90 ? 5 : 15
            c.setStrokeColor(line.withAlphaComponent(0.13).cgColor)
            c.setLineWidth(0.7 * k)
            var g = -180.0
            while g <= 180 {
                let x = pt(Coast.flat(g, 0)).x
                if x > 0, x < size.width { c.move(to: CGPoint(x: x, y: 0)); c.addLine(to: CGPoint(x: x, y: size.height)) }
                if abs(g) < 84 { let y = pt(Coast.flat(0, g)).y; if y > 0, y < size.height { c.move(to: CGPoint(x: 0, y: y)); c.addLine(to: CGPoint(x: size.width, y: y)) } }
                g += step
            }
            c.strokePath()
            // أعماق البحر حول الساحل
            c.setLineJoin(.round)
            for (w, o) in [(30.0, 0.05), (18.0, 0.08), (8.0, 0.13)] {
                c.addPath(land)
                c.setStrokeColor(line.withAlphaComponent(o).cgColor)
                c.setLineWidth(w * k)
                c.strokePath()
            }
            c.addPath(land)
            c.setFillColor(ink.ui(2).cgColor)
            c.fillPath(using: .evenOdd)
            // خط الساحل يذوب تحت الأسماء والساعات، فلا يمر في وسط رقم
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            c.addPath(land)
            c.setStrokeColor(line.cgColor)
            c.setLineWidth(1.1 * k)
            c.strokePath()
            c.setBlendMode(.destinationOut)
            for r in gaps {
                c.setShadow(offset: .zero, blur: 9 * k, color: UIColor.black.cgColor)
                c.setFillColor(UIColor.black.cgColor)
                c.addPath(CGPath(roundedRect: r, cornerWidth: 9 * k, cornerHeight: 9 * k, transform: nil))
                c.fillPath()
            }
            c.endTransparencyLayer()
            let shade = CGGradient(colorsSpace: nil, colors: [0.94, 0.80, 0].map { ink.ui(5).withAlphaComponent($0).cgColor } as CFArray, locations: [0, 0.45, 1])!
            c.drawLinearGradient(shade, start: .zero, end: CGPoint(x: 0, y: 88 * k), options: [])
            // في البطاقة المصغّرة تُكتب الرحلة في الأسفل، فيهدأ الرسم تحتها
            if compact { c.drawLinearGradient(shade, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: 0, y: size.height - 96 * k), options: []) }
        } }

        // الطريق ينحني إلى الجهة التي تترك الأسماء مقروءة
        let d = hypot(b.x - a.x, b.y - a.y), bow = min(46 * k, d * 0.2)
        var best: (cost: CGFloat, bend: CGPoint, la: Label, lb: Label)?
        for w in [bow, -bow] {
            let len: CGFloat = max(d, 1)
            var n = CGPoint(x: (a.y - b.y) / len, y: (b.x - a.x) / len)
            if (n.x > 0) != (w > 0) { n = CGPoint(x: -n.x, y: -n.y) }
            let mx: CGFloat = (a.x + b.x) / 2, my: CGFloat = (a.y + b.y) / 2
            let c = CGPoint(x: mx + n.x * bow, y: my + n.y * bow)
            let road: [CGPoint] = (0...100).map { i in
                let t = CGFloat(i) / 100, u: CGFloat = 1 - t
                let p0: CGFloat = u * u, p1: CGFloat = 2 * t * u, p2: CGFloat = t * t
                let x: CGFloat = p0 * a.x + p1 * c.x + p2 * b.x
                let y: CGFloat = p0 * a.y + p1 * c.y + p2 * b.y
                return CGPoint(x: x, y: y)
            }
            let la = place(a, f.fromCity, size, k, shore, road, avoid: nil), lb = place(b, f.toCity, size, k, shore, road, avoid: la.1.rect)
            let cost = la.0 + lb.0
            if best == nil || cost < best!.cost { best = (cost, c, la.1, lb.1) }
        }
        guard let best else { return nil }
        let gaps = compact ? [] : [best.la.rect, best.lb.rect].map { $0.insetBy(dx: 2 * k, dy: 5 * k) }
        return RouteMap(image: draw(gaps), a: a, b: b, bend: best.bend, labelA: best.la, labelB: best.lb)
    }

    private static func place(_ p: CGPoint, _ city: String, _ size: CGSize, _ k: CGFloat, _ shore: [CGPoint], _ road: [CGPoint], avoid: CGRect?) -> (CGFloat, Label) {
        let font = UIFont(name: "KhaznaKufi-SemiBold", size: 32 * k) ?? .systemFont(ofSize: 32 * k, weight: .bold)
        let w = max(92 * k, (city as NSString).size(withAttributes: [.font: font]).width + 4 * k), h = 64 * k
        let gap: CGFloat = 15 * k
        var spots: [(CGRect, Side, CGFloat)] = []
        for dy in [-0.95, -0.72, -0.5, -0.3, -0.12, 0.05] as [CGFloat] {
            spots.append((CGRect(x: p.x + gap, y: p.y + dy * h, width: w, height: h), .right, 0))
            spots.append((CGRect(x: p.x - gap - w, y: p.y + dy * h, width: w, height: h), .left, 0))
        }
        for y in [p.y + 13 * k, p.y - h - 9 * k] { spots.append((CGRect(x: p.x - w / 2, y: y, width: w, height: h), .center, 14)) }

        var best: (CGFloat, Label)?
        for (r, side, start) in spots {
            var c = start
            if r.minX < 14 * k || r.maxX > size.width - 14 * k { c += 600 }
            if r.minY < 46 * k || r.maxY > size.height - 6 * k { c += 600 }
            if let avoid, avoid.intersects(r) { c += 900 }
            let near = r.insetBy(dx: -4 * k, dy: -2 * k), wide = r.insetBy(dx: -10 * k, dy: -5 * k)
            var touch = 0, cross = 0
            for q in shore where near.contains(q) { touch += 1 }
            for q in road where wide.contains(q) { cross += 1 }
            c += min(CGFloat(touch) * 6, 420) + min(CGFloat(cross) * 60, 500)
            if best == nil || c < best!.0 { best = (c, Label(rect: r, side: side)) }
        }
        return best!
    }
}

/// الطريق والطائرة فوقه. at من صفر إلى واحد
private struct RoadView: View, Animatable {
    let map: RouteMap
    let ink: TicketInk
    let k: CGFloat
    var rail = false
    var at: Double
    var animatableData: Double {
        get { at }
        set { at = newValue }
    }
    var body: some View {
        let road = map.path
        let p = road.trimmedPath(from: 0, to: max(0.004, min(1, at))).currentPoint ?? map.a
        let q = road.trimmedPath(from: 0, to: max(0.002, min(1, at) - 0.02)).currentPoint ?? map.a
        let turn = atan2(p.y - q.y, p.x - q.x) + .pi / 2
        ZStack {
            road.stroke(ink.text.opacity(0.8), style: StrokeStyle(lineWidth: 2.1 * k, lineCap: .round, dash: [0.6 * k, 6.2 * k]))
            road.trimmedPath(from: 0, to: max(0, min(1, at))).stroke(ink.text, style: StrokeStyle(lineWidth: 2.3 * k, lineCap: .round))
            Circle().fill(ink.text.opacity(0.18)).frame(width: 20 * k).position(map.a)
            Circle().fill(ink.text).frame(width: 10 * k).position(map.a)
            Circle().fill(ink.base).overlay { Circle().strokeBorder(ink.text, lineWidth: 2.4 * k) }.frame(width: 12 * k).position(map.b)
            if rail {
                Image(systemName: "tram.fill").font(.system(size: 15 * k, weight: .semibold)).foregroundStyle(ink.base)
                    .frame(width: 30 * k, height: 30 * k).background(ink.text, in: Circle()).overlay { Circle().strokeBorder(ink.halo, lineWidth: 2 * k) }
                    .position(p)
            } else {
                ZStack {
                    PlaneShape().stroke(ink.halo, lineWidth: 4 * k)
                    PlaneShape().fill(ink.text)
                }
                .frame(width: 32 * k, height: 34 * k)
                .rotationEffect(.radians(turn))
                .position(p)
            }
        }
    }
}

/// حافة التذكرة: زوايا مستديرة وقضمتان عند خط القطع
struct TicketShape: Shape {
    var cut: CGFloat
    var k: CGFloat
    func path(in r: CGRect) -> Path {
        var bites = Path()
        for x in [r.minX, r.maxX] { bites.addEllipse(in: CGRect(x: x - 9 * k, y: cut - 9 * k, width: 18 * k, height: 18 * k)) }
        return Path(roundedRect: r, cornerRadius: 22 * k, style: .continuous).subtracting(bites)
    }
}

struct TicketView: View {
    static let ratio: CGFloat = 586.0 / 361
    let flight: Flight
    let holder: String
    let booking: String
    let code: DocCode?
    let width: CGFloat
    var ink: TicketInk
    /// شكل تذكرة القطار. فارغ: طائرة أو حافلة، فعلى الخريطة
    var look: RailLook?
    /// شكل تذكرة الطائرة
    var shape = AirLook.map
    @Binding var zoomed: Bool
    var addCode: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.displayScale) private var scale
    @State private var map: RouteMap?
    @State private var at = 0.0
    @State var stamped = false

    var k: CGFloat { width / 361 }
    private var cut: CGFloat { 396 * k }

    var body: some View {
        if let look, flight.rail { train(look) } else if shape != .map, !flight.rail { air(shape) } else { chart }
    }
    private var chart: some View {
        ZStack(alignment: .top) {
            ink.base
            picture.frame(width: width, height: cut).clipped()
            Rectangle().fill(.clear).frame(height: 1).overlay { Line().stroke(ink.line.opacity(0.5), style: StrokeStyle(lineWidth: 1.5 * k, dash: [5 * k, 4 * k])) }
                .padding(.horizontal, 16 * k).offset(y: cut)
            if landed, stamped { stamp }
            stub.frame(width: width - 44 * k, height: 586 * k - cut - 20 * k - 20 * k, alignment: .top).offset(y: cut + 20 * k)
            big
        }
        .frame(width: width, height: 586 * k)
        .clipShape(TicketShape(cut: cut, k: k))
        .overlay { if ink == .paper { TicketShape(cut: cut, k: k).stroke(ink.line.opacity(0.35), lineWidth: 1) } }
        .dynamicTypeSize(.large)
        .task(id: "\(flight.hashValue)-\(ink.rawValue)-\(width)") { await draw() }
        .task(id: flight.over) { await press() }
    }

    // MARK: ختم الوصول

    var landed: Bool { !flight.rail && flight.over && flight.arrive != nil }
    /// مرة واحدة ينزل أمامك، ثم يبقى على التذكرة
    private var stampKey: String { "stamp-\(flight.from)\(flight.to)\(Int(flight.arrive?.timeIntervalSince1970 ?? 0))" }
    private var stamp: some View {
        ArrivalStamp(city: flight.toCity, date: flight.arrive ?? Date(), zone: flight.end?.tz, ink: ink.text, size: 128 * k)
            .rotationEffect(.degrees(-13))
            .shadow(color: ink.halo, radius: 8 * k)
            .position(place)
            .transition(.scale(scale: 2.3).combined(with: .opacity))
            .allowsHitTesting(false)
    }
    /// في الجهة الخالية من الأسماء والطريق
    private var place: CGPoint {
        guard let m = map else { return CGPoint(x: width * 0.77, y: cut * 0.7) }
        let spots = [0.5, 0.6, 0.42, 0.7, 0.35, 0.78].flatMap { y in [0.79, 0.21, 0.72, 0.28].map { x in CGPoint(x: width * x, y: cut * y) } }
        func cost(_ p: CGPoint) -> CGFloat {
            let r = CGRect(x: p.x - 68 * k, y: p.y - 68 * k, width: 136 * k, height: 136 * k)
            var c: CGFloat = 0
            for l in [m.labelA.rect, m.labelB.rect] { let x = l.intersection(r); if !x.isNull { c += x.width * x.height } }
            for i in 0...20 { let q = m.path.trimmedPath(from: 0, to: max(0.01, CGFloat(i) / 20)).currentPoint ?? m.a; if r.insetBy(dx: 8 * k, dy: 8 * k).contains(q) { c += 260 } }
            return c
        }
        return spots.min { cost($0) < cost($1) }!
    }
    func press() async {
        guard landed, !stamped else { return }
        if UserDefaults.standard.bool(forKey: stampKey) || calm { stamped = true; return }
        try? await Task.sleep(for: .seconds(1.9))
        guard !Task.isCancelled else { return }
        withAnimation(.spring(duration: 0.34, bounce: 0.2)) { stamped = true }
        UserDefaults.standard.set(true, forKey: stampKey)
        try? await Task.sleep(for: .seconds(0.16))
        tap(.heavy)
    }

    private func draw() async {
        let m = await RouteMap.drawn(flight, ink: ink, size: CGSize(width: width, height: cut), k: k, compact: false, scale: scale)
        guard !Task.isCancelled else { return }
        let first = map == nil
        withAnimation(.easeOut(duration: 0.3)) { map = m }
        let goal = flight.progress() ?? 0.5
        if !first || calm { at = goal; return }
        withAnimation(.easeInOut(duration: 1.7).delay(0.15)) { at = goal }
    }

    // MARK: الخريطة

    @ViewBuilder private var picture: some View {
        ZStack(alignment: .top) {
            if let map = RouteMap.kept(flight, ink: ink, size: CGSize(width: width, height: cut), compact: false, scale: scale) ?? map {
                // الخريطة لا تنعكس مع اتجاه الكتابة، فكل الأماكن من اليسار
                ZStack {
                    Image(uiImage: map.image).resizable()
                    RoadView(map: map, ink: ink, k: k, rail: flight.rail, at: at)
                    city(flight.fromCity, flight.depart, flight.start, map.labelA)
                    city(flight.toCity, flight.arrive, flight.end, map.labelB)
                }
                .environment(\.layoutDirection, .leftToRight)
            } else if flight.start == nil || flight.end == nil {
                // مطار لا نعرف مكانه: المدينتان بلا خريطة
                VStack(spacing: 18 * k) {
                    name(flight.fromCity, flight.depart, flight.start, .center)
                    Image(systemName: flight.rail ? "tram.fill" : "airplane").font(.system(size: 30 * k)).rotationEffect(.degrees(flight.rail ? 0 : -90)).foregroundStyle(ink.text)
                    name(flight.toCity, flight.arrive, flight.end, .center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(!flight.airline.isEmpty ? flight.airline : flight.rail ? L("تذكرة قطار") : L("تذكرة سفر")).font(.system(size: 15 * k, weight: .semibold))
                Spacer()
                if let d = flight.depart { Text(dayText(d, flight.start?.tz)).font(.system(size: 14 * k, weight: .medium)).opacity(0.9) }
            }
            .foregroundStyle(ink.text)
            .padding(.horizontal, 22 * k).padding(.top, 19 * k)
        }
    }

    private func city(_ t: String, _ d: Date?, _ p: Airport?, _ l: RouteMap.Label) -> some View {
        name(t, d, p, l.side == .right ? .trailing : l.side == .left ? .leading : .center).environment(\.layoutDirection, Lingo.flow)
            .shadow(color: ink.halo, radius: 5 * k).shadow(color: ink.halo, radius: 2 * k)
            .frame(width: l.rect.width, height: l.rect.height, alignment: l.side == .right ? .topLeading : l.side == .left ? .topTrailing : .top)
            .position(x: l.rect.midX, y: l.rect.midY)
    }
    private func name(_ t: String, _ d: Date?, _ p: Airport?, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: -3 * k) {
            Text(t).font(.custom("KhaznaKufi-SemiBold", fixedSize: 32 * k)).fixedSize()
            if let d { hour(d, p, 18 * k) }
        }
        .foregroundStyle(ink.text)
    }
    func hour(_ d: Date, _ p: Airport?, _ size: CGFloat) -> some View {
        let c = clock(d, p?.tz)
        return HStack(alignment: .firstTextBaseline, spacing: 4 * k) {
            Text(ltr(c.time)).font(.system(size: size, weight: .semibold)).monospacedDigit()
            if !c.mark.isEmpty { Text(c.mark).font(.system(size: size * 0.68, weight: .medium)).opacity(0.85) }
        }
        .fixedSize()
    }

    // MARK: الجزء السفلي

    private var cells: [(String, String)] { facts(length: true) }
    func facts(length: Bool) -> [(String, String)] {
        var l: [(String, String)] = []
        if !flight.number.isEmpty { l.append((flight.rail ? L("القطار") : L("الرحلة"), ltr(digits(flight.number)))) }
        if let b = flight.boarding { l.append((L("الصعود"), ltr(clock(b, flight.start?.tz).time))) }
        if !flight.gate.isEmpty { l.append((flight.rail ? L("العربة") : L("البوابة"), ltr(digits(flight.gate)))) }
        if !flight.seat.isEmpty { l.append((L("المقعد"), ltr(digits(flight.seat)))) }
        if length, l.count < 4, let a = flight.depart, let b = flight.arrive { l.append((L("المدة"), ltr(lengthText(a, b)))) }
        if l.count < 4, !booking.isEmpty { l.append((L("الحجز"), ltr(digits(booking)))) }
        return l
    }

    func row(_ l: [(String, String)]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                if i > 0 { Spacer(minLength: 8 * k) }
                VStack(alignment: .leading, spacing: 1 * k) {
                    Text(c.0).font(.system(size: 12.5 * k)).opacity(0.66)
                    Text(c.1).font(.system(size: 18.5 * k, weight: .semibold)).monospacedDigit()
                }
                .fixedSize()
            }
            if l.count < 3 { Spacer(minLength: 0) }
        }
    }

    var stub: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(cells)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2 * k) {
                    if !holder.isEmpty {
                        Text(L("المسافر")).font(.system(size: 12.5 * k)).opacity(0.66)
                        Text(holder).font(.system(size: 17.5 * k, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.75)
                    }
                    if let s = flight.status() { Text(s).font(.system(size: 13 * k)).opacity(0.72) }
                }
                Spacer(minLength: 10 * k)
                tile()
            }
        }
        .foregroundStyle(ink.text)
    }

    private var plain: Bool { shape == .map || flight.rail }
    private var wide: Bool { code?.shape == .pdf417 || code?.shape == .bars }

    @ViewBuilder func tile(_ side: CGFloat = 76) -> some View {
        if let code, let im = CodeArt.image(code) {
            Button { withAnimation(.spring(duration: 0.4, bounce: 0.12)) { zoomed = true } } label: {
                Image(uiImage: im).interpolation(.none).resizable().scaledToFit()
                    .frame(width: (wide ? 128 : side) * k, height: (wide ? 50 : side) * k)
                    .padding(9 * k)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12 * k, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(flight.rail ? L("رمز التذكرة. المس ليكبر") : L("رمز بطاقة الصعود. المس ليكبر")).accessibilityIdentifier("ticket-code")
        } else if let addCode {
            Button(action: addCode) {
                VStack(spacing: 6 * k) {
                    Image(systemName: "plus.viewfinder").font(.system(size: 24 * k, weight: .regular))
                    Text(L("بطاقة الصعود")).font(.system(size: 12 * k, weight: .medium))
                }
                .frame(width: 94 * k, height: 94 * k)
                .overlay { RoundedRectangle(cornerRadius: 12 * k, style: .continuous).strokeBorder((plain ? ink.line : shape.tone.line).opacity(0.6), style: StrokeStyle(lineWidth: 1.4 * k, dash: [5 * k, 4 * k])) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(L("أضفها بعد التسجيل للرحلة")).accessibilityIdentifier("add-boarding")
        }
    }

    /// الرمز كبيرًا فوق التذكرة، مثل محفظة أبل. لمسة أخرى تعيده
    @ViewBuilder var big: some View {
        if zoomed, let code, let im = CodeArt.image(code) {
            ZStack {
                plain ? ink.base : shape.tone.base
                VStack(spacing: 20 * k) {
                    Text(L("من %1$@ إلى %2$@", flight.fromCity, flight.toCity)).font(.system(size: 17 * k, weight: .semibold))
                    Image(uiImage: im).interpolation(.none).resizable().scaledToFit()
                        .frame(width: 285 * k, height: (wide ? 120 : 285) * k)
                        .padding(20 * k)
                        .background(.white, in: RoundedRectangle(cornerRadius: 22 * k, style: .continuous))
                    HStack(spacing: 26 * k) {
                        ForEach(Array(cells.prefix(4).enumerated()), id: \.offset) { _, c in
                            VStack(spacing: 1) { Text(c.0).font(.system(size: 12.5 * k)).opacity(0.7); Text(c.1).font(.system(size: 18 * k, weight: .semibold)) }
                        }
                    }
                }
                .foregroundStyle(plain ? ink.text : shape.tone.text)
            }
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.spring(duration: 0.36, bounce: 0.05)) { zoomed = false } }
            .transition(.scale(scale: 0.3, anchor: UnitPoint(x: 0.17, y: 0.9)).combined(with: .opacity))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(flight.rail ? L("رمز التذكرة. المس لإغلاقه") : L("رمز بطاقة الصعود. المس لإغلاقه")).accessibilityAddTraits(.isButton).accessibilityIdentifier("ticket-code-big")
        }
    }
}

private struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// وجه التذكرة في كومة البطاقات: الطريق نفسه، والمدينتان في الشريط الظاهر
struct TicketFace: View {
    let doc: Doc
    var twin = false        // لغيرك تذكرة مثلها، فنكتب اسم صاحب هذه
    private var ink: TicketInk { doc.ink }
    @Environment(\.displayScale) private var scale
    @State private var map: RouteMap?
    private var flight: Flight { doc.rail?.flight ?? doc.nextFlight ?? Flight() }

    var body: some View {
        if let r = doc.rail, !r.bus { RailFace(doc: doc, flight: flight, look: doc.look, twin: twin) } else if doc.air != .map { AirFace(doc: doc, flight: flight, look: doc.air, twin: twin) } else { chart }
    }
    private var chart: some View {
        GeometryReader { g in
            let k = g.size.width / 361
            ZStack(alignment: .top) {
                ink.base
                if let map = RouteMap.kept(flight, ink: ink, size: g.size, compact: true, scale: scale) ?? map {
                    Image(uiImage: map.image).resizable()
                    RoadView(map: map, ink: ink, k: k, rail: flight.rail, at: flight.progress() ?? 0.5).environment(\.layoutDirection, .leftToRight)
                }
                VStack(alignment: .leading, spacing: 0) {
                    FaceTitle(flight: flight, who: twin ? doc.holder : "")
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text([flight.airline, ltr(digits(flight.number))].filter { !$0.isEmpty }.joined(separator: " ")).font(.subheadline.weight(.medium))
                            if let s = flight.status() { Text(s).font(.footnote).opacity(0.85) }
                        }
                        Spacer()
                    }
                    .shadow(color: ink.halo, radius: 4)
                    .padding(.bottom, 14)
                }
                .foregroundStyle(ink.text)
                .padding(.horizontal, 17)
            }
            .task(id: "\(flight.hashValue)-\(ink.rawValue)-\(g.size.width)") {
                guard g.size.width > 50 else { return }
                map = await RouteMap.drawn(flight, ink: ink, size: g.size, k: k, compact: true, scale: scale)
                // التذكرة الكبيرة تُرسم من الآن، فتُفتح فورًا عند لمسها
                for f in doc.rides where !f.over && !Task.isCancelled {
                    _ = await RouteMap.drawn(f, ink: ink, size: CGSize(width: g.size.width, height: 396 * k), k: k, compact: false, scale: scale, calmly: true)
                }
            }
        }
    }
}

/// الخريطة نفسها صغيرة، لزر الاختيار
struct MapThumb: View {
    let flight: Flight
    let ink: TicketInk
    @Environment(\.displayScale) private var scale
    @State private var map: RouteMap?
    var body: some View {
        ZStack {
            ink.base
            if let map { Image(uiImage: map.image).resizable(); RoadView(map: map, ink: ink, k: 104.0 / 361, rail: false, at: 0.5) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .task(id: ink) { map = await RouteMap.drawn(flight, ink: ink, size: CGSize(width: 104, height: 104 * 228 / 361), k: 104.0 / 361, compact: true, scale: scale) }
    }
}

/// إضاءة الشاشة إلى أقصاها ما دام الرمز ظاهرًا، ثم كما كانت
struct FullBright: ViewModifier {
    let on: Bool
    @Environment(\.scenePhase) private var phase
    @State private var before: CGFloat?
    func body(content: Content) -> some View {
        content
            .onChange(of: on, initial: true) { _, o in set(o && phase == .active) }
            .onChange(of: phase) { _, p in set(on && p == .active) }
            .onDisappear { set(false) }
    }
    private func set(_ up: Bool) {
        if up, before == nil { before = UIScreen.main.brightness; UIScreen.main.brightness = 1; UIApplication.shared.isIdleTimerDisabled = true }
        if !up, let b = before { UIScreen.main.brightness = b; before = nil; UIApplication.shared.isIdleTimerDisabled = false }
    }
}
