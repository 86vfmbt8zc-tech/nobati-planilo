import SwiftUI
import UIKit

/// ألوان الخريطة. تبدّلها من التذكرة نفسها
enum TicketInk: Int, CaseIterable, Identifiable {
    case royal, night, paper, sea
    var id: Int { rawValue }
    static let store = "ticket-ink"

    var name: String { ["الملكي", "الليل", "الورق", "البحر"][rawValue] }
    /// عمق البحر، وسطه، اليابسة، الخطوط، الكتابة، الجزء السفلي
    private var hex: [UInt32] {
        switch self {
        case .royal: return [0x0C1552, 0x16247C, 0x1B2A8C, 0xE3C98A, 0xF6E2AE, 0x0F1A62]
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

/// سواحل العالم الحقيقية (من بيانات نيتشرل إيرث المفتوحة)، محسوبة على إسقاط مركاتور
enum Coast {
    struct Ring { var points: [SIMD2<Double>]; var low: SIMD2<Double>; var high: SIMD2<Double> }

    static func flat(_ lon: Double, _ lat: Double) -> SIMD2<Double> {
        let r = max(-84, min(84, lat)) * .pi / 180
        return SIMD2(lon * .pi / 180, -log(tan(.pi / 4 + r / 2)))
    }

    static let rings: [Ring] = {
        guard let u = Bundle.main.url(forResource: "coast", withExtension: "bin"), let d = try? Data(contentsOf: u) else { return [] }
        let w: [Int16] = d.withUnsafeBytes { raw in (0..<(raw.count / 2)).map { Int16(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self)) } }
        var out: [Ring] = [], i = 0
        while i < w.count {
            let n = Int(UInt16(bitPattern: w[i]))
            i += 1
            guard i + n * 2 <= w.count else { break }
            var r = Ring(points: [], low: SIMD2(repeating: .infinity), high: SIMD2(repeating: -.infinity))
            r.points.reserveCapacity(n)
            for k in 0..<n {
                let p = flat(Double(w[i + k * 2]) / 180, Double(w[i + k * 2 + 1]) / 180)
                r.points.append(p)
                r.low = SIMD2(min(r.low.x, p.x), min(r.low.y, p.y))
                r.high = SIMD2(max(r.high.x, p.x), max(r.high.y, p.y))
            }
            out.append(r)
            i += n * 2
        }
        return out
    }()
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
    private final class Kept { let map: RouteMap; init(_ m: RouteMap) { map = m } }
    private static let shelf: NSCache<NSString, Kept> = { let c = NSCache<NSString, Kept>(); c.countLimit = 10; return c }()
    private static func key(_ f: Flight, _ ink: TicketInk, _ size: CGSize, _ compact: Bool, _ scale: CGFloat) -> NSString {
        "\(f.from)-\(f.to)-\(ink.rawValue)-\(Int((size.width * scale).rounded()))-\(compact)" as NSString
    }
    static func kept(_ f: Flight, ink: TicketInk, size: CGSize, compact: Bool, scale: CGFloat) -> RouteMap? {
        shelf.object(forKey: key(f, ink, size, compact, scale))?.map
    }
    static func drawn(_ f: Flight, ink: TicketInk, size: CGSize, k: CGFloat, compact: Bool, scale: CGFloat, calmly: Bool = false) async -> RouteMap? {
        if let m = kept(f, ink: ink, size: size, compact: compact, scale: scale) { return m }
        let m = await Task.detached(priority: calmly ? .utility : .userInitiated) { make(f, ink: ink, size: size, k: k, compact: compact, scale: scale) }.value
        if let m { shelf.setObject(Kept(m), forKey: key(f, ink, size, compact, scale)) }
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
        let img = UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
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
            c.addPath(land)
            c.setStrokeColor(line.cgColor)
            c.setLineWidth(1.1 * k)
            c.strokePath()
            let shade = CGGradient(colorsSpace: nil, colors: [0.94, 0.80, 0].map { ink.ui(5).withAlphaComponent($0).cgColor } as CFArray, locations: [0, 0.45, 1])!
            c.drawLinearGradient(shade, start: .zero, end: CGPoint(x: 0, y: 88 * k), options: [])
            // في البطاقة المصغّرة تُكتب الرحلة في الأسفل، فيهدأ الرسم تحتها
            if compact { c.drawLinearGradient(shade, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: 0, y: size.height - 96 * k), options: []) }
        }

        // الطريق ينحني إلى الجهة التي تترك الأسماء مقروءة
        let d = hypot(b.x - a.x, b.y - a.y), bow = min(46 * k, d * 0.2)
        var best: (cost: CGFloat, map: RouteMap)?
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
            if best == nil || cost < best!.cost { best = (cost, RouteMap(image: img, a: a, b: b, bend: c, labelA: la.1, labelB: lb.1)) }
        }
        return best?.map
    }

    private static func place(_ p: CGPoint, _ city: String, _ size: CGSize, _ k: CGFloat, _ shore: [CGPoint], _ road: [CGPoint], avoid: CGRect?) -> (CGFloat, Label) {
        let font = UIFont(name: "KhaznaKufi-SemiBold", size: 32 * k) ?? .systemFont(ofSize: 32 * k, weight: .bold)
        let w = max(92 * k, (city as NSString).size(withAttributes: [.font: font]).width + 4 * k), h = 64 * k
        let gap: CGFloat = 15 * k
        var spots: [(CGRect, Side, CGFloat)] = []
        for dy in [-0.72, -0.3, 0.05] as [CGFloat] {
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
            c += min(CGFloat(touch) * 3, 300) + min(CGFloat(cross) * 60, 500)
            if best == nil || c < best!.0 { best = (c, Label(rect: r, side: side)) }
        }
        return best!
    }
}

