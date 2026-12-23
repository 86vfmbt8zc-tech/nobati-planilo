import Foundation

/// كيف تبدو الصفحة. الضبط ضوء وألوان وحدّة فقط، ولا يغيّر حرفًا ولا رقمًا
struct Look: Codable, Hashable, Sendable {
    var clean = 1.0         // إزالة الظل
    var white = 1.0         // إزالة صفرة الضوء، فيرجع الورق أبيض
    var light = 0.0
    var contrast = 0.0
    var color = 0.0
    var sharp = 0.5
    var edges = true        // الهامش الفارغ يرجع ورقًا: لا إصبع ولا طاولة حول الصفحة

    static let raw = Look(clean: 0, white: 0, sharp: 0, edges: false)
    static let digital = Look()
    /// البطاقات ملوّنة أصلًا حتى حافتها، فلا نبيّض لونها ولا نلمس هامشها
    static let card = Look(white: 0.3, edges: false)
}

extension Look {
    /// حقل جديد لا يعطّل قراءة ما حُفظ قبله
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get(_ k: CodingKeys, _ v: Double) -> Double { (try? c.decodeIfPresent(Double.self, forKey: k)) ?? v }
        self.init(clean: get(.clean, 1), white: get(.white, 1), light: get(.light, 0), contrast: get(.contrast, 0), color: get(.color, 0), sharp: get(.sharp, 0.5))
        edges = (try? c.decodeIfPresent(Bool.self, forKey: .edges)) ?? (clean > 0.5 && white > 0.5)
    }
}

/// صورة في الذاكرة: أربعة بايتات لكل نقطة
struct Pixels: Sendable {
    var w: Int
    var h: Int
    var rgba: [UInt8]
}

enum Enhance {
    // MARK: الإضاءة

    /// ورق الصفحة كما أضاءه المصباح: سطح ناعم من ستة معاملات لكل لون. ما هو أغمق منه حبر، وما هو ألمع منه لمعة، فلا يُحسبان
    static func paper(_ p: Pixels) -> [[Float]] {
        let gw = 72, gh = max(8, 72 * p.h / max(p.w, 1))
        var cells: [(Float, Float, Float, Float, Float)] = []
        p.rgba.withUnsafeBufferPointer { b in
            for gy in 0..<gh {
                for gx in 0..<gw {
                    let x0 = gx * p.w / gw, x1 = max(x0 + 1, (gx + 1) * p.w / gw), y0 = gy * p.h / gh, y1 = max(y0 + 1, (gy + 1) * p.h / gh)
                    let sx = max(1, (x1 - x0) / 9), sy = max(1, (y1 - y0) / 9)
                    var l: [(Int, Int)] = []
                    for y in stride(from: y0, to: y1, by: sy) { for x in stride(from: x0, to: x1, by: sx) { let i = (y * p.w + x) * 4; l.append((Int(b[i]) * 3 + Int(b[i + 1]) * 6 + Int(b[i + 2]), i)) } }
                    l.sort { $0.0 > $1.0 }
                    // أوراق الخلية: ما بين ألمع عُشر ونصفها
                    let a = l.count / 10, z = max(a + 1, l.count / 2)
                    var r = 0, g = 0, u = 0
                    for (_, i) in l[a..<z] { r += Int(b[i]); g += Int(b[i + 1]); u += Int(b[i + 2]) }
                    let n = Float(z - a) * 255
                    cells.append(((Float(gx) + 0.5) / Float(gw) * 2 - 1, (Float(gy) + 0.5) / Float(gh) * 2 - 1, Float(r) / n, Float(g) / n, Float(u) / n))
                }
            }
        }
        let lum = cells.map { $0.2 * 0.3 + $0.3 * 0.6 + $0.4 * 0.1 }
        var weight = [Float](repeating: 1, count: cells.count)
        let mid = lum.sorted()[lum.count * 6 / 10]
        for i in cells.indices { let d = (lum[i] - mid) / 0.10; weight[i] = 1 / (1 + d * d) }
        var fit: [Float] = []
        for _ in 0..<8 {
            fit = solve(cells.map { ($0.0, $0.1) }, lum, weight)
            for i in cells.indices {
                let d = lum[i] - value(fit, cells[i].0, cells[i].1)
                let k: Float = d < 0 ? 0.030 : 0.045
                weight[i] = 1 / (1 + (d / k) * (d / k) * (d / k) * (d / k))
            }
        }
        return [solve(cells.map { ($0.0, $0.1) }, cells.map(\.2), weight), solve(cells.map { ($0.0, $0.1) }, cells.map(\.3), weight), solve(cells.map { ($0.0, $0.1) }, cells.map(\.4), weight)]
    }

