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

    static func log(_ s: String) {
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

    private static func mark(_ n: String) { try? "1".write(toFile: "/tmp/alarm-" + n, atomically: true, encoding: .utf8) }
    private static func marked(_ n: String) -> Bool { FileManager.default.fileExists(atPath: "/tmp/alarm-" + n) }

    static func run() async {
        Store.shared.startDoneDemo("working")
        keepAwake.allowsBackgroundLocationUpdates = true
        keepAwake.pausesLocationUpdatesAutomatically = false
        keepAwake.startUpdatingLocation()
        let auth = try? await AlarmManager.shared.requestAuthorization()
        log("auth \(auth.map { "\($0)" } ?? "failed")")
        await wait(50)
        func ringNow(_ n: String) async -> UUID {
            let id = UUID()
            await ring(id, in: 8)
            for _ in 0..<60 where state(id) != "alerting" { await wait(0.4) }
            log("\(n): RINGING")
            return id
        }
        func countdown() async -> UUID {
            let id = UUID()
            do { _ = try await AlarmManager.shared.schedule(id: id, configuration: .timer(duration: 600, attributes: attrs(countdown: true))) } catch { log("  timer: \(error)") }
            return id
        }
        // المنبّه يُغلق بزرّه فيبقى شكل فارغ. أي طريقة صامتة تزيله؟
        for n in ["tomorrow", "countcancel", "countstop", "update", "ringstop"] {
            let id = await ringNow(n)
            await wait(3)
            mark("ring-" + n)
            for _ in 0..<60 where !marked("did-" + n) { await wait(0.5) }
            await wait(9)
            log("\(n): closed, \(state(id))")
            switch n {
            case "tomorrow": await ring(id, in: 86400); await wait(1); try? AlarmManager.shared.cancel(id: id)
            case "countcancel": let c = await countdown(); await wait(1); try? AlarmManager.shared.cancel(id: c)
            case "countstop": let c = await countdown(); await wait(1); try? AlarmManager.shared.stop(id: c)
            case "update": Store.shared.startActivityIfNeeded(skipAlert: true)
            default: let c = UUID(); await ring(c, in: 1); for _ in 0..<60 where state(c) != "alerting" { await wait(0.1) }; try? AlarmManager.shared.stop(id: c)
            }
            log("\(n): tried")
            mark("tried-" + n)
            await wait(10)
            let c = await ringNow("  cleaner")
            await wait(1)
            try? AlarmManager.shared.stop(id: c)
            await wait(6)
        }
        mark("lock")
        await wait(4)
        _ = await ringNow("locked")
        await wait(3)
        mark("ring-locked")
        await wait(40)
        log("DONE")
    }
}
#endif
