#if DEBUG && canImport(AlarmKit)
import ActivityKit
import AlarmKit
import CoreLocation
import SwiftUI

/// تجربة في المحاكي: منبّه يرنّ والهاتف مفتوح ثم يُسحب من الجزيرة. ماذا يبقى بعده، وماذا يزيله؟
@available(iOS 26.0, *)
@MainActor
enum AlarmLab {
    static let on = ProcessInfo.processInfo.arguments.contains("-alarmLab")
    private static let keepAwake = CLLocationManager()
    private static var out = ""

    private static func log(_ s: String) {
        let mine = Activity<MiqatAttributes>.activities.map { "\($0.activityState)" }.joined(separator: ",")
        let ring = Activity<AlarmAttributes<MiqatAlarmData>>.activities.map { "\($0.activityState)" }.joined(separator: ",")
        let list = ((try? AlarmManager.shared.alarms) ?? []).map { "\($0.id.uuidString.prefix(4)):\($0.state)" }.joined(separator: ",")
        out += String(format: "%.2f ", Date().timeIntervalSince1970) + s + " | miqat [\(mine)] alarm-activities [\(ring)] alarms [\(list)]\n"
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("away.log")
        try? out.write(to: url, atomically: true, encoding: .utf8)
    }
    private static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private static func attrs(countdown: Bool = false) -> AlarmAttributes<MiqatAlarmData> {
        let alert = AlarmPresentation.Alert(title: "اخرج الآن، الطريق 8 دقائق", stopButton: AlarmButton(text: "تمام", textColor: .white, systemImageName: "checkmark"))
        let p = countdown ? AlarmPresentation(alert: alert, countdown: AlarmPresentation.Countdown(title: "تجربة")) : AlarmPresentation(alert: alert)
        return AlarmAttributes<MiqatAlarmData>(presentation: p, tintColor: .green)
    }
    private static func ring(_ id: UUID, in s: Double) async {
        let cfg = AlarmManager.AlarmConfiguration.alarm(schedule: .fixed(Date().addingTimeInterval(s)), attributes: attrs(), stopIntent: AwakeIntent())
        do { _ = try await AlarmManager.shared.schedule(id: id, configuration: cfg) } catch { log("schedule failed \(error)") }
    }
    private static func state(_ id: UUID) -> String {
        ((try? AlarmManager.shared.alarms) ?? []).first { $0.id == id }.map { "\($0.state)" } ?? "gone"
    }

    static func run() async {
        Store.shared.startDoneDemo("working")
        keepAwake.allowsBackgroundLocationUpdates = true
        keepAwake.pausesLocationUpdatesAutomatically = false
        keepAwake.startUpdatingLocation()
        let auth = try? await AlarmManager.shared.requestAuthorization()
        log("auth \(auth.map { "\($0)" } ?? "failed")")
        let id = UUID()
        await ring(id, in: 60)
        log("scheduled in 60 s")
        for _ in 0..<150 where state(id) != "alerting" { await wait(1) }
        log("RINGING")
        try? "1".write(toFile: "/tmp/alarm-ringing", atomically: true, encoding: .utf8)
        for _ in 0..<80 where state(id) == "alerting" { await wait(0.5) }
        log("alarm no longer alerting")
        await wait(45)
        log("TRY 1 stop + cancel same id")
        do { try AlarmManager.shared.stop(id: id) } catch { log("  stop: \(error)") }
        do { try AlarmManager.shared.cancel(id: id) } catch { log("  cancel: \(error)") }
        await wait(15)
        log("TRY 2 end alarm activities")
        for a in Activity<AlarmAttributes<MiqatAlarmData>>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        await wait(15)
        log("TRY 3 same id tomorrow, then cancel")
        await ring(id, in: 86400)
        await wait(2)
        try? AlarmManager.shared.cancel(id: id)
        await wait(15)
        log("TRY 4 countdown, then cancel")
        let c = UUID()
        do { _ = try await AlarmManager.shared.schedule(id: c, configuration: .timer(duration: 60, attributes: attrs(countdown: true))) } catch { log("  timer: \(error)") }
        await wait(6)
        try? AlarmManager.shared.cancel(id: c)
        await wait(15)
        log("TRY 5 a second alarm, stopped by the app after 2 s")
        let d = UUID()
        await ring(d, in: 6)
        for _ in 0..<40 where state(d) != "alerting" { await wait(0.5) }
        log("  second one: \(state(d))")
        await wait(2)
        do { try AlarmManager.shared.stop(id: d) } catch { log("  stop: \(error)") }
        await wait(20)
        log("DONE")
    }
}
#endif
