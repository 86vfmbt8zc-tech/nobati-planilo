import Foundation
import simd

/// طريق الطائرة في السماء، محسوبًا في الهاتف وحده. لا شيء هنا يحتاج إلى إنترنت
struct Airway {
    struct Spot: Codable, Hashable { var lat: Double; var lon: Double }
    enum Phase: String, Codable { case ground, climb, cruise, descent, down }

    static let earth = 6371.0
    let a: Spot
    let b: Spot
    let km: Double
    /// كم تبقى الطائرة في الجو بالدقائق. قيست على رحلات حقيقية، ومنها بولونيا تونس: نحو 77 دقيقة
    let air: Double
    /// أعلى ارتفاع بالمتر
    let top: Double

    private let va: SIMD3<Double>
    private let vb: SIMD3<Double>
    private let n: SIMD3<Double>
    private let w: Double
    private let climb: Double
    private let fall: Double
    // السرعة عند الإقلاع والهبوط، جزءًا من سرعة السفر
    private static let first = 0.35, last = 0.28

    init?(_ a: Spot, _ b: Spot) {
        self.a = a
        self.b = b
        va = Self.vector(a)
        vb = Self.vector(b)
        w = acos(max(-1, min(1, simd_dot(va, vb))))
        guard w > 0.004, w < 3 else { return nil }
        n = simd_normalize(simd_cross(va, vb))
        km = w * Self.earth
        air = km / 14 + 15
        top = min(10700, 4000 + km * 7)
        climb = min(18, 0.28 * air)
        fall = min(22, 0.33 * air)
    }

    static func vector(_ s: Spot) -> SIMD3<Double> {
        let la = s.lat * .pi / 180, lo = s.lon * .pi / 180
        return SIMD3(cos(la) * cos(lo), cos(la) * sin(lo), sin(la))
    }
    private static func spot(_ v: SIMD3<Double>) -> Spot { Spot(lat: asin(max(-1, min(1, v.z))) * 180 / .pi, lon: atan2(v.y, v.x) * 180 / .pi) }
    static func km(_ a: Spot, _ b: Spot) -> Double { acos(max(-1, min(1, simd_dot(vector(a), vector(b))))) * earth }

    // MARK: المكان على الطريق

    /// مكان على الطريق، من صفر إلى واحد. off: كم كيلومترًا إلى يمينه
    func spot(_ f: Double, off: Double = 0) -> Spot {
        let f = max(0, min(1, f))
        let p = (sin((1 - f) * w) * va + sin(f * w) * vb) / sin(w)
        guard abs(off) > 0.01 else { return Self.spot(p) }
        let t = off / Self.earth
        return Self.spot(simd_normalize(cos(t) * p - sin(t) * n))
    }
    /// كم قُطع من الطريق عند هذا المكان. قد يقل عن صفر أو يزيد عن واحد
    func along(_ s: Spot) -> Double {
        let p = Self.vector(s), q = simd_normalize(p - simd_dot(n, p) * n)
        return atan2(simd_dot(simd_cross(va, q), n), simd_dot(va, q)) / w
    }
    /// كم يبعد عن الطريق بالكيلومتر. موجب: على يمين الطائرة
    func side(_ s: Spot) -> Double { -asin(max(-1, min(1, simd_dot(n, Self.vector(s))))) * Self.earth }
    /// اتجاه الطائرة بالدرجات من الشمال
    func course(_ f: Double) -> Double {
        let p = spot(max(0, min(0.999, f))), q = spot(max(0, min(0.999, f)) + 0.001)
        let x = p.lat * .pi / 180, y = q.lat * .pi / 180, d = (q.lon - p.lon) * .pi / 180
        let c = atan2(sin(d) * cos(y), cos(x) * sin(y) - sin(x) * cos(y) * cos(d)) * 180 / .pi
        return c < 0 ? c + 360 : c
    }

    // MARK: الوقت: صعود ثم سفر ثم نزول

