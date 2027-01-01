import Foundation

// يوم العمل كما يفهمه التطبيق والأداة معًا: النوبات، والأوقات، والنصوص المشتركة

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
    /// النهاية في الجدول، إذا انتهيت أنت في وقت آخر
    var due: Date?
    /// وقتك انتهى وما زلت تعمل: النهاية تتقدم مع الساعة
    var open = false

    var hours: Double { end.timeIntervalSince(start) / 3600 }
    var planned: Date { due ?? end }
    /// كم زدت على الجدول، أو نقصت عنه
    var extra: TimeInterval { end.timeIntervalSince(planned) }
    /// أوقاتها كما كتبها الفندق
    var plannedText: String { due == nil ? text : clockText(start) + " - " + clockText(planned) }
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

/// الأسماء كما تُكتب وسط الجملة (بالإيطالية بحرف صغير)، و`firstUp` في أول السطر
var dayNames: [String] {
    switch Lang.now {
    case .ar: return ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
    case .en: return ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    case .de: return ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"]
    case .it: return ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"]
    }
}
var shortDayNames: [String] {
    switch Lang.now {
    case .ar: return ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"]
    case .en: return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    case .de: return ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    case .it: return ["dom", "lun", "mar", "mer", "gio", "ven", "sab"]
    }
}
var monthNames: [String] {
    switch Lang.now {
    case .ar: return ["يناير", "فبراير", "مارس", "أبريل", "ماي", "جوان", "جويلية", "أوت", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
    case .en: return ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    case .de: return ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
    case .it: return ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]
    }
}
/// 22 ديسمبر، 22. Dezember
func dayMonth(_ d: Date) -> String {
    let day = loc("\(rome.component(.day, from: d))"), month = monthNames[rome.component(.month, from: d) - 1]
    return day + (Lang.now == .de ? ". " : " ") + month
}

extension DayPlan {
    init?(remote r: RemoteDay) { self.init(remote: r, ends: Ends.all) }
    init?(remote r: RemoteDay, ends: [RealEnd]) {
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
            var iv = Interval(start: s, end: e, text: twelveHour(t[0]) + " - " + twelveHour(t[1]))
            // وقتك الحقيقي. وإذا مدّد الفندق النوبة بعد أن تجاوزت وقتها، فالجدول لحق بك
            if let r = Ends.of(s, in: ends), r.end > s, r.open ? r.end >= e : r.end != e {
                (iv.due, iv.end, iv.open) = (e, r.end, r.open)
                if !r.open { iv.text = twelveHour(t[0]) + " - " + clockText(r.end) }
            }
            list.append(iv)
        }
        self.init(raw: r, date: day, intervals: list)
    }
    /// يتغيّر كلما غيّرت نهاية نوبة، لا كل دقيقة وأنت تعمل بعد وقتك
    var ends: String { intervals.map { $0.open ? "+" : "\(Int($0.end.timeIntervalSince1970))" }.joined(separator: ",") }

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

/// الفاصلة العشرية: العربية مع الأرقام الشرقية، وفاصلة عادية بالألمانية والإيطالية
private func decimal(_ s: String) -> String {
    let mark = phoneArabicDigits() ? "٫" : Lang.now == .de || Lang.now == .it ? "," : "."
    return loc(s).replacingOccurrences(of: ".", with: mark)
}

/// 6.5 أو 2
func hoursText(_ h: Double) -> String {
    let r = (h * 10).rounded() / 10
    let s = r == r.rounded() ? String(Int(r)) : String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), r)
    return decimal(s)
}
/// 6.5 ساعة
func hoursLabel(_ h: Double) -> String {
    hoursText(h) + (Lang.now == .it && h == 1 ? "\u{00A0}ora" : hoursUnit)
}
var hoursUnit: String { tr(" ساعة", "\u{00A0}h", "\u{00A0}Std.", "\u{00A0}ore") }

