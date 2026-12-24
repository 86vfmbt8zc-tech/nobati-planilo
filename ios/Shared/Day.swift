import Foundation

// يوم العمل كما يفهمه التطبيق والأداة معًا: النوبات، والأوقات، والنصوص العربية

// شكل النوبات بعد فك التشفير (data/shifts.enc)، وهي نفسها النسخة المحفوظة في الهاتف
struct RemoteDay: Codable {
    var date: String            // 2026-12-20
    var off: Bool?
    var times: [[String]]?      // [["17:00","22:15"]]
    var guestsMorning: Int?
    var guestsEvening: Int?
}
struct RemoteFile: Codable {
    var updated: String?
    var days: [RemoteDay]
}

struct Interval: Hashable {
    var start: Date
    var end: Date
    var text: String
    var hours: Double { end.timeIntervalSince(start) / 3600 }
}

struct DayPlan: Identifiable {
    var id: String { raw.date + "-\(date.timeIntervalSince1970)" }
    var raw: RemoteDay
    var date: Date
    var intervals: [Interval]
    var isOff: Bool { raw.off ?? false }
    var isRest: Bool { intervals.isEmpty }
}

let rome: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Rome")!
    return c
}()

let dayNames = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
let shortDayNames = ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"]
let monthNames = ["يناير", "فبراير", "مارس", "أبريل", "ماي", "جوان", "جويلية", "أوت", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]

extension DayPlan {
    init?(remote r: RemoteDay) {
        let f = DateFormatter()
        f.calendar = rome
        f.timeZone = rome.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let day = f.date(from: r.date) else { return nil }
        var list: [Interval] = []
        for t in r.times ?? [] where t.count == 2 {
            guard let s = DayPlan.time(t[0], on: day), var e = DayPlan.time(t[1], on: day) else { continue }
            if e <= s { e = rome.date(byAdding: .day, value: 1, to: e)! }
            list.append(Interval(start: s, end: e, text: twelveHour(t[0]) + " - " + twelveHour(t[1])))
        }
        self.init(raw: r, date: day, intervals: list)
    }

    static func time(_ hhmm: String, on day: Date) -> Date? {
        let p = hhmm.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
        return rome.date(bySettingHour: h, minute: m, second: 0, of: day)
    }
}

// MARK: نصوص

/// 14:30 -> 2:30
func clockText(_ d: Date) -> String {
    let h = rome.component(.hour, from: d), m = rome.component(.minute, from: d)
    return twelveHour(String(format: "%02d:%02d", h, m))
}

/// 6.5 أو 2 (والفاصلة العربية إذا الهاتف على الأرقام الشرقية)
func hoursText(_ h: Double) -> String {
    let r = (h * 10).rounded() / 10
    let s = r == r.rounded() ? String(Int(r)) : String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), r)
    let t = loc(s)
    return phoneArabicDigits() ? t.replacingOccurrences(of: ".", with: "٫") : t
}

// 8.2 أو ٨٫٢ حسب إعداد الهاتف
func euros(_ v: Double) -> String {
    let t = loc(String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), v))
    return phoneArabicDigits() ? t.replacingOccurrences(of: ".", with: "٫") : t
}

/// 6 س 40 د
func spanText(_ seconds: TimeInterval) -> String {
    let m = max(1, Int((seconds / 60).rounded(.up)))
    let h = m / 60, r = m % 60
    if h == 0 { return loc("\(r)") + " دقيقة" }
    if r == 0 { return loc("\(h)") + " س" }
    return loc("\(h)") + " س " + loc("\(r)") + " د"
}

/// 650 مترًا، 3.4 كم، 52 كم
func distanceText(_ meters: Double) -> String {
    if meters < 950 {
        let m = max(50, Int((meters / 50).rounded()) * 50)
        return loc("\(m)") + (m % 100 == 0 ? " متر" : " مترًا")
    }
    return meters < 9950 ? hoursText(meters / 1000) + " كم" : loc("\(Int((meters / 1000).rounded()))") + " كم"
}

/// 8 دقائق، 55 دقيقة، 1 س 10 د
func minutesText(_ m: Int) -> String {
    switch m {
    case ..<1: return "أقل من دقيقة"
    case 1: return "دقيقة"
    case 2: return "دقيقتين"
    case 3...10: return loc("\(m)") + " دقائق"
    default: return spanText(Double(m) * 60)
    }
}

func parseDay(_ s: String) -> Date? {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = rome.timeZone
    return f.date(from: s)
}

/// اليوم، غدًا، أو اسم اليوم
func relativeDayName(_ d: Date) -> String {
    if rome.isDateInToday(d) { return "اليوم" }
    if rome.isDateInTomorrow(d) { return "غدًا" }
    return dayNames[rome.component(.weekday, from: d) - 1]
}
