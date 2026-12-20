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
    }
    var name: String
}

enum MiqatColor {
    static let deep = Color(red: 0.06, green: 0.42, blue: 0.22)
    static let green = Color(red: 0.19, green: 0.82, blue: 0.40)
    static let mint = Color(red: 0.72, green: 0.96, blue: 0.78)
    static let ink = Color.black
}

// أرقام حسب إعداد الهاتف (غربية أو عربية شرقية) وتبقى من اليسار لليمين
func loc(_ s: String) -> String {
    let f = NumberFormatter()
    f.locale = Locale.current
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
