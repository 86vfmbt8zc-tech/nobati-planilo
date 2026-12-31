import Foundation

// كشف الراتب: الأرقام التي يقرؤها البوت من كل كشف جديد
struct Payslip: Codable, Identifiable {
    struct Leave: Codable { var ferie: Double?; var permessi: Double?; var rol: Double? }
    struct Extra: Codable { var hours: Double; var rate: Double; var amount: Double }

    var month: String        // 2026-11
    var net: Double
    var hours: Double
    var days: Double
    var balance: Double?     // سالب: عليك للفندق
    var leave: Leave
    var holiday: Extra?
    var sunday: Extra?
    var daily: [Double]      // ساعات كل يوم من الشهر، فارغة إذا لم تطابق المجموع

    var id: String { month }
    var date: Date? { parseDay(month + "-01") }
    var leaveHours: Double { [leave.ferie, leave.permessi, leave.rol].compactMap { $0 }.reduce(0, +) }

    /// يوم العمل في العقد: 40 ساعة على ستة أيام
    static let contractDay = 6.67

    func hours(on d: Date) -> Double? {
        let i = rome.component(.day, from: d) - 1
        return daily.indices.contains(i) && date.map { rome.isDate($0, equalTo: d, toGranularity: .month) } == true ? daily[i] : nil
    }

    #if DEBUG
    // أرقام مخترعة: صور المحاكي تُنشر للعموم
    static func samples() -> [Payslip] {
        let f = DateFormatter()
        f.calendar = rome; f.timeZone = rome.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM"
        var list: [Payslip] = []
        for back in [3, 2, 1] {
            let m: Date = rome.date(byAdding: .month, value: -back, to: Date())!
            let n: Int = rome.range(of: .day, in: .month, for: m)!.count
            var daily: [Double] = []
            for d in 0..<n { daily.append(d % 7 == 5 ? 0 : 6 + Double(d % 4) * 0.5) }
            let total: Double = daily.reduce(0, +)
            let worked = Double(daily.filter { $0 > 0 }.count)
            let slip = Payslip(month: f.string(from: m), net: 1500 + Double(back) * 25, hours: total, days: worked,
                               balance: Double(back) * 4 - 12.5, leave: Leave(ferie: 20, permessi: 12, rol: 8),
                               holiday: Extra(hours: 6.67, rate: 10, amount: 66.7), sunday: Extra(hours: 20, rate: 0.8, amount: 16), daily: daily)
            list.append(slip)
        }
        return list
    }
    #endif
}
struct PayFile: Codable { var slips: [Payslip] }
