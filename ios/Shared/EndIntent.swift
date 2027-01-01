import AppIntents
import Foundation

/// أزرار الجزيرة وشاشة القفل. تعمل داخل التطبيق ولو كان في الخلفية، بلا أن يفتح
struct EndIntent: LiveActivityIntent {
    /// ما زلت أعمل، انتهيت، احسبها، لم أكن أعمل
    enum What: String { case stay, done, yes, no }

    static var title: LocalizedStringResource { "وقت النهاية" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "الجواب") var what: String
    @Parameter(title: "بداية النوبة") var shift: Double

    init() {}
    init(_ w: What, _ start: Date) {
        what = w.rawValue
        shift = start.timeIntervalSince1970
    }

    func perform() async throws -> some IntentResult {
        #if MIQAT_APP
        #if DEBUG
        await Store.shared.note("tap \(what)")
        #endif
        if let w = What(rawValue: what) { await Overtime.shared.answer(w, Date(timeIntervalSince1970: shift)) }
        #if DEBUG
        await Store.shared.note("done \(what)")
        #endif
        #endif
        return .result()
    }
}
