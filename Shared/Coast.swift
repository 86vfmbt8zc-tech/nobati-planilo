import SwiftUI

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

extension Coast {
    /// نافذة على الخريطة: مركزها على إسقاط مركاتور، وكم نقطة لكل وحدة
    struct Window: Equatable {
        var mid: SIMD2<Double>
        var zoom: Double
        var size: CGSize

        func point(_ s: Airway.Spot) -> CGPoint { point(Coast.flat(s.lon, s.lat)) }
        func point(_ m: SIMD2<Double>) -> CGPoint { CGPoint(x: (m.x - mid.x) * zoom + size.width / 2, y: (m.y - mid.y) * zoom + size.height / 2) }

        /// تضم المدينتين وحولهما هامش
        static func fit(_ a: Airway.Spot, _ b: Airway.Spot, _ size: CGSize, pad: CGFloat) -> Window {
            let p = Coast.flat(a.lon, a.lat), q = Coast.flat(b.lon, b.lat)
            let zx = Double(size.width - 2 * pad) / max(abs(p.x - q.x), 1e-6), zy = Double(size.height - 2 * pad) / max(abs(p.y - q.y), 1e-6)
            return Window(mid: (p + q) / 2, zoom: min(zx, zy, 2600), size: size)
        }
    }

    /// اليابسة داخل النافذة فقط، بنقاط قليلة تكفي العين. البطاقة على شاشة القفل لا تحتمل رسمًا ثقيلًا
    static func land(_ w: Window, fine: Double = 0.8) -> Path {
        var out = Path()
        let box = CGRect(origin: .zero, size: w.size).insetBy(dx: -12, dy: -12)
        for r in rings {
            let lo = w.point(r.low), hi = w.point(r.high)
            guard hi.x > box.minX, lo.x < box.maxX, hi.y > box.minY, lo.y < box.maxY else { continue }
            var l: [CGPoint] = []
            for m in r.points {
                let q = w.point(m)
                if let p = l.last, abs(p.x - q.x) + abs(p.y - q.y) < fine { continue }
                l.append(q)
            }
            // نقص المضلع على الجهات الأربع
            l = cut(l, { $0.x >= box.minX }) { p, q in let t = (box.minX - p.x) / (q.x - p.x); return CGPoint(x: box.minX, y: p.y + (q.y - p.y) * t) }
            l = cut(l, { $0.x <= box.maxX }) { p, q in let t = (box.maxX - p.x) / (q.x - p.x); return CGPoint(x: box.maxX, y: p.y + (q.y - p.y) * t) }
            l = cut(l, { $0.y >= box.minY }) { p, q in let t = (box.minY - p.y) / (q.y - p.y); return CGPoint(x: p.x + (q.x - p.x) * t, y: box.minY) }
            l = cut(l, { $0.y <= box.maxY }) { p, q in let t = (box.maxY - p.y) / (q.y - p.y); return CGPoint(x: p.x + (q.x - p.x) * t, y: box.maxY) }
            guard l.count > 2 else { continue }
            out.addLines(l)
            out.closeSubpath()
        }
        return out
    }
    private static func cut(_ l: [CGPoint], _ inside: (CGPoint) -> Bool, _ meet: (CGPoint, CGPoint) -> CGPoint) -> [CGPoint] {
        guard var p = l.last else { return [] }
        var out: [CGPoint] = []
        out.reserveCapacity(l.count)
        for q in l {
            if inside(q) { if !inside(p) { out.append(meet(p, q)) }; out.append(q) } else if inside(p) { out.append(meet(p, q)) }
            p = q
        }
        return out
    }

    /// يابسة أم بحر
    static func isLand(_ s: Airway.Spot) -> Bool {
        let p = flat(s.lon, s.lat)
        var on = false
        for r in rings where p.x > r.low.x && p.x < r.high.x && p.y > r.low.y && p.y < r.high.y {
            var j = r.points.count - 1
            for i in r.points.indices {
                let a = r.points[i], b = r.points[j]
                if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { on.toggle() }
                j = i
            }
        }
        return on
    }
}

/// الطائرة من فوق، ورأسها إلى الشمال
struct PlaneShape: Shape {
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