    static func value(_ c: [Float], _ x: Float, _ y: Float) -> Float { c[0] + c[1] * x + c[2] * y + c[3] * x * x + c[4] * x * y + c[5] * y * y }

    /// أقرب سطح إلى النقاط، بأوزانها
    private static func solve(_ at: [(Float, Float)], _ v: [Float], _ w: [Float]) -> [Float] {
        var m = [[Double]](repeating: [Double](repeating: 0, count: 7), count: 6)
        for i in at.indices {
            let x = Double(at[i].0), y = Double(at[i].1), k = Double(w[i]), f = [1, x, y, x * x, x * y, y * y]
            for a in 0..<6 { for b in 0..<6 { m[a][b] += k * f[a] * f[b] }; m[a][6] += k * f[a] * Double(v[i]) }
        }
        for a in 0..<6 { m[a][a] += a == 0 ? 1e-6 : 0.02 * Double(at.count) * 0.01 }
        for a in 0..<6 {
            let t = (a..<6).max { abs(m[$0][a]) < abs(m[$1][a]) }!
            m.swapAt(a, t)
            guard abs(m[a][a]) > 1e-12 else { return [Float(v.reduce(0, +)) / Float(max(1, v.count)), 0, 0, 0, 0, 0] }
            for b in 0..<6 where b != a { let q = m[b][a] / m[a][a]; if q != 0 { for c in a..<7 { m[b][c] -= q * m[a][c] } } }
        }
        return (0..<6).map { Float(m[$0][6] / m[$0][$0]) }
    }

    // MARK: التحسين

