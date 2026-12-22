import SwiftUI
import UIKit

// ألوان خزنة: أزرق ملكي وذهبي. كل ما عدا ذلك ألوان النظام، فتتبع الوضع الفاتح والداكن
enum Ink {
    static let royal = Color(red: 0.075, green: 0.125, blue: 0.45)
    static let gilt = Color(red: 0.89, green: 0.79, blue: 0.54)
    static let paper = Color(red: 0.96, green: 0.94, blue: 0.89)
    static let pen = Color(red: 0.09, green: 0.12, blue: 0.30)
}

extension Font {
    /// خط العناوين على الأغلفة فقط. النصوص الأخرى بخط النظام
    static func kufi(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        .custom("KhaznaKufi-SemiBold", size: size, relativeTo: style)
    }
}

// MARK: الأرقام: شكلها يتبع إعداد الهاتف (123 أو ١٢٣)

let phoneUsesArabicDigits: Bool = {
    let f = NumberFormatter()
    f.locale = .current
    return (f.string(from: 1) ?? "1") != "1"
}()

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

/// رقم وثيقة أو هاتف: يبقى من اليسار إلى اليمين داخل النص العربي
func ltr(_ s: String) -> String { "\u{2066}" + s + "\u{2069}" }

private let months = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
private let gregorian = Calendar(identifier: .gregorian)

func dateText(_ d: Date) -> String {
    let c = gregorian.dateComponents([.day, .month, .year], from: d)
    return digits(c.day ?? 1) + " " + months[(c.month ?? 1) - 1] + " " + digits(c.year ?? 2000)
}

/// 45 يومًا، 3 أشهر، سنتين
func spanText(days n: Int) -> String {
    if n < 60 { return counted(n, one: "يوم واحد", two: "يومين", few: "أيام", many: "يومًا", hundred: "يوم") }
    let m = n / 30
    if m < 24 { return counted(m, one: "شهر", two: "شهرين", few: "أشهر", many: "شهرًا", hundred: "شهر") }
    return counted(n / 365, one: "سنة", two: "سنتين", few: "سنوات", many: "سنة", hundred: "سنة")
}
func pagesText(_ n: Int) -> String {
    counted(n, one: "صفحة واحدة", two: "صفحتان", few: "صفحات", many: "صفحة", hundred: "صفحة")
}
private func counted(_ n: Int, one: String, two: String, few: String, many: String, hundred: String) -> String {
    if n == 1 { return one }
    if n == 2 { return two }
    let r = n % 100
    return digits(n) + " " + ((3...10).contains(r) ? few : r >= 11 ? many : hundred)
}

func haptic(_ t: UINotificationFeedbackGenerator.FeedbackType) { UINotificationFeedbackGenerator().notificationOccurred(t) }
func tap(_ s: UIImpactFeedbackGenerator.FeedbackStyle = .medium) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