    /// كم قُطع من الطريق بعد كذا دقيقة من الإقلاع
    func done(_ min: Double) -> Double {
        let t = Swift.max(0, Swift.min(air, min)), a = Self.first, b = Self.last
        let up = (1 + a) / 2 * climb, mid = air - climb - fall, all = up + mid + (1 + b) / 2 * fall
        if t < climb { return (a * t + (1 - a) * t * t / (2 * climb)) / all }
        if t < climb + mid { return (up + t - climb) / all }
        let x = t - climb - mid
        return (up + mid + x - (1 - b) * x * x / (2 * fall)) / all
    }
    /// بعد كم دقيقة تصل إلى هذا الجزء من الطريق
    func minutes(_ f: Double) -> Double {
        if f <= 0 { return 0 }
        if f >= 1 { return air }
        var lo = 0.0, hi = air
        for _ in 0..<44 { let m = (lo + hi) / 2; if done(m) < f { lo = m } else { hi = m } }
        return (lo + hi) / 2
    }
    func height(_ min: Double) -> Double {
        if min <= 0 || min >= air { return 0 }
        if min < climb { return top * (1 - pow(1 - min / climb, 1.7)) }
        if min > air - fall { return top * pow((air - min) / fall, 0.95) }
        return top
    }
    /// كيلومتر في الساعة
    func speed(_ min: Double) -> Double {
        if min <= 0 || min >= air { return 0 }
        let full = km / ((1 + Self.first) / 2 * climb + air - climb - fall + (1 + Self.last) / 2 * fall) * 60
        if min < climb { return full * (Self.first + (1 - Self.first) * min / climb) }
        if min > air - fall { return full * (1 - (1 - Self.last) * (min - air + fall) / fall) }
        return full
    }
    func phase(_ min: Double) -> Phase { min <= 0 ? .ground : min < climb ? .climb : min < air - fall ? .cruise : min < air ? .descent : .down }
    /// متى يبدأ النزول، بالدقائق من الإقلاع
    var descends: Double { air - fall }

    // MARK: أين الطائرة الآن

    struct Place: Equatable {
        var spot: Spot
        var done: Double
        var height: Double          // متر
        var speed: Double           // كم في الساعة
        var course: Double
        var phase: Phase
        /// من قمر الملاحة قبل لحظات. وإلا فهو حساب بالوقت
        var real: Bool
        var lands: Date
        var minute: Double          // من الإقلاع
    }

    /// up: متى تركت الأرض. fix: آخر مكان أكيد. بينهما وبعدهما نكمل بالحساب، ونصحّح كلما عاد القمر
    func place(_ t: Date, up: Date, fix: SkyFix? = nil) -> Place {
        var start = up, off = 0.0, from = 0.0
        if let x = fix {
            from = max(0, min(0.995, along(x.spot)))
            start = x.t.addingTimeInterval(-minutes(from) * 60)
            off = side(x.spot)
        }
        let m = t.timeIntervalSince(start) / 60, f = done(m), age = fix.map { t.timeIntervalSince($0.t) } ?? .infinity
        // كلما اقتربت من المدينة رجعت إلى الطريق
        let bend = f > from && from < 0.995 ? (1 - f) / (1 - from) : 1
        var p = Place(spot: spot(f, off: off * bend), done: f, height: height(m), speed: speed(m), course: course(f), phase: phase(m), real: false,
                      lands: start.addingTimeInterval(air * 60), minute: max(0, min(air, m)))
        if let x = fix, age >= -5, age < 150 {
            p.real = age < 60
            if let h = x.height { p.height = h }
            if x.speed > 0 { p.speed = x.speed }
            if x.course >= 0 { p.course = x.course }
        }
        return p
    }
}

/// قراءة واحدة من قمر الملاحة
struct SkyFix: Codable, Hashable {
    var t: Date
    var lat: Double
    var lon: Double
    var height: Double?
    var speed = 0.0                 // كم في الساعة
    var course = -1.0
    var spot: Airway.Spot { Airway.Spot(lat: lat, lon: lon) }
}

/// ضغط الهواء في المقصورة: ينزل بعد الإقلاع ويرجع عند النزول. به نعرفهما ولو لم يصل القمر إلى مقعدك
struct Cabin {
    private(set) var base = 0.0     // على الأرض، بالكيلوباسكال
    private(set) var low = 200.0
    private var falling: Date?
    private var rising: Date?

    enum News: Equatable { case up(Date), descent(Date) }

    mutating func read(_ kpa: Double, _ t: Date, flying: Bool) -> News? {
        guard kpa > 50, kpa < 110 else { return nil }
        if !flying {
            base = max(base * 0.999995, kpa)
            low = kpa
            // نزل كما ينزل فوق مئة متر، واستمر نصف دقيقة: ليست هبّة ولا درجًا
            guard base - kpa > 1.2 else { falling = nil; return nil }
            if falling == nil { falling = t }
            guard t.timeIntervalSince(falling!) > 30, base - kpa > 1.8 else { return nil }
            falling = nil
            return .up(t.addingTimeInterval(-100))
        }
        low = min(low, kpa)
        guard base - low > 8, kpa - low > 1.2 else { rising = nil; return nil }
        if rising == nil { rising = t; return nil }
        guard t.timeIntervalSince(rising!) > 45, t.timeIntervalSince(rising!) < 120 else { return nil }
        rising = .distantPast       // مرة واحدة
        return .descent(t.addingTimeInterval(-150))
    }
}
