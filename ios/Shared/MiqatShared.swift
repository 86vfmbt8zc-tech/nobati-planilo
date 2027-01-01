import ActivityKit
import SwiftUI

// حالة الجزيرة: العدّ التنازلي لأقرب نوبة
struct MiqatAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        var timeText: String   // مثل 5:00 - 10:15
        var earn: Int          // يورو بعد الضرائب
        var phase: String      // "before" أو "working" أو "alert"
        var style: Int = 0     // شكل الجزيرة: 0 كلاسيكي 1 حلقة 2 بسيط 3 مال
        var tomorrow: String = ""   // أوقات نوبة غدوة، أو فاضي إذا راحة
        var nextDay: String = ""    // يوم النوبة الجاية
        var next: String = ""       // أوقات النوبة الجاية
        var week: Int = 0           // مجموع الأسبوع بعد الضرائب
        var arab: Bool = phoneArabicDigits()   // الهاتف على الأرقام العربية الشرقية؟
        var shiftText: String? = nil   // وقت الرسائل (الطريق، تنبيه): أوقات النوبة الحقيقية باش الجزيرة ترجع ليها
        var noteUntil: Date? = nil     // بعد هذا الوقت الرسالة تنتهي وتظهر النوبة
        var asOf: Date? = nil          // آخر تجديد (يخلي كل تجديد مختلف)
        var mates: String? = nil       // من يعمل معك الآن
        var lang: String? = Lang.now.rawValue   // لغة التطبيق وقت الإرسال
        var stay: Bool? = nil          // بعد النهاية وأنت في الفندق: زر «ما زلت أعمل»
        var over: Bool? = nil          // تعمل بعد وقتك: العداد يصعد من النهاية، والمبلغ معه
        var ask: Bool? = nil           // رسالة فيها سؤال، وجوابها زران
        var note: String? = nil        // سطر صغير تحت السؤال
    }
    var name: String
}

// أرقام حسب إعداد الهاتف (غربية أو عربية شرقية) وتبقى من اليسار لليمين
func loc(_ s: String) -> String {
    guard Lang.now == .ar else { return s }
    let f = NumberFormatter()
    f.locale = Lang.phone
    f.numberStyle = .none
    var out = ""
    for ch in s {
        if let d = ch.wholeNumberValue, ch.isASCII, let t = f.string(from: NSNumber(value: d)) { out += t } else { out.append(ch) }
    }
    return out
}
// مدى زمني يبقى مرتبا: البداية يسار والنهاية يمين مهما كان شكل الأرقام
func ltr(_ s: String) -> String { "\u{2066}" + loc(s) + "\u{2069}" }

// 17:00 -> 5:00 ، 06:00 -> 6:00 ، 00:15 -> 12:15 (بدون صباحا أو مساء)
func twelveHour(_ hhmm: String) -> String {
    let p = hhmm.split(separator: ":")
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return hhmm }
    var h12 = h % 12
    if h12 == 0 { h12 = 12 }
    return "\(h12):" + (m < 10 ? "0\(m)" : "\(m)")
}


// هل الهاتف مضبوط على الأرقام العربية الشرقية؟ (يُحسب في التطبيق ويُرسل للجزيرة)
func phoneArabicDigits() -> Bool {
    guard Lang.now == .ar else { return false }
    let f = NumberFormatter()
    f.locale = Lang.phone
    f.numberStyle = .none
    return (f.string(from: NSNumber(value: 1)) ?? "1") != "1"
}
// تحويل الأرقام حسب الإعداد المرسل داخل الحالة (الجزيرة ما تعرف إعداد الهاتف لحالها)
func digits(_ s: String, arab: Bool) -> String {
    guard arab else { return s }
    let m: [Character: Character] = ["0": "٠", "1": "١", "2": "٢", "3": "٣", "4": "٤", "5": "٥", "6": "٦", "7": "٧", "8": "٨", "9": "٩"]
    return String(s.map { m[$0] ?? $0 })
}
func ltrd(_ s: String, arab: Bool) -> String { "\u{2066}" + digits(s, arab: arab) + "\u{2069}" }

/// المبلغ بعد وقتك: مبلغ النوبة كله، ويزيد مع كل دقيقة
func earnedOver(total: Int, end: Date, now: Date = Date()) -> Double {
    Double(total) + max(0, now.timeIntervalSince(end)) / 3600 * Pay.netPerHour
}

// المبلغ المكسوب لحد الآن، بالتناسب مع الوقت اللي تعدّى من النوبة
func earnedSoFar(total: Int, start: Date, end: Date, now: Date = Date()) -> Double {
    guard end > start else { return 0 }
    return Double(total) * min(1, max(0, now.timeIntervalSince(start) / end.timeIntervalSince(start)))
}
