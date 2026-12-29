import Foundation

/// طريق رحلتك كما طارت فعلًا: نقطة كل ربع دقيقة من قمر الملاحة. تبقى في هاتفك، وتعيدها متى شئت
enum Trail {
    struct Dot: Codable, Equatable { var t: Double; var lat: Double; var lon: Double; var h: Double; var v: Double }

    private static var memory: [String: [Dot]] = [:]
    private static let dir: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("trails", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    /// مفتاح الرحلة يبدأ برقم وثيقتها، فتُحذف معها
    private static func file(_ key: String) -> URL { dir.appendingPathComponent(String(key.filter { $0.isLetter || $0.isNumber || $0 == "-" }) + ".json") }

    @MainActor static func dots(_ key: String) -> [Dot] {
        if let l = memory[key] { return l }
        let l = (try? Data(contentsOf: file(key))).flatMap { try? JSONDecoder().decode([Dot].self, from: $0) } ?? []
        memory[key] = l
        return l
    }
    @MainActor static func add(_ key: String, _ s: Airway.Spot, _ h: Double, _ v: Double, _ t: Date, force: Bool = false) {
        var l = dots(key)
        guard force || t.timeIntervalSince1970 - (l.last?.t ?? 0) >= 15 else { return }
        l.append(Dot(t: t.timeIntervalSince1970.rounded(), lat: (s.lat * 10000).rounded() / 10000, lon: (s.lon * 10000).rounded() / 10000, h: h.rounded(), v: v.rounded()))
        memory[key] = l
        // الهاتف مقفل في جيبك والطائرة تطير، فالملف يُكتب ولو كان مقفلًا
        if let d = try? JSONEncoder().encode(l) { try? d.write(to: file(key), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
    @MainActor static func remove(_ doc: UUID) {
        memory = memory.filter { !$0.key.hasPrefix(doc.uuidString) }
        for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [] where f.lastPathComponent.hasPrefix(doc.uuidString) { try? FileManager.default.removeItem(at: f) }
    }

    /// أين كانت الطائرة في هذه اللحظة، بين نقطتين مسجّلتين
    static func at(_ l: [Dot], _ t: Double) -> Dot? {
        guard let a = l.first, let z = l.last else { return nil }
        if t <= a.t { return a }
        if t >= z.t { return z }
        var lo = 0, hi = l.count - 1
        while hi - lo > 1 { let m = (lo + hi) / 2; if l[m].t <= t { lo = m } else { hi = m } }
        let p = l[lo], q = l[hi], k = (t - p.t) / max(0.001, q.t - p.t)
        func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * k }
        return Dot(t: t, lat: mix(p.lat, q.lat), lon: mix(p.lon, q.lon), h: mix(p.h, q.h), v: mix(p.v, q.v))
    }
}