    /// faces: أماكن الصور الشخصية بالنسب من أعلى اليسار. لونها يبقى كما هو
    static func run(_ p: Pixels, _ look: Look, faces: [CGRect] = []) -> Pixels {
        guard look != .raw, p.w > 8, p.h > 8 else { return p }
        let w = p.w, h = p.h, n = w * h
        var Y = [Float](repeating: 0, count: n), U = Y, V = Y
        let clean = Float(look.clean), white = Float(look.white), target: Float = 0.94
        let base = clean > 0 || white > 0 ? paper(p) : []
        p.rgba.withUnsafeBufferPointer { b in Y.write { Y in U.write { U in V.write { V in
            let s = Fixed(p: b.baseAddress!)
            rows(h) { y in
                let fy = (Float(y) + 0.5) / Float(h) * 2 - 1
                for x in 0..<w {
                    let i = y * w + x
                    var r = Float(s[i * 4]) / 255, g = Float(s[i * 4 + 1]) / 255, b = Float(s[i * 4 + 2]) / 255
                    if !base.isEmpty {
                        let fx = (Float(x) + 0.5) / Float(w) * 2 - 1
                        let pr = max(0.2, value(base[0], fx, fy)), pg = max(0.2, value(base[1], fx, fy)), pb = max(0.2, value(base[2], fx, fy))
                        let pl = 0.299 * pr + 0.587 * pg + 0.114 * pb, k = 1 + (min(3, max(0.6, target / pl)) - 1) * clean
                        r *= k * (1 + (min(1.6, pl / pr) - 1) * white)
                        g *= k * (1 + (min(1.6, pl / pg) - 1) * white)
                        b *= k * (1 + (min(1.6, pl / pb) - 1) * white)
                    }
                    let l = 0.299 * r + 0.587 * g + 0.114 * b
                    Y[i] = l; U[i] = b - l; V[i] = r - l
                }
            }
        } } } }
        if look.edges, !base.isEmpty { margin(&Y, &U, &V, w, h, target) }
        // بقع اللمعان الملوّنة فوق الورق ترجع بلون الورق. الحبر أغمق منها، والصورة الشخصية مستثناة
        let shine = max(0, min(1, (white - 0.5) * 2))
        if shine > 0 {
            let boxes = faces.map { (Int($0.minX * Double(w)), Int($0.maxX * Double(w)), Int($0.minY * Double(h)), Int($0.maxY * Double(h))) }
            Y.read { Y in U.write { U in V.write { V in
                rows(h) { y in
                    let here = boxes.filter { y >= $0.2 && y < $0.3 }
                    for x in 0..<w {
                        let i = y * w + x, m = (U[i] * U[i] + V[i] * V[i]).squareRoot()
                        let top: Float = here.contains { x >= $0.0 && x < $0.1 } ? 0.21 : 0.045
                        guard m > top else { continue }
                        let t = max(0, min(1, (Y[i] - 0.46) / 0.20)), k = 1 - (1 - (top + (m - top) * 0.12) / m) * t * t * (3 - 2 * t) * shine
                        U[i] = U[i] * k
                        V[i] = V[i] * k
                    }
                }
            } } }
        }
        if clean > 0 { Y = calm(Y, w, h, max(2, w / 520), 0.018 * clean) }
        // أغمق حبر في الصفحة يصير حبرًا، والورق يبقى ورقًا
        var bins = [Int](repeating: 0, count: 256)
        for i in stride(from: 0, to: n, by: max(1, n / 200_000)) { bins[min(255, max(0, Int(Y[i] * 255)))] += 1 }
        let total = bins.reduce(0, +)
        var low = 0, seen = 0
        while low < 255 { seen += bins[low]; if seen > total / 100 { break }; low += 1 }
        let dark = min(0.45, max(0.08, Float(low) / 255))
        let span = (1 + ((target - 0.08) / (target - dark) - 1) * clean) * (1 + Float(look.contrast) * 0.5)
        let white1 = target + 0.028 * clean, light = Float(look.light) * 0.22, sharp = Float(look.sharp)
        let sat = max(0, 1 + Float(look.color) * (look.color < 0 ? 1 : 0.9) + 0.16 * clean) * (look.color <= -1 ? 0 : 1)

        // الألوان ناعمة، فلا حبيبات ملوّنة
        if clean > 0 { let k = max(1, w / 900); U = box(U, w, h, k); V = box(V, w, h, k) }
        let near = blur(Y, w, h, max(1, w / 1000)), wide = blur(Y, w, h, max(3, w / 170))
        var out = [UInt8](repeating: 255, count: n * 4)
        out.write { o in Y.read { Y in U.read { U in V.read { V in near.read { near in wide.read { wide in
            rows(h) { y in
                for i in (y * w)..<(y * w + w) {
                    var l = Y[i]
                    // الحدّة: الفرق عن الجوار، بلا تكبير للحبيبات ولا هالات حول الحروف
                    let d = l - near[i], f = l - wide[i]
                    l += max(-0.16, min(0.09, d * abs(d) / (abs(d) + 0.010) * sharp * 2.6))
                    l += max(-0.14, min(0.05, f * abs(f) / (abs(f) + 0.02) * sharp * 0.55))
                    l = white1 - (target - l) * span + light
                    if l > 0.975 { l = 0.975 + (l - 0.975) * 0.3 }
                    let r = l + V[i] * sat, b = l + U[i] * sat, g = (l - 0.299 * r - 0.114 * b) / 0.587
                    o[i * 4] = byte(r); o[i * 4 + 1] = byte(g); o[i * 4 + 2] = byte(b)
                }
            }
        } } } } } }
        return Pixels(w: w, h: h, rgba: out)
    }