private struct PlaneShape: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + x * r.width / 30, y: r.midY + y * r.height / 32) }
        var s = Path()
        s.move(to: p(0, -15))
        s.addCurve(to: p(3, -5), control1: p(2, -15), control2: p(3, -10))
        for q in [p(15, 4), p(15, 7.5), p(3, 4), p(2.2, 11), p(6, 14), p(6, 16), p(0, 14.4), p(-6, 16), p(-6, 14), p(-2.2, 11), p(-3, 4), p(-15, 7.5), p(-15, 4), p(-3, -5)] { s.addLine(to: q) }
        s.addCurve(to: p(0, -15), control1: p(-3, -10), control2: p(-2, -15))
        s.closeSubpath()
        return s
    }
}

/// الطريق والطائرة فوقه. at من صفر إلى واحد
private struct RoadView: View, Animatable {
    let map: RouteMap
    let ink: TicketInk
    let k: CGFloat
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
    @Binding var zoomed: Bool
    var addCode: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.displayScale) private var scale
    @State private var map: RouteMap?
    @State private var at = 0.0

    private var k: CGFloat { width / 361 }
    private var cut: CGFloat { 396 * k }

    var body: some View {
        ZStack(alignment: .top) {
            ink.base
            picture.frame(width: width, height: cut).clipped()
            Rectangle().fill(.clear).frame(height: 1).overlay { Line().stroke(ink.line.opacity(0.5), style: StrokeStyle(lineWidth: 1.5 * k, dash: [5 * k, 4 * k])) }
                .padding(.horizontal, 16 * k).offset(y: cut)
            stub.frame(width: width - 44 * k, height: 586 * k - cut - 20 * k - 20 * k, alignment: .top).offset(y: cut + 20 * k)
            big
        }
        .frame(width: width, height: 586 * k)
        .clipShape(TicketShape(cut: cut, k: k))
        .overlay { if ink == .paper { TicketShape(cut: cut, k: k).stroke(ink.line.opacity(0.35), lineWidth: 1) } }
        .dynamicTypeSize(.large)
        .task(id: "\(flight.hashValue)-\(ink.rawValue)-\(width)") { await draw() }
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
                    Glow(lines: false)          // على الخريطة وحدها: الرمز يبقى أبيض وأسود كما يريده الماسح
                    RoadView(map: map, ink: ink, k: k, at: at)
                    city(flight.fromCity, flight.depart, flight.start, map.labelA)
                    city(flight.toCity, flight.arrive, flight.end, map.labelB)
                }
                .environment(\.layoutDirection, .leftToRight)
            } else if flight.start == nil || flight.end == nil {
                // مطار لا نعرف مكانه: المدينتان بلا خريطة
                VStack(spacing: 18 * k) {
                    name(flight.fromCity, flight.depart, flight.start, .center)
                    Image(systemName: "airplane").font(.system(size: 30 * k)).rotationEffect(.degrees(-90)).foregroundStyle(ink.text)
                    name(flight.toCity, flight.arrive, flight.end, .center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(flight.airline.isEmpty ? "تذكرة سفر" : flight.airline).font(.system(size: 15 * k, weight: .semibold))
                Spacer()
                if let d = flight.depart { Text(dayText(d, flight.start?.tz)).font(.system(size: 14 * k, weight: .medium)).opacity(0.9) }
            }
            .foregroundStyle(ink.text)
            .padding(.horizontal, 22 * k).padding(.top, 19 * k)
        }
    }

    private func city(_ t: String, _ d: Date?, _ p: Airport?, _ l: RouteMap.Label) -> some View {
        name(t, d, p, l.side == .right ? .trailing : l.side == .left ? .leading : .center).environment(\.layoutDirection, .rightToLeft)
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
    private func hour(_ d: Date, _ p: Airport?, _ size: CGFloat) -> some View {
        let c = clock(d, p?.tz)
        return HStack(alignment: .firstTextBaseline, spacing: 4 * k) {
            Text(ltr(c.time)).font(.system(size: size, weight: .semibold)).monospacedDigit()
            if !c.mark.isEmpty { Text(c.mark).font(.system(size: size * 0.68, weight: .medium)).opacity(0.85) }
        }
        .fixedSize()
    }

    // MARK: الجزء السفلي

    private var cells: [(String, String)] {
        var l: [(String, String)] = []
        if !flight.number.isEmpty { l.append(("الرحلة", ltr(digits(flight.number)))) }
        if let b = flight.boarding { l.append(("الصعود", ltr(clock(b, flight.start?.tz).time))) }
        if !flight.gate.isEmpty { l.append(("البوابة", ltr(digits(flight.gate)))) }
        if !flight.seat.isEmpty { l.append(("المقعد", ltr(digits(flight.seat)))) }
        if l.count < 4, let a = flight.depart, let b = flight.arrive { l.append(("المدة", ltr(lengthText(a, b)))) }
        if l.count < 4, !booking.isEmpty { l.append(("الحجز", ltr(digits(booking)))) }
        return l
    }

    private var stub: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(cells.enumerated()), id: \.offset) { i, c in
                    if i > 0 { Spacer(minLength: 8 * k) }
                    VStack(alignment: .leading, spacing: 1 * k) {
                        Text(c.0).font(.system(size: 12.5 * k)).opacity(0.66)
                        Text(c.1).font(.system(size: 18.5 * k, weight: .semibold)).monospacedDigit()
                    }
                    .fixedSize()
                }
                if cells.count < 3 { Spacer(minLength: 0) }
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2 * k) {
                    if !holder.isEmpty {
                        Text("المسافر").font(.system(size: 12.5 * k)).opacity(0.66)
                        Text(holder).font(.system(size: 17.5 * k, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.75)
                    }
                    if let s = flight.status() { Text(s).font(.system(size: 13 * k)).opacity(0.72) }
                }
                Spacer(minLength: 10 * k)
                tile
            }
        }
        .foregroundStyle(ink.text)
    }

    private var wide: Bool { code?.shape == .pdf417 || code?.shape == .bars }

    @ViewBuilder private var tile: some View {
        if let code, let im = CodeArt.image(code) {
            Button { withAnimation(.spring(duration: 0.4, bounce: 0.12)) { zoomed = true } } label: {
                Image(uiImage: im).interpolation(.none).resizable().scaledToFit()
                    .frame(width: (wide ? 128 : 76) * k, height: (wide ? 50 : 76) * k)
                    .padding(9 * k)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12 * k, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("رمز بطاقة الصعود. المس ليكبر").accessibilityIdentifier("ticket-code")
        } else if let addCode {
            Button(action: addCode) {
                VStack(spacing: 6 * k) {
                    Image(systemName: "plus.viewfinder").font(.system(size: 24 * k, weight: .regular))
                    Text("بطاقة الصعود").font(.system(size: 12 * k, weight: .medium))
                }
                .frame(width: 94 * k, height: 94 * k)
                .overlay { RoundedRectangle(cornerRadius: 12 * k, style: .continuous).strokeBorder(ink.line.opacity(0.6), style: StrokeStyle(lineWidth: 1.4 * k, dash: [5 * k, 4 * k])) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("أضفها بعد التسجيل للرحلة").accessibilityIdentifier("add-boarding")
        }
    }

    /// الرمز كبيرًا فوق التذكرة، مثل محفظة أبل. لمسة أخرى تعيده
    @ViewBuilder private var big: some View {
        if zoomed, let code, let im = CodeArt.image(code) {
            ZStack {
                ink.base
                VStack(spacing: 20 * k) {
                    Text("من " + flight.fromCity + " إلى " + flight.toCity).font(.system(size: 17 * k, weight: .semibold))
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
                .foregroundStyle(ink.text)
            }
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.spring(duration: 0.36, bounce: 0.05)) { zoomed = false } }
            .transition(.scale(scale: 0.3, anchor: UnitPoint(x: 0.17, y: 0.9)).combined(with: .opacity))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("رمز بطاقة الصعود. المس لإغلاقه").accessibilityAddTraits(.isButton).accessibilityIdentifier("ticket-code-big")
        }
    }
}

private struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// وجه التذكرة في كومة البطاقات: الطريق نفسه، والمدينتان في الشريط الظاهر
struct TicketFace: View {
    let doc: Doc
    @AppStorage(TicketInk.store) private var ink = TicketInk.royal
    @Environment(\.displayScale) private var scale
    @State private var map: RouteMap?
    private var flight: Flight { doc.nextFlight ?? Flight() }

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 361
            ZStack(alignment: .top) {
                ink.base
                if let map = RouteMap.kept(flight, ink: ink, size: g.size, compact: true, scale: scale) ?? map {
                    Image(uiImage: map.image).resizable()
                    RoadView(map: map, ink: ink, k: k, at: flight.progress() ?? 0.5).environment(\.layoutDirection, .leftToRight)
                }
                Glow(lines: false)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 9) {
                        Text(flight.fromCity)
                        Image(systemName: "airplane").font(.system(size: 14))
                        Text(flight.toCity)
                        Spacer(minLength: 8)
                        if let d = flight.depart { Text(dayText(d, flight.start?.tz)).font(.system(size: 13.5, weight: .medium)).opacity(0.92) }
                    }
                    .font(.kufi(21)).lineLimit(1).minimumScaleFactor(0.7)
                    .frame(height: 52)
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
                for f in doc.flights ?? [] where !f.over && !Task.isCancelled {
                    _ = await RouteMap.drawn(f, ink: ink, size: CGSize(width: g.size.width, height: 396 * k), k: k, compact: false, scale: scale, calmly: true)
                }
            }
        }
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
