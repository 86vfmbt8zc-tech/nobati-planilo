import ActivityKit
import SwiftUI

// حالة الجزيرة: العدّ التنازلي لأقرب نوبة
struct MiqatAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        var timeText: String   // مثل 5:00 - 10:15
        var earn: Int          // يورو بعد الضرائب
        var phase: String      // "before" أو "working"
    }
    var name: String
}

enum MiqatColor {
    static let deep = Color(red: 0.06, green: 0.42, blue: 0.22)
    static let green = Color(red: 0.13, green: 0.64, blue: 0.36)
    static let mint = Color(red: 0.81, green: 0.94, blue: 0.85)
    static let ink = Color(red: 0.06, green: 0.19, blue: 0.12)
}

// 17:00 -> 5:00 ، 06:00 -> 6:00 ، 00:15 -> 12:15 (بدون صباحا أو مساء)
func twelveHour(_ hhmm: String) -> String {
    let p = hhmm.split(separator: ":")
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return hhmm }
    var h12 = h % 12
    if h12 == 0 { h12 = 12 }
    return "\(h12):" + (m < 10 ? "0\(m)" : "\(m)")
}