    /// الهامش الفارغ حول الصفحة: من كل حافة إلى الداخل ما دام اللون ليس ورقًا، ولا نصل أبدًا إلى مكان فيه كتابة.
    /// ما هو أعمق من الهامش يبقى كما هو: إصبع فوق السطور لا نخفيه، لأن ما تحته ضاع
    static func margin(_ Y: inout [Float], _ U: inout [Float], _ V: inout [Float], _ w: Int, _ h: Int, _ paper: Float) {
        let y0 = Y, u0 = U, v0 = V, step = max(1, w / 625)
        // لون النقطة مع جاراتها: غريب إذا كان أغمق من الورق القريب منه، أو ملوّنًا
        func odd(_ x: Int, _ y: Int, _ near: Float) -> Bool {
            var l: Float = 0, u: Float = 0, v: Float = 0, n: Float = 0
            for b in -1...1 { for a in -1...1 {
                let i = min(h - 1, max(0, y + b * step / 2)) * w + min(w - 1, max(0, x + a * step / 2))
                l += y0[i]; u += u0[i]; v += v0[i]; n += 1
            } }
            l /= n; u /= n; v /= n
            return l < near - 0.13 || (u * u + v * v).squareRoot() > 0.10
        }
        /// عمق الغريب من الحافة عند كل موضع، ولون الورق قربه. count: طول الحافة، limit: عمق الهامش. cut: نأخذ الهامش وحده ولو امتد ما فيه
        func depth(_ count: Int, _ limit: Int, cut: Bool = false, _ at: (Int, Int) -> (Int, Int)) -> (d: [Int], near: [Float]) {
            let gap = max(2, w / 160), slots = (count + step - 1) / step, corner = count * 26 / 1000
            // الورق وراء الهامش مباشرة: ألمع ما في الجوار، فلا يخدعنا حرف
            let reach = max(1, w / 30 / step)
            let deep = (0..<slots).map { s -> Float in
                (0..<6).map { k -> Float in let (x, y) = at(min(count - 1, s * step), limit + k * w / 250); return y0[y * w + x] }.max()!
            }
            let near = (0..<slots).map { i -> Float in
                let l = deep[max(0, i - reach)...min(slots - 1, i + reach)].sorted()
                return min(paper, max(0.62, l[l.count * 3 / 4]))
            }
            var d = [Int](repeating: 0, count: slots), over = [Bool](repeating: false, count: slots)
            for s in 0..<slots {
                let p = s * step, inCorner = p < corner || p > count - corner
                var last = -1, k = 0
                while k <= limit + gap, k - last <= gap { let (x, y) = at(min(count - 1, p), k); if odd(x, y, near[s]) { last = k }; k += max(1, step / 2) }
                d[s] = min(last, limit) + 1
                over[s] = last > limit && !inCorner && !cut        // الزاوية هامش من الجهتين، فالسواد فيها لا يعني كتابة
            }
            // جزء واحد: إذا دخل وسطه إلى الكتابة تركناه كله
            let thin = w / 110
            var s = 0
            while s < slots {
                guard d[s] > thin else { s += 1; continue }
                var e = s
                while e < slots, d[e] > thin { e += 1 }
                if (s..<e).contains(where: { over[$0] }) { for i in s..<e { d[i] = 0 } }
                s = e
            }
            // قليل من الظل حوله. وأعلى الصفحة ثنية مسننة، فنأخذها خطًا واحدًا
            let r = max(1, w / (cut ? 45 : 180) / step)
            return ((0..<slots).map { i in let m = d[max(0, i - r)...min(slots - 1, i + r)].max()!; return m == 0 ? 0 : m + (cut ? w / 600 : w / 200) }, near)
        }
        // أعلى الصفحة ثنية الجواز، والعنوان قريب منها: نأخذ شعرة فقط
        let top = depth(w, h * 11 / 1000, cut: true) { ($0, $1) }, bottom = depth(w, h * 55 / 1000) { ($0, h - 1 - $1) }
        let left = depth(h, w * 26 / 1000) { ($1, $0) }, right = depth(h, w * 22 / 1000) { (w - 1 - $1, $0) }
        let soft = Float(max(3, w / 260))
        func cover(_ e: (d: [Int], near: [Float]), _ s: Int, _ k: Int) -> (Float, Float) {
            let f = Float(s) / Float(step), i = min(e.d.count - 1, Int(f)), j = min(e.d.count - 1, i + 1), t = f - Float(i)
            let v = Float(e.d[i]) * (1 - t) + Float(e.d[j]) * t
            return v < 0.5 ? (0, paper) : (max(0, min(1, (v - Float(k)) / soft + 0.5)), e.near[i] * (1 - t) + e.near[j] * t)
        }
        let deepY = max(top.d.max() ?? 0, bottom.d.max() ?? 0) + Int(soft) + 1, deepX = max(left.d.max() ?? 0, right.d.max() ?? 0) + Int(soft) + 1
        for y in 0..<h {
            let all = y < deepY || y >= h - deepY
            for x in 0..<w where all || x < deepX || x >= w - deepX {
                let c = [cover(top, x, y), cover(bottom, x, h - 1 - y), cover(left, y, x), cover(right, y, w - 1 - x)].max { $0.0 < $1.0 }!
                guard c.0 > 0 else { continue }
                let i = y * w + x
                Y[i] += (c.1 - Y[i]) * c.0
                U[i] *= 1 - c.0
                V[i] *= 1 - c.0
            }
        }
    }

