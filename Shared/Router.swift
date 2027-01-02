import AppIntents
import SwiftUI

/// إلى أين يذهب التطبيق عندما يُفتح من خارجه (زر، تنبيه، بحث، ملف)
@MainActor
final class Router: ObservableObject {
    static let shared = Router()
    enum Target: Equatable { case passport, transit, net, doc(UUID), trip(UUID), add, file(URL), link(URL) }
    @Published var target: Target?
}

struct OpenPassportIntent: AppIntent {
    static let title: LocalizedStringResource = "افتح الجواز"
    static let description = IntentDescription("يفتح خزنة على جوازك مباشرة، ثم يطلب بصمة الوجه.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Router.shared.target = .passport
        return .result()
    }
}

/// لتطبيق «الاختصارات»: تقرّب بطاقة المواصلات من الهاتف فتنفتح خزنة عليها
struct OpenTransitIntent: AppIntent {
    static let title: LocalizedStringResource = "افتح بطاقة المواصلات"
    static let description = IntentDescription("يفتح خزنة على بطاقة المواصلات مباشرة.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Router.shared.target = .transit
        return .result()
    }
}
