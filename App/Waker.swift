import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
#endif

/// منبه السفر: من وقت انطلاقك نفسه. يتحرك وحده إذا تغيّر الطريق أو الموعد.
/// من iOS 26 هو منبه أبل الحقيقي: يرن ولو كان الهاتف صامتًا. وقبله تنبيه بصوت
@MainActor
final class Waker: ObservableObject {
    static let shared = Waker()
    /// قبل الانطلاق بكم دقيقة. فارغ: لا منبه
    @Published private(set) var before: Int? = UserDefaults.standard.object(forKey: "wake") as? Int
    @Published private(set) var at: Date? = UserDefaults.standard.object(forKey: "wake-at") as? Date
    @Published var refused = false

    static let choices = [0, 30, 60, 90, 120]
    private static let id = UUID(uuidString: "4B48415A-4E41-4000-8000-57414B455550")!
    private let ud = UserDefaults.standard

    static func name(_ m: Int) -> String {
        switch m {
        case 30: return L("قبله بنصف ساعة")
        case 60: return L("قبله بساعة")
        case 90: return L("قبله بساعة ونصف")
        case 120: return L("قبله بساعتين")
        default: return L("وقت الانطلاق")
        }
    }

    /// لمسة واحدة: يُضبط أو يُلغى
    func set(_ minutes: Int?, leave: Date?, _ u: Upcoming?) async {
        guard let minutes, let leave, let u else {
            before = nil
            at = nil
            ud.removeObject(forKey: "wake")
            ud.removeObject(forKey: "wake-at")
            ud.removeObject(forKey: "wake-for")
            drop()
            return
        }
        let t = leave.addingTimeInterval(-Double(minutes) * 60)
        guard t > Date().addingTimeInterval(30) else { return }
        var ok = Demo.on
        if !ok { ok = await ring(t, u) }
        guard ok else { refused = true; return }
        before = minutes
        at = t
        ud.set(minutes, forKey: "wake")
        ud.set(t, forKey: "wake-at")
        ud.set(u.key, forKey: "wake-for")
    }
    /// تغيّر وقت الانطلاق
    static func follow(_ leave: Date, _ u: Upcoming) async {
        let w = Waker.shared
        guard let m = w.before, w.ud.string(forKey: "wake-for") == u.key, w.at != leave.addingTimeInterval(-Double(m) * 60) else { return }
        await w.set(m, leave: leave, u)
    }
    /// حُذفت التذكرة أو مضت رحلتها: لا يبقى منبه لها
    static func check(_ u: Upcoming?) async {
        let w = Waker.shared
        guard w.before != nil, w.ud.string(forKey: "wake-for") != u?.key else { return }
        await w.set(nil, leave: nil, nil)
    }

    private func drop() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["wake"])
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { try? AlarmManager.shared.cancel(id: Self.id) }
        #endif
    }
    private func ring(_ t: Date, _ u: Upcoming) async -> Bool {
        drop()
        let name = u.rail.map { L("قطارك إلى %1$@ %2$@", $0.toCity, hourText($0.depart ?? t, nil)) } ?? L("رحلتك اليوم إلى %@", u.flight.toCity)
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), await alarm(t, name) { return true }
        #endif
        let c = UNUserNotificationCenter.current()
        guard (try? await c.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return false }
        let n = UNMutableNotificationContent()
        n.title = L("حان وقت الاستعداد")
        n.body = name
        n.sound = .default
        n.interruptionLevel = .timeSensitive
        n.userInfo = ["trip": u.doc.uuidString]
        return (try? await c.add(UNNotificationRequest(identifier: "wake", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(5, t.timeIntervalSinceNow), repeats: false)))) != nil
    }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private func alarm(_ t: Date, _ name: String) async -> Bool {
        let m = AlarmManager.shared
        if m.authorizationState == .notDetermined { _ = try? await m.requestAuthorization() }
        guard m.authorizationState == .authorized else { return false }
        let stop = AlarmButton(text: LocalizedStringResource(stringLiteral: L("إيقاف")), textColor: .white, systemImageName: "stop.circle")
        let show = AlarmPresentation(alert: AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: name), stopButton: stop))
        let a = AlarmAttributes<WakeNote>(presentation: show, metadata: WakeNote(), tintColor: Gold.ink)
        let c = AlarmManager.AlarmConfiguration<WakeNote>(countdownDuration: nil, schedule: .fixed(t), attributes: a, stopIntent: nil, secondaryIntent: nil, sound: .default)
        return (try? await m.schedule(id: Self.id, configuration: c)) != nil
    }
    #endif
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
nonisolated struct WakeNote: AlarmMetadata {}
#endif
