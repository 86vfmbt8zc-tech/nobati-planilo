import Foundation

// حضورك الفعلي: متى دخلت الفندق ومتى خرجت، لكل نوبة. يبقى في الهاتف فقط
struct Stay: Codable, Hashable {
    var start: Date          // بداية النوبة في الجدول
    var end: Date
    var came: Date?
    var left: Date?

    /// ساعات الحضور، إذا سُجّل الدخول والخروج معًا
    var hours: Double? {
        guard let came, let left, left > came else { return nil }
        return left.timeIntervalSince(came) / 3600
    }
}

@MainActor
final class Stays: ObservableObject {
    static let shared = Stays()
    @Published private(set) var all: [Stay] = []
    private let key = "stays"

    init() {
        all = UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode([Stay].self, from: $0) } ?? []
    }

    func stay(for shift: Interval) -> Stay? { all.first { $0.start == shift.start } }

    func came(_ at: Date, for shift: Interval) {
        change(shift) { if $0.came == nil { $0.came = at } }
    }
    func left(_ at: Date?, for shift: Interval) {
        change(shift) { $0.left = at }
    }

    private func change(_ shift: Interval, _ edit: (inout Stay) -> Void) {
        var s = stay(for: shift) ?? Stay(start: shift.start, end: shift.planned)
        s.end = shift.planned
        edit(&s)
        let old = Date().addingTimeInterval(-120 * 86400)
        all = (all.filter { $0.start != shift.start && $0.start > old } + [s]).sorted { $0.start < $1.start }
        UserDefaults.standard.set(try? JSONEncoder().encode(all), forKey: key)
    }

    /// كم دقيقة تصل قبل النوبة عادة. حتى يتعلّم من أربع نوبات على الأقل يعتمد عشر دقائق
    var usualLead: Int {
        let leads = all.suffix(14).compactMap { s in s.came.map { s.start.timeIntervalSince($0) / 60 } }.filter { (0...45).contains($0) }.sorted()
        guard leads.count >= 4 else { return 10 }
        return Int(min(20, max(5, leads[leads.count / 2])).rounded())
    }

    #if DEBUG
    func load(sample: [Stay]) { all = sample }
    #endif
}
