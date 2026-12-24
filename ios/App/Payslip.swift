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
