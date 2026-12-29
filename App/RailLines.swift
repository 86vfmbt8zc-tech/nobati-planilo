import Foundation

/// المدن التي يمر بها الخط بين محطتين، وأين تقع عليه. من خريطة السكك، لا من تذكرتك، فلا نكتب لها وقتًا
enum RailLines {
    struct Stop: Equatable { var name: String; var at: Double }

    private static let text = """
    Munich,Innsbruck,Brennero,Fortezza,Bressanone,Bolzano,Trento,Rovereto,Verona,Bologna
    Malles,Spondigna,Silandro,Laces,Merano,Bolzano
    Milan,Brescia,Verona,Vicenza,Padua,Venice,Trieste
    Milan,Piacenza,Parma,Reggio Emilia,Modena,Bologna,Florence,Rome,Naples,Salerno
    Padua,Bologna
    Turin,Milan
    Turin,Genoa,Pisa
    Milan,Genoa
    Florence,Pisa,Livorno,Civitavecchia,Rome
    Bologna,Rimini,Ancona,Bari
    Naples,Bari
    Venice,Udine
    Rome,Fiumicino Airport
    Milan,Malpensa Airport
    Innsbruck,Landeck,Zurich
    Innsbruck,Salzburg,Vienna
    Munich,Salzburg
    Paris,Lyon,Marseille
    Tunis,Sousse,Sfax,Gafsa
    Palermo,Catania
    """
    /// كل محطة وجاراتها على السكة
    static let near: [String: Set<String>] = {
        var g: [String: Set<String>] = [:]
        for l in text.split(separator: "\n") {
            let c = l.split(separator: ",").map { Stations.mark + $0.trimmingCharacters(in: .whitespaces) }
            for (a, b) in zip(c, c.dropFirst()) { g[a, default: []].insert(b); g[b, default: []].insert(a) }
        }
        return g
    }()

    private static func km(_ a: String, _ b: String) -> Double {
        guard let x = Stations.get(a), let y = Stations.get(b) else { return .infinity }
        return Airway.km(.init(lat: x.lat, lon: x.lon), .init(lat: y.lat, lon: y.lon))
    }

    /// أقصر طريق على السكة، ثم المدن المتباعدة منه فقط، فلا تتزاحم الأسماء
    static func between(_ a: String, _ b: String) -> [Stop] {
        guard a != b, near[a] != nil, near[b] != nil else { return [] }
        var far = [a: 0.0], from: [String: String] = [:], open: Set<String> = [a], done: Set<String> = []
        while let c = open.min(by: { far[$0]! < far[$1]! }), c != b {
            open.remove(c)
            done.insert(c)
            for n in near[c] ?? [] where !done.contains(n) {
                let d = far[c]! + km(c, n)
                if d < far[n] ?? .infinity { far[n] = d; from[n] = c; open.insert(n) }
            }
        }
        guard let all = far[b], all > 0, from[b] != nil else { return [] }
        var way: [String] = [], c = b
        while let p = from[c], p != a { way.insert(p, at: 0); c = p }
        // المدن الكبيرة أولًا، ثم الصغيرة إن بقي لها مكان، فيكون الاسم نفسه في الذهاب والعودة
        var out: [Stop] = []
        for s in way.filter({ !small.contains($0) }) + way.filter(small.contains) {
            let f = far[s]! / all
            guard f > 0.12, f < 0.88, !out.contains(where: { abs($0.at - f) <= 0.17 }), let p = Stations.get(s) else { continue }
            out.append(Stop(name: p.city, at: f))
        }
        return out.sorted { $0.at < $1.at }
    }
    private static let small = Set(["Brennero", "Fortezza", "Bressanone", "Rovereto", "Spondigna", "Silandro", "Laces", "Piacenza", "Reggio Emilia", "Modena", "Landeck", "Civitavecchia"].map { Stations.mark + $0 })
}

/// وقت الرحلة في السماء: شروق إذا طلعت الشمس وأنت في القطار، وغروب إذا غابت، وإلا نهار أو ليل
enum RailSky: String {
    case dawn, day, dusk, night

    init(_ f: Flight) {
        guard let p = f.start, let go = f.depart else { self = .dawn; return }
        let q = f.end ?? p, a = Self.sun(go, p.lat, p.lon), b = Self.sun(f.arrive ?? go.addingTimeInterval(3600), q.lat, q.lon)
        if max(a, b) <= -4 { self = .night } else if min(a, b) >= 5 { self = .day } else { self = b > a ? .dawn : .dusk }
    }
    /// ارتفاع الشمس عن الأفق بالدرجات
    static func sun(_ t: Date, _ lat: Double, _ lon: Double) -> Double {
        let r = Double.pi / 180, d = t.timeIntervalSince1970 / 86400 - 10957.5
        let g = (357.529 + 0.98560028 * d) * r, q = 280.459 + 0.98564736 * d
        let l = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) * r, e = 23.439 * r
        let ra = atan2(cos(e) * sin(l), cos(l)), dec = asin(sin(e) * sin(l))
        let h = (280.46061837 + 360.98564736629 * d + lon) * r - ra
        let up = sin(lat * r) * sin(dec) + cos(lat * r) * cos(dec) * cos(h)
        return asin(up) / r
    }
}
