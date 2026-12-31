import CoreLocation
import Foundation

// الطقس وقت خروجك إلى العمل. من Open-Meteo: مجاني وبلا حساب، والموقع يُرسل مقرّبًا إلى نحو كيلومتر
struct Sky: Hashable {
    enum Kind { case snow, ice, rain }
    var kind: Kind
    var degrees: Int

    var icon: String {
        switch kind { case .snow: return "cloud.snow.fill"; case .ice: return "snowflake"; case .rain: return "cloud.rain.fill" }
    }
    var name: String {
        switch kind {
        case .snow: return tr("ثلج يتساقط", "snow", "Schneefall", "neve")
        case .ice: return tr("الطريق زلق", "icy road", "glatte Straße", "strada ghiacciata")
        case .rain: return tr("مطر", "rain", "Regen", "pioggia")
        }
    }
    var text: String { name.firstUp + comma + tr("الحرارة " + ltr("\(degrees)"), "\(degrees)°", "\(degrees)°", "\(degrees)°") }

    /// كم يطول الطريق
    func slower(_ by: Travel) -> Double {
        switch (by, kind) {
        case (.transit, _): return 1
        case (_, .snow): return 1.35
        case (_, .ice): return 1.2
        case (_, .rain): return 1.1
        }
    }
}

/// حال الجو كما يُعرض: أيقونة ودرجة، وما ينزل من السماء
struct Air: Hashable {
    enum Falling { case none, snow, rain }
    var code: Int
    var degrees: Int
    var night: Bool

    var falling: Falling {
        switch code {
        case 71...77, 85, 86: return .snow
        case 51...67, 80...82, 95...99: return .rain
        default: return .none
        }
    }
    /// كم من النجوم يظهر خلف الغيوم
    var clear: Double {
        switch code {
        case 0, 1: return 1
        case 2: return 0.7
        case 3: return 0.3
        default: return 0.12
        }
    }
    var icon: String {
        switch code {
        case 0, 1: return night ? "moon.stars.fill" : "sun.max.fill"
        case 2: return night ? "cloud.moon.fill" : "cloud.sun.fill"
        case 45, 48: return "cloud.fog.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return falling == .snow ? "cloud.snow.fill" : falling == .rain ? "cloud.rain.fill" : "cloud.fill"
        }
    }
    var name: String {
        switch code {
        case 0, 1: return tr("صافٍ", "Clear", "Klar", "Sereno")
        case 2: return tr("غيوم متفرقة", "Partly cloudy", "Leicht bewölkt", "Poco nuvoloso")
        case 45, 48: return tr("ضباب", "Fog", "Nebel", "Nebbia")
        case 95...99: return tr("عاصفة", "Storm", "Gewitter", "Temporale")
        default: return falling == .snow ? tr("ثلج", "Snow", "Schnee", "Neve") : falling == .rain ? tr("مطر", "Rain", "Regen", "Pioggia") : tr("غائم", "Cloudy", "Bewölkt", "Nuvoloso")
        }
    }
    var heat: String { ltr("\(degrees)°") }
}

@MainActor
enum Weather {
    private struct Reply: Codable {
        struct Hourly: Codable {
            var time: [TimeInterval]
            var temperature_2m: [Double?]
            var weather_code: [Int?]
            var snow_depth: [Double?]?
        }
        var hourly: Hourly
    }
    private static let key = "weather"
    private static var cached: Reply? = UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Reply.self, from: $0) }
    private static var fetched = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "weatherAt"))

    static func refresh(near c: CLLocationCoordinate2D) async {
        guard Date().timeIntervalSince(fetched) > 3600 else { return }
        let place = String(format: "latitude=%.2f&longitude=%.2f", locale: Locale(identifier: "en_US_POSIX"), c.latitude, c.longitude)
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?\(place)&hourly=temperature_2m,weather_code,snow_depth&timeformat=unixtime&forecast_days=7") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        guard let (d, resp) = try? await URLSession.shared.data(for: req), (resp as? HTTPURLResponse)?.statusCode == 200,
              let r = try? JSONDecoder().decode(Reply.self, from: d) else { return }
        cached = r
        fetched = Date()
        UserDefaults.standard.set(d, forKey: key)
        UserDefaults.standard.set(fetched.timeIntervalSince1970, forKey: "weatherAt")
    }

    /// nil: الطقس عادي أو غير معروف
    static func sky(at date: Date) -> Sky? {
        guard let h = cached?.hourly, let i = h.time.lastIndex(where: { $0 <= date.timeIntervalSince1970 }),
              date.timeIntervalSince1970 - h.time[i] < 3600,
              i < h.weather_code.count, i < h.temperature_2m.count,
              let code = h.weather_code[i], let t = h.temperature_2m[i] else { return nil }
        let ground = h.snow_depth.flatMap { i < $0.count ? $0[i] : nil } ?? 0
        let kind: Sky.Kind
        switch code {
        case 71...77, 85, 86: kind = .snow
        case 56, 57, 66, 67: kind = .ice
        case 51...65, 80...82, 95...99: kind = .rain
        default:
            guard t <= 0, ground > 0.01 else { return nil }
            kind = .ice
        }
        return Sky(kind: kind, degrees: Int(t.rounded()))
    }

    /// حال الجو في ساعة: للعرض على البطاقات
    static func air(at date: Date) -> Air? {
        guard let h = cached?.hourly, let i = h.time.lastIndex(where: { $0 <= date.timeIntervalSince1970 }),
              date.timeIntervalSince1970 - h.time[i] < 3600, i < h.weather_code.count, i < h.temperature_2m.count,
              let code = h.weather_code[i], let t = h.temperature_2m[i] else { return nil }
        return Air(code: code, degrees: Int(t.rounded()), night: Orb.isNight(date))
    }

    #if DEBUG
    /// أسبوع شتوي للتصوير: ثلج اليوم، ثم صحو، ثم غيوم ومطر
    static func loadSample() {
        let start = rome.startOfDay(for: Date()).timeIntervalSince1970, only = UserDefaults.standard.string(forKey: "sky").flatMap(Int.init)
        let codes = [73, 1, 2, 3, 61, 0, 71]
        var hours: [Double] = [], heat: [Double] = [], sky: [Int] = []
        for i in 0..<168 {
            let day = i / 24, hour = Double(i % 24)
            hours.append(start + Double(i) * 3600)
            heat.append(-3.0 + 5.0 * sin((hour - 8.0) / 24.0 * 2.0 * Double.pi) + Double(day % 3))
            sky.append(only ?? codes[day])
        }
        cached = Reply(hourly: .init(time: hours, temperature_2m: heat, weather_code: sky, snow_depth: nil))
        fetched = Date()
    }
    static func load(sample code: Int, degrees: Double) {
        let start = (Date().timeIntervalSince1970 / 3600).rounded(.down) * 3600
        let hours = (0..<72).map { start + Double($0) * 3600 }
        cached = Reply(hourly: .init(time: hours, temperature_2m: hours.map { _ in degrees }, weather_code: hours.map { _ in code }, snow_depth: nil))
        fetched = Date()
    }
    #endif
}