    /// يهدّئ حبيبات الورق ويترك الحواف: ما تغيّره أقل من e يصير ناعمًا
    static func calm(_ a: [Float], _ w: Int, _ h: Int, _ r: Int, _ e: Float) -> [Float] {
        let mean = box(a, w, h, r), square = box(a.map { $0 * $0 }, w, h, r)
        var k = [Float](repeating: 0, count: a.count), c = k
        let e2 = e * e
        for i in a.indices { let v = max(0, square[i] - mean[i] * mean[i]); k[i] = v / (v + e2); c[i] = mean[i] * (1 - k[i]) }
        k = box(k, w, h, r)
        c = box(c, w, h, r)
        var o = a
        for i in a.indices { o[i] = k[i] * a[i] + c[i] }
        return o
    }

    @inline(__always) private static func byte(_ v: Float) -> UInt8 { UInt8(max(0, min(255, v * 255 + 0.5))) }

    // MARK: التنعيم

    static func blur(_ a: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] { box(box(a, w, h, r), w, h, r) }

    /// متوسط الجوار، صفوفًا ثم أعمدة
    static func box(_ a: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] {
        var t = [Float](repeating: 0, count: a.count), o = t
        let k = 1 / Float(2 * r + 1), band = max(1, (w + 15) / 16)
        a.read { a in t.write { t in
            rows(h) { y in
                let s = y * w
                var sum: Float = 0
                for x in -r...r { sum += a[s + min(w - 1, max(0, x))] }
                for x in 0..<w { t[s + x] = sum * k; sum += a[s + min(w - 1, x + r + 1)] - a[s + max(0, x - r)] }
            }
        } }
        t.read { t in o.write { o in
            rows(16) { c in
                let x0 = c * band, x1 = min(w, x0 + band)
                guard x0 < x1 else { return }
                var sum = [Float](repeating: 0, count: x1 - x0)
                for y in -r...r { let s = min(h - 1, max(0, y)) * w; for x in x0..<x1 { sum[x - x0] += t[s + x] } }
                for y in 0..<h {
                    let add = min(h - 1, y + r + 1) * w, sub = max(0, y - r) * w
                    for x in x0..<x1 { o[y * w + x] = sum[x - x0] * k; sum[x - x0] += t[add + x] - t[sub + x] }
                }
            }
        } }
        return o
    }

    static func rows(_ n: Int, _ f: @Sendable (Int) -> Void) { DispatchQueue.concurrentPerform(iterations: n, execute: f) }
}

/// ذاكرة يكتب فيها عدة خيوط، كل خيط في صفوفه وحده
struct Raw<T>: @unchecked Sendable {
    let p: UnsafeMutablePointer<T>
    subscript(i: Int) -> T { get { p[i] } nonmutating set { p[i] = newValue } }
}
struct Fixed<T>: @unchecked Sendable {
    let p: UnsafePointer<T>
    subscript(i: Int) -> T { p[i] }
}
extension Array {
    mutating func write(_ f: (Raw<Element>) -> Void) { withUnsafeMutableBufferPointer { f(Raw(p: $0.baseAddress!)) } }
    func read(_ f: (Fixed<Element>) -> Void) { withUnsafeBufferPointer { f(Fixed(p: $0.baseAddress!)) } }
}