// 8.2 أو ٨٫٢ حسب إعداد الهاتف
func euros(_ v: Double) -> String {
    decimal(String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), v))
}
/// بعد الرقم: «يورو» بالعربية، والرمز في غيرها
var euroMark: String { tr(" يورو", "\u{00A0}€", "\u{00A0}€", "\u{00A0}€") }
func euroText(_ v: Int) -> String { loc("\(v)") + euroMark }
func approx(_ s: String) -> String { tr("نحو \(s)", "about \(s)", "ca. \(s)", "circa \(s)") }

/// 6 س 40 د
func spanText(_ seconds: TimeInterval) -> String {
    let m = max(1, Int((seconds / 60).rounded(.up)))
    let h = m / 60, r = m % 60
    let hours = loc("\(h)") + tr(" س", "\u{00A0}h", "\u{00A0}h", "\u{00A0}h")
    if h == 0 { return loc("\(r)") + tr(" دقيقة", "\u{00A0}min", "\u{00A0}min", "\u{00A0}min") }
    if r == 0 { return hours }
    return hours + tr(" ", "\u{00A0}", "\u{00A0}", "\u{00A0}") + loc("\(r)") + tr(" د", "\u{00A0}min", "\u{00A0}min", "\u{00A0}min")
}

/// 650 مترًا، 3.4 كم، 52 كم
func distanceText(_ meters: Double) -> String {
    if meters < 950 {
        let m = max(50, Int((meters / 50).rounded()) * 50)
        return loc("\(m)") + tr(m % 100 == 0 ? " متر" : " مترًا", " m", " m", " m")
    }
    return (meters < 9950 ? hoursText(meters / 1000) : loc("\(Int((meters / 1000).rounded()))")) + tr(" كم", " km", " km", " km")
}

/// 8 دقائق، 55 دقيقة، 1 س 10 د
func minutesText(_ m: Int) -> String {
    guard Lang.now == .ar else {
        return m < 1 ? tr("", "less than 1\u{00A0}min", "weniger als 1\u{00A0}min", "meno di 1\u{00A0}min") : spanText(Double(m) * 60)
    }
    switch m {
    case ..<1: return "أقل من دقيقة"
    case 1: return "دقيقة"
    case 2: return "دقيقتين"
    case 3...10: return loc("\(m)") + " دقائق"
    default: return spanText(Double(m) * 60)
    }
}

private let dayReader: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = rome.timeZone
    return f
}()
func parseDay(_ s: String) -> Date? { dayReader.date(from: s) }

var todayWord: String { tr("اليوم", "today", "heute", "oggi") }
var tomorrowWord: String { tr("غدًا", "tomorrow", "morgen", "domani") }
var restWord: String { tr("راحة", "Day off", "Frei", "Riposo") }
var andWord: String { tr(" و ", " and ", " und ", " e ") }
var comma: String { tr("، ", ", ", ", ", ", ") }

/// اليوم، غدًا، أو اسم اليوم (كما يُكتب وسط الجملة)
func relativeDayName(_ d: Date, from now: Date = Date()) -> String {
    if rome.isDate(d, inSameDayAs: now) { return todayWord }
    if rome.isDate(d, inSameDayAs: rome.date(byAdding: .day, value: 1, to: now)!) { return tomorrowWord }
    return dayNames[rome.component(.weekday, from: d) - 1]
}

// العطل الرسمية في جنوب التيرول. العمل فيها يُدفع فوق الراتب
func isHoliday(_ d: Date) -> Bool {
    let c = rome.dateComponents([.year, .month, .day], from: d)
    let fixed: Set<Int> = [101, 106, 425, 501, 602, 815, 1004, 1101, 1208, 1225, 1226]
    if fixed.contains(c.month! * 100 + c.day!) { return true }
    // الفصح ويومه التالي، واثنين العنصرة بعده بخمسين يومًا
    let y = c.year!, a = y % 19, b = y / 100, k = y % 100
    let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
    let l = (32 + 2 * (b % 4) + 2 * (k / 4) - h - k % 4) % 7
    let m = (a + 11 * h + 22 * l) / 451
    let n = h + l - 7 * m + 114
    let easter = rome.date(from: DateComponents(year: y, month: n / 31, day: n % 31 + 1))!
    return [0, 1, 50].contains(rome.dateComponents([.day], from: easter, to: rome.startOfDay(for: d)).day ?? -1)
}
