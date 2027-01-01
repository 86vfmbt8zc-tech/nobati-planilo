import Foundation

// متى انتهيت فعلًا، إذا لم تكن النهاية كما في الجدول. الجدول يبقى كما كتبه الفندق، والساعات والمال يتبعان وقتك أنت

struct RealEnd: Codable, Hashable {
    var start: Date              // بداية النوبة في الجدول
    var end: Date
    var open = false             // ما زلت تعمل، والنهاية تتقدم مع الساعة
    var seen: Date?              // آخر لحظة تأكدنا فيها أنك في الفندق
}

enum Ends {
    static let key = "realEnds"
    /// في التطبيق وحده. والأداة عملية أخرى: تقرأ نسختها من سلسلة المفاتيح
    private(set) static var all = unpack(UserDefaults.standard.data(forKey: key))
    static var shared: [RealEnd] { unpack(KeyBox.read(.ends).map { Data($0.utf8) }) }

    static func unpack(_ d: Data?) -> [RealEnd] { d.flatMap { try? JSONDecoder().decode([RealEnd].self, from: $0) } ?? [] }

    /// نهاية النوبة التي تبدأ هنا. وقد يقدّم الفندق البداية أو يؤخرها قليلًا بعد أن عملت
    static func of(_ start: Date, in list: [RealEnd] = all) -> RealEnd? {
        list.filter { abs($0.start.timeIntervalSince(start)) < 3600 }.min { abs($0.start.timeIntervalSince(start)) < abs($1.start.timeIntervalSince(start)) }
    }
    static func put(_ e: RealEnd) {
        drop(e.start)
        all.append(e)
    }
    static func drop(_ start: Date) {
        guard let k = of(start)?.start else { return }
        all.removeAll { $0.start == k }
    }
}
