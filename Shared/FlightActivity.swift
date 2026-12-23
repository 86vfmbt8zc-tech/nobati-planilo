import ActivityKit
import AppIntents
import Foundation

/// يوم السفر في الجزيرة التفاعلية وعلى شاشة القفل.
/// بطاقتان يبدأ بهما النظام في وقتهما ولو كان التطبيق مغلقًا: اليوم نفسه، ثم البوابة وما بعدها
struct FlightActivity: ActivityAttributes, Hashable {
    typealias ContentState = FlightState
    enum Stage: String, Codable, Hashable { case day, gate }
    var facts: FlightFacts
    var stage: Stage
    var starts: Date
}

/// موعد آخر يظهر وحده في يومه: قطار، أو دخول الفندق، أو موعد في وثيقة، أو آخر يوم في الصلاحية
struct NoteActivity: ActivityAttributes, Hashable {
    struct ContentState: Codable, Hashable { var title: String; var line: String; var goal: Date?; var word = "" }
    var doc: UUID
    var icon: String
    var starts: Date
    var place = ""                  // عنوان تفتحه الخرائط
}

/// القارئ وهو يعمل: تخرج من التطبيق فيكمل وحده، وتراه في الجزيرة
struct ReadActivity: ActivityAttributes, Hashable {
    struct ContentState: Codable, Hashable { var step = 0; var text = ""; var done = false; var failed = false }
    static let steps = 5
    var began: Date
}

/// زر التحديث داخل الجزيرة. يعمل في التطبيق نفسه، ولو كان مغلقًا
struct RefreshFlight: LiveActivityIntent {
    static let title: LocalizedStringResource = "حدّث الرحلة"
    static let isDiscoverable = false
    @MainActor static var run: (() async -> Void)?
    @MainActor func perform() async throws -> some IntentResult { await RefreshFlight.run?(); return .result() }
}
