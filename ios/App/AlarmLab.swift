#if DEBUG && canImport(AlarmKit)
import ActivityKit
import AlarmKit
import CoreLocation
import SwiftUI

/// تجربة في المحاكي: التنبيه وقت الموعد والتطبيق مستيقظ ثم نائم، ومنبّه الاستيقاظ إذا سُحب من الجزيرة
@available(iOS 26.0, *)
@MainActor
enum AlarmLab {
    static let kind = UserDefaults.standard.string(forKey: "alarmLab") ?? ""
    static var on: Bool { !kind.isEmpty }
    private static let keepAwake = CLLocationManager()

    static func log(_ s: String) {
        let mine = Activity<MiqatAttributes>.activities.map { "\($0.activityState)" }.joined(separator: ",")
        let list = ((try? AlarmManager.shared.alarms) ?? []).map { "\($0.state)" }.joined(separator: ",")
        let line = String(format: "%.2f ", Date().timeIntervalSince1970) + kind + ": " + s + " | miqat [\(mine)] system alarms [\(list)]\n"
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("away.log")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (old + line).write(to: url, atomically: true, encoding: .utf8)
    }
    static func mark(_ n: String) { try? "1".write(toFile: "/tmp/alarm-" + n, atomically: true, encoding: .utf8) }
    private static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

    static func run() async {
        let store = Store.shared
        if kind != "asleep" {
            keepAwake.allowsBackgroundLocationUpdates = true
            keepAwake.pausesLocationUpdatesAutomatically = false
            keepAwake.startUpdatingLocation()
        }
        if kind == "wake" {
            store.startDoneDemo("working")
            _ = try? await AlarmManager.shared.requestAuthorization()
            let alert = AlarmPresentation.Alert(title: "صباح الخير، نوبتك 6:00", stopButton: AlarmButton(text: "استيقظت", textColor: .white, systemImageName: "checkmark"))
            let cfg = AlarmManager.AlarmConfiguration.alarm(schedule: .fixed(Date().addingTimeInterval(40)),
                                                            attributes: AlarmAttributes<MiqatAlarmData>(presentation: AlarmPresentation(alert: alert), tintColor: .green), stopIntent: AwakeIntent())
            _ = try? await AlarmManager.shared.schedule(id: UUID(), configuration: cfg)
            for _ in 0..<200 where !((try? AlarmManager.shared.alarms) ?? []).contains(where: { $0.state == .alerting }) { await wait(0.5) }
            log("ringing"); mark("ring-wake")
            for _ in 0..<12 { await wait(5); log("later") }
            return
        }
        // نوبة يحين تنبيهها بعد دقيقتين، عبر الجدولة الحقيقية كلها
        store.strongMinutes = 30
        let lead: Double = 30 * 60 + (kind == "asleep" ? 75 : 110)
        store.setDemo(start: Date().addingTimeInterval(lead), hours: 4)
        store.startActivityIfNeeded(skipAlert: true)
        await store.schedule()
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
        log("scheduled, alert at \(Int(Date().timeIntervalSince1970 + lead - 30 * 60)), notifications \(pending)")
        try? "\(Int(Date().timeIntervalSince1970 + lead - 30 * 60))".write(toFile: "/tmp/alarm-at-" + kind, atomically: true, encoding: .utf8)
        for _ in 0..<40 {
            await wait(5)
            let left = await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
            let shown = await UNUserNotificationCenter.current().deliveredNotifications().map(\.request.identifier)
            log("pending \(left) delivered \(shown)")
        }
    }
}
#endif
