import Foundation

// MARK: الأرقام: شكلها يتبع إعداد الهاتف (123 أو ١٢٣)

private let arabicDigits: Bool = {
    let f = NumberFormatter()
    f.locale = .current
    return (f.string(from: 1) ?? "1") != "1"
}()
var phoneUsesArabicDigits: Bool { arabicDigits && Lingo.arabic }

func digits(_ s: String) -> String {
    guard phoneUsesArabicDigits else { return s }
    return String(s.map { c in
        guard let v = c.wholeNumberValue, c.isASCII else { return c }
        return Character(UnicodeScalar(0x0660 + UInt32(v))!)
    })
}
extension String {
    /// نص كُتبت أرقامه عربية، يتبع إعداد الهاتف
    var westernIfNeeded: String {
        phoneUsesArabicDigits ? self : String(map { c in c == "٫" ? "." : c.isASCII ? c : c.wholeNumberValue.map { Character(String($0)) } ?? c })
    }
}
func digits(_ n: Int) -> String { digits(String(n)) }
/// 10,000 بفاصلة الآلاف
func grouped(_ n: Int) -> String {
    let s = String(n), k = s.count > 4 ? s.count - 3 : 0
    return k == 0 ? digits(s) : digits(String(s.prefix(k))) + (phoneUsesArabicDigits ? "٬" : ",") + digits(String(s.dropFirst(k)))
}

/// رقم وثيقة أو هاتف: يبقى من اليسار إلى اليمين داخل النص العربي
func ltr(_ s: String) -> String { "\u{2066}" + s + "\u{2069}" }

let months = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
private let gregorian = Calendar(identifier: .gregorian)

/// تاريخ أو مدة بلغة غير العربية: النظام يعرف ترتيبها وجموعها
private func foreign(_ d: Date, _ parts: String, _ tz: TimeZone = .current) -> String {
    let f = DateFormatter()
    f.calendar = gregorian
    f.locale = Lingo.locale
    f.timeZone = tz
    f.setLocalizedDateFormatFromTemplate(parts)
    return f.string(from: d)
}
private func foreign(_ c: DateComponents, _ u: NSCalendar.Unit) -> String {
    let f = DateComponentsFormatter()
    var k = gregorian
    k.locale = Lingo.locale
    f.calendar = k
    f.unitsStyle = .full
    f.allowedUnits = u
    return f.string(from: c) ?? ""
}

func dateText(_ d: Date) -> String {
    guard Lingo.arabic else { return foreign(d, "dMMMMy") }
    let c = gregorian.dateComponents([.day, .month, .year], from: d)
    return digits(c.day ?? 1) + " " + months[(c.month ?? 1) - 1] + " " + digits(c.year ?? 2000)
}

/// 45 يومًا، 3 أشهر، سنتين
func spanText(days n: Int) -> String {
    guard Lingo.arabic else { return n < 60 ? foreign(DateComponents(day: n), .day) : n / 30 < 24 ? foreign(DateComponents(month: n / 30), .month) : foreign(DateComponents(year: n / 365), .year) }
    if n < 60 { return counted(n, one: "يوم واحد", two: "يومين", few: "أيام", many: "يومًا", hundred: "يوم") }
    let m = n / 30
    if m < 24 { return counted(m, one: "شهر", two: "شهرين", few: "أشهر", many: "شهرًا", hundred: "شهر") }
    return counted(n / 365, one: "سنة", two: "سنتين", few: "سنوات", many: "سنة", hundred: "سنة")
}
/// «days» وحدها، والرقم كبير بجانبها
func dayWordText(_ n: Int) -> String { foreign(DateComponents(day: n), .day).filter { $0.isLetter || $0 == " " }.trimmingCharacters(in: .whitespaces) }
func hoursText(_ n: Int) -> String { !Lingo.arabic ? foreign(DateComponents(hour: n), .hour) : counted(n, one: "ساعة", two: "ساعتين", few: "ساعات", many: "ساعة", hundred: "ساعة") }
/// بعد «بعد» و«قبل»: بعد دقيقتين، بعد 5 دقائق
func minutesText(_ n: Int) -> String { !Lingo.arabic ? foreign(DateComponents(minute: n), .minute) : counted(n, one: "دقيقة", two: "دقيقتين", few: "دقائق", many: "دقيقة", hundred: "دقيقة") }
/// «بطاقتان، 5 بطاقات» في العربية. وفي غيرها «Cards: 5»، فلكل لغة جمعها
func countText(_ n: Int, two: String, many: String, other: String) -> String { Lingo.arabic ? (n == 2 ? two.trimmingCharacters(in: .whitespaces) : digits(n) + many) : L(other, digits(n)) }
func pagesText(_ n: Int) -> String {
    guard Lingo.arabic else { return L("الصفحات: %@", digits(n)) }
    return counted(n, one: "صفحة واحدة", two: "صفحتان", few: "صفحات", many: "صفحة", hundred: "صفحة")
}
private func counted(_ n: Int, one: String, two: String, few: String, many: String, hundred: String) -> String {
    if n == 1 { return one }
    if n == 2 { return two }
    let r = n % 100
    return digits(n) + " " + ((3...10).contains(r) ? few : r >= 11 ? many : hundred)
}

// MARK: الوقت كما يُكتب في المطار

/// الساعة بتوقيت المطار نفسه، وبنظام الهاتف: 12 أو 24 ساعة
func clock(_ d: Date, _ tz: TimeZone?) -> (time: String, mark: String) {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = tz ?? .current
    let h = c.component(.hour, from: d), m = c.component(.minute, from: d)
    let half = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") ?? false
    let hour = half ? (h % 12 == 0 ? 12 : h % 12) : h
    return (digits(half ? "\(hour)" : String(format: "%02d", hour)) + ":" + digits(String(format: "%02d", m)), half ? (h < 12 ? L("ص") : L("م")) : "")
}
/// «الإثنين 11 يناير»
func dayText(_ d: Date, _ tz: TimeZone?) -> String {
    guard Lingo.arabic else { return foreign(d, "EEEEdMMMM", tz ?? .current) }
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "ar_TN@numbers=latn")
    f.timeZone = tz ?? .current
    var c = Calendar(identifier: .gregorian)
    c.timeZone = f.timeZone
    f.dateFormat = "EEEE"
    let p = c.dateComponents([.day, .month], from: d)
    return f.string(from: d) + " " + digits(p.day ?? 1) + " " + months[(p.month ?? 1) - 1]
}
func lengthText(_ a: Date, _ b: Date) -> String {
    let m = max(0, Int(b.timeIntervalSince(a) / 60))
    return digits("\(m / 60):" + String(format: "%02d", m % 60))
}

/// عنوان يُفتح في الخرائط
enum Maps {
    static func link(_ place: String) -> URL? {
        var c = URLComponents(string: "https://maps.apple.com/")!
        c.queryItems = [URLQueryItem(name: "daddr", value: place)]
        return c.url
    }
}
