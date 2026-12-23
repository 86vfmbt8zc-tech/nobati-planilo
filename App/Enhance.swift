import Foundation

/// كيف تبدو الصفحة. الضبط ضوء وألوان وحدّة فقط، ولا يغيّر حرفًا ولا رقمًا
struct Look: Codable, Hashable, Sendable {
    var clean = 1.0         // إزالة الظل
    var white = 1.0         // إزالة صفرة الضوء، فيرجع الورق أبيض
    var light = 0.0
    var contrast = 0.0
    var color = 0.0
    var sharp = 0.5

    static let raw = Look(clean: 0, white: 0, sharp: 0)
    static let digital = Look()
    /// البطاقات ملوّنة أصلًا، فلا نبيّض لونها
    static let card = Look(white: 0.3)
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

    static func run(_ p: Pixels, _ look: Look) -> Pixels {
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
        // أغمق حبر في الصفحة يصير حبرًا، والورق يبقى ورقًا
        var bins = [Int](repeating: 0, count: 256)
        for i in stride(from: 0, to: n, by: max(1, n / 200_000)) { bins[min(255, max(0, Int(Y[i] * 255)))] += 1 }
        let total = bins.reduce(0, +)
        var low = 0, seen = 0
        while low < 255 { seen += bins[low]; if seen > total / 100 { break }; low += 1 }
        let dark = min(0.45, max(0.08, Float(low) / 255))
        let span = (1 + ((target - 0.08) / (target - dark) - 1) * clean) * (1 + Float(look.contrast) * 0.5)
        let light = Float(look.light) * 0.22, sharp = Float(look.sharp)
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
                    l = target - (target - l) * span + light
                    if l > 0.97 { l = 0.97 + (l - 0.97) * 0.3 }
                    let r = l + V[i] * sat, b = l + U[i] * sat, g = (l - 0.299 * r - 0.114 * b) / 0.587
                    o[i * 4] = byte(r); o[i * 4 + 1] = byte(g); o[i * 4 + 2] = byte(b)
                }
            }
        } } } } } }
        return Pixels(w: w, h: h, rgba: out)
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
