import ActivityKit
import BackgroundTasks
import CryptoKit
import Foundation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
#endif

// شكل ملف النوبات اللي يكتبه البوت: data/shifts.json
struct RemoteDay: Codable {
    var date: String            // 2026-12-20
    var off: Bool?
    var times: [[String]]?      // [["17:00","22:15"]]
    var guestsMorning: Int?
    var guestsEvening: Int?
}
struct RemoteFile: Codable {
    var updated: String?
    var days: [RemoteDay]
}

struct Interval: Hashable {
    var start: Date
    var end: Date
    var text: String
    var hours: Double { end.timeIntervalSince(start) / 3600 }
}

struct DayPlan: Identifiable {
    var id: String { raw.date + "-\(date.timeIntervalSince1970)" }
    var raw: RemoteDay
    var date: Date
    var intervals: [Interval]
    var isOff: Bool { raw.off ?? false }
    var isRest: Bool { intervals.isEmpty }
}

let rome: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Rome")!
    return c
}()

struct TeamPerson: Codable { var name: String; var times: [[String]]; var mine: Bool? }
struct TeamDay: Codable { var date: String; var people: [TeamPerson] }
struct TeamFile: Codable { var v: Int; var updated: String?; var data: String }
struct TeamPayload: Codable { var days: [TeamDay] }

struct BotStatus: Codable {
    var ok: Bool
    var reason: String?
    var at: String?
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    static let refreshID = "com.dh4hr1.miqat.refresh"
    static let statusURL = "https://raw.githubusercontent.com/86vfmbt8zc-tech/nobati-planilo/main/data/status.json"
    static let secretsPage = "https://github.com/86vfmbt8zc-tech/nobati-planilo/settings/secrets/actions"
    // صافي الساعة بعد الضرائب حسب كشوف الراتب (تقدير ثابت، من غير إعداد)
    let netPerHour: Double = 7.8
    static let dataURL = "https://raw.githubusercontent.com/86vfmbt8zc-tech/nobati-planilo/main/data/shifts.json"

    @Published var days: [DayPlan] = []
    @Published var updated: String = ""
    @Published var loading = false
    @Published var status = ""
    @Published var alert: String? = nil
    @Published var team: [TeamDay] = []
    @Published var teamState = ""      // "" جاهز، "nokey" ما فما مفتاح، "badkey" مفتاح غلط، "empty" ما فما بيانات
    @AppStorage("teamKey") var teamKey: String = ""
    static let teamURL = "https://raw.githubusercontent.com/86vfmbt8zc-tech/nobati-planilo/main/data/team.enc"

    @AppStorage("hoursBalance") var hoursBalance: Double = -7.84
    @AppStorage("simpleMinutes") var simpleMinutes: Int = 60
    @AppStorage("strongMinutes") var strongMinutes: Int = 30
    @AppStorage("remindersOn") var remindersOn: Bool = true
    @AppStorage("islandStyle") var islandStyle: Int = 3   // 0-3 شكل ثابت، 4 يتغيّر كل يوم
    var styleToday: Int { 3 }

    func earn(_ hours: Double) -> Int { Int((hours * netPerHour).rounded()) }

    // MARK: التحميل
    func refresh() async {
        loading = true
        defer { loading = false }
        var data: Data?
        if let url = URL(string: Store.dataURL + "?t=\(Int(Date().timeIntervalSince1970))") {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 15
            data = try? await URLSession.shared.data(for: req).0
        }
        if let d = data, (try? JSONDecoder().decode(RemoteFile.self, from: d)) != nil {
            UserDefaults.standard.set(d, forKey: "cachedShifts")
            status = ""
        } else {
            data = UserDefaults.standard.data(forKey: "cachedShifts")
            status = data == nil ? "ما فيش بيانات بعد" : "بدون إنترنت، آخر نسخة محفوظة"
        }
        if let d = data, let file = try? JSONDecoder().decode(RemoteFile.self, from: d) {
            updated = file.updated ?? ""
            days = file.days.compactMap(Store.plan).sorted { $0.date < $1.date }
            await announceChanges()
        }
        await checkBot()
        await loadTeam()
        await schedule()
        startActivityIfNeeded()
        scheduleBackgroundRefresh()
    }

    // زملاء الشغل: ملف مشفّر ما يتفتح كان بالمفتاح اللي عندك
    func loadTeam() async {
        let key = teamKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.isEmpty { teamState = "nokey"; return }
        guard let url = URL(string: Store.teamURL + "?t=\(Int(Date().timeIntervalSince1970))") else { return }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        guard let (d, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let file = try? JSONDecoder().decode(TeamFile.self, from: d),
              let raw = Data(base64Encoded: file.data) else { teamState = "empty"; return }
        let k = SymmetricKey(data: SHA256.hash(data: Data(key.utf8)))
        guard let box = try? AES.GCM.SealedBox(combined: raw),
              let plain = try? AES.GCM.open(box, using: k),
              let payload = try? JSONDecoder().decode(TeamPayload.self, from: plain) else { teamState = "badkey"; return }
        team = payload.days
        teamState = ""
    }

    // هل البوت دخل Planilo؟ وإلا نبّه أمين
    func checkBot() async {
        var problem: String? = nil
        if let url = URL(string: Store.statusURL + "?t=\(Int(Date().timeIntervalSince1970))") {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 15
            if let d = try? await URLSession.shared.data(for: req).0,
               let st = try? JSONDecoder().decode(BotStatus.self, from: d), !st.ok {
                switch st.reason ?? "" {
                case "login", "session": problem = "Planilo طلب كلمة السر. حدّثها"
                case "secrets": problem = "ناقص سر في GitHub. حدّثه"
                default: problem = "البوت فشل اليوم. افتح التطبيق وتأكد"
                }
            }
        }
        if problem == nil, !updated.isEmpty {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let f2 = ISO8601DateFormatter()
            if let t = f.date(from: updated) ?? f2.date(from: updated), Date().timeIntervalSince(t) > 30 * 3600 {
                problem = "النوبات ما تحدّثتش من أكثر من يوم"
            }
        }
        alert = problem
        if let p = problem {
            let key = "alertSent"
            let stamp = rome.component(.day, from: Date())
            if UserDefaults.standard.integer(forKey: key) != stamp {
                UserDefaults.standard.set(stamp, forKey: key)
                await announce(p)
            }
        }
    }

    // تحديث يومي تلقائي: بعد البوت (5:30 و16:00 بتوقيت روما)
    func scheduleBackgroundRefresh() {
        let now = Date()
        var best: Date?
        for (h, m) in [(5, 50), (16, 10)] {
            var d = rome.date(bySettingHour: h, minute: m, second: 0, of: now)!
            if d <= now { d = rome.date(byAdding: .day, value: 1, to: d)! }
            if best == nil || d < best! { best = d }
        }
        let req = BGAppRefreshTaskRequest(identifier: Store.refreshID)
        req.earliestBeginDate = best
        try? BGTaskScheduler.shared.submit(req)
    }

    static func plan(_ r: RemoteDay) -> DayPlan? {
        let f = DateFormatter()
        f.calendar = rome
        f.timeZone = rome.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let day = f.date(from: r.date) else { return nil }
        var list: [Interval] = []
        for t in r.times ?? [] where t.count == 2 {
            guard let s = Store.time(t[0], on: day), var e = Store.time(t[1], on: day) else { continue }
            if e <= s { e = rome.date(byAdding: .day, value: 1, to: e)! }
            list.append(Interval(start: s, end: e, text: twelveHour(t[0]) + " - " + twelveHour(t[1])))
        }
        return DayPlan(raw: r, date: day, intervals: list)
    }

    static func time(_ hhmm: String, on day: Date) -> Date? {
        let p = hhmm.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
        return rome.date(bySettingHour: h, minute: m, second: 0, of: day)
    }

    // MARK: عرض
    var upcoming: [Interval] {
        days.flatMap { $0.intervals }.filter { $0.end > Date() }.sorted { $0.start < $1.start }
    }
    var nextShift: Interval? { upcoming.first }

    // اليوم فقط مساء -> «المساء» ، صباح ومساء -> بدون وسم ، صباح فقط -> «الصباح»
    func label(_ d: DayPlan) -> String? {
        let evening = d.intervals.filter { rome.component(.hour, from: $0.start) >= 14 }.count
        let morning = d.intervals.count - evening
        if evening > 0 && morning == 0 { return "المساء" }
        if morning > 0 && evening == 0 { return "الصباح" }
        return nil
    }

    // أسبوع رقم k من اليوم (0 = هذا الأسبوع، 1 = اللي بعده ...)
    func weekDays(_ k: Int = 0) -> [DayPlan] {
        let start = rome.startOfDay(for: Date())
        return (k * 7..<(k * 7 + 7)).map { i in
            let d = rome.date(byAdding: .day, value: i, to: start)!
            if let p = days.first(where: { rome.isDate($0.date, inSameDayAs: d) }) { return p }
            return DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: d, intervals: [])
        }
    }

    // MARK: التذكيرات
    func requestPermissions() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
    }

    func schedule() async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        await cancelAlarms()
        guard remindersOn else { return }
        await requestPermissions()
        var count = 0
        let cm = Commute.shared
        if cm.configured {
            // وضع الطريق: تنبيه التحضير ثم «اخرج الآن» محسوبين من مدة المشي الحقيقية
            var seen = Set<Int>()
            for iv in upcoming.prefix(8) {
                let day = rome.ordinality(of: .day, in: .era, for: iv.start) ?? 0
                if seen.contains(day) { continue }
                seen.insert(day)
                guard let p = await cm.plan(for: iv.start) else { continue }
                if p.prep > Date() {
                    let t = "حضّر ملابسك، تخرج بعد " + loc("\(p.prepMinutes)") + " دقايق"
                    if await scheduleAlarm(at: p.prep, text: iv.text, title: t) == false {
                        await add(center, id: "p\(count)", at: p.prep, title: t, body: ltr(iv.text), strong: true)
                    }
                }
                if p.leave > Date() {
                    let t = "اخرج الآن، المشي " + loc("\(p.walk)") + " دقيقة"
                    if await scheduleAlarm(at: p.leave, text: iv.text, title: t) == false {
                        await add(center, id: "l\(count)", at: p.leave, title: t, body: ltr(iv.text), strong: true)
                    }
                }
                count += 1
            }
            await cm.refreshNextLeave()
            return
        }
        for iv in upcoming.prefix(12) {
            let simple = iv.start.addingTimeInterval(-Double(simpleMinutes) * 60)
            if simple > Date(), !ActivityAuthorizationInfo().areActivitiesEnabled {
                await add(center, id: "s\(count)", at: simple,
                          title: "نوبتك بعد " + loc(duration(simpleMinutes)), body: ltr(iv.text), strong: false)
            }
            let strong = iv.start.addingTimeInterval(-Double(strongMinutes) * 60)
            if strong > Date() {
                let ok = await scheduleAlarm(at: strong, text: iv.text)
                if !ok {
                    await add(center, id: "x\(count)", at: strong,
                              title: "انتبه: نوبتك بعد " + loc(duration(strongMinutes)), body: ltr(iv.text), strong: true)
                }
            }
            count += 1
        }
    }

    func duration(_ minutes: Int) -> String {
        if minutes == 60 { return "ساعة" }
        if minutes == 30 { return "نصف ساعة" }
        if minutes % 60 == 0 { return "\(minutes / 60) ساعات" }
        return "\(minutes) دقيقة"
    }

    private func add(_ c: UNUserNotificationCenter, id: String, at date: Date,
                     title: String, body: String, strong: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = strong ? .default : .default
        content.interruptionLevel = strong ? .timeSensitive : .active
        let comps = rome.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        try? await c.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // تنبيه قوي (يظهر في الجزيرة) على iOS 26
    private func scheduleAlarm(at date: Date, text: String, title custom: String? = nil) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let mgr = AlarmManager.shared
            guard let state = try? await mgr.requestAuthorization(), state == .authorized else { return false }
            let title = custom ?? ("نوبتك بعد " + loc(duration(strongMinutes)) + " • " + ltr(text))
            let alert = AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: title),
                stopButton: AlarmButton(text: "تمام", textColor: .white, systemImageName: "checkmark")
            )
            let attrs = AlarmAttributes<MiqatAlarmData>(presentation: AlarmPresentation(alert: alert), tintColor: .green)
            let cfg = AlarmManager.AlarmConfiguration.alarm(schedule: .fixed(date), attributes: attrs)
            return (try? await mgr.schedule(id: UUID(), configuration: cfg)) != nil
        }
        #endif
        return false
    }

    private func cancelAlarms() async {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            for a in (try? AlarmManager.shared.alarms) ?? [] { try? AlarmManager.shared.cancel(id: a.id) }
        }
        #endif
    }

    // تجربة فورية: إشعار بعد 5 ثواني وتنبيه قوي بعد 20 ثانية وجزيرة
    func testNow() async {
        await requestPermissions()
        let c = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "تجربة ميقات"
        content.body = "هكا يوصلك التذكير قبل النوبة"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let t = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        if !ActivityAuthorizationInfo().areActivitiesEnabled {
            try? await c.add(UNNotificationRequest(identifier: "test", content: content, trigger: t))
        } else {
            Task { try? await Task.sleep(nanoseconds: 4_000_000_000); await announce("تجربة: هكا يوصلك التنبيه في الجزيرة") }
        }
        _ = await scheduleAlarm(at: Date().addingTimeInterval(20), text: "تجربة")
        startActivityIfNeeded(force: true)
    }

    // MARK: الجزيرة (تبدأ كي تفتح التطبيق)
    func startActivityIfNeeded(force: Bool = false, skipAlert: Bool = false) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if !skipAlert, let a = alert {
            let now = Date()
            let st = MiqatAttributes.ContentState(start: now, end: now.addingTimeInterval(3600), timeText: a, earn: 0, phase: "alert", style: 0)
            Task {
                for x in Activity<MiqatAttributes>.activities { await x.end(nil, dismissalPolicy: .immediate) }
                _ = try? Activity.request(attributes: MiqatAttributes(name: "ميقات"),
                                          content: ActivityContent(state: st, staleDate: now.addingTimeInterval(6 * 3600)))
            }
            return
        }
        let target: Interval
        if let n = nextShift, n.start.timeIntervalSinceNow < 24 * 3600 {
            target = n
        } else if force {
            let s = Date().addingTimeInterval(90 * 60)
            target = Interval(start: s, end: s.addingTimeInterval(5 * 3600), text: "5:00 - 10:15")
        } else {
            // ما فيش نوبة قريبة: نقفل الجزيرة القديمة (بعد ٣ ساعات من نهاية النوبة نخلّيها تظهر «ربحت»)
            Task {
                for a in Activity<MiqatAttributes>.activities {
                    let c = a.content.state
                    if c.phase == "alert" || Date().timeIntervalSince(c.end) > 3 * 3600 {
                        await a.end(nil, dismissalPolicy: .immediate)
                    }
                }
            }
            return
        }
        let phase = target.start <= Date() ? "working" : "before"
        // معلومات «بعد النوبة»: غدوة، النوبة الجاية، مجموع الأسبوع
        let endDay = rome.startOfDay(for: target.end)
        let tmr = rome.date(byAdding: .day, value: 1, to: endDay)!
        let tomorrow = days.first(where: { rome.isDate($0.date, inSameDayAs: tmr) })?.intervals.map { $0.text }.joined(separator: " و ") ?? ""
        var nextDay = "", nextText = ""
        if let n = upcoming.first(where: { $0.start >= target.end }) {
            nextText = n.text
            nextDay = rome.isDate(n.start, inSameDayAs: tmr) ? "غدوة" : dayNames[rome.component(.weekday, from: n.start) - 1]
        }
        let weekSum = weekDays(0).reduce(0) { $0 + earn($1.intervals.reduce(0) { $0 + $1.hours }) }
        let state = MiqatAttributes.ContentState(
            start: target.start, end: target.end, timeText: target.text,
            earn: earn(target.hours), phase: phase, style: styleToday,
            tomorrow: tomorrow, nextDay: nextDay, next: nextText, week: weekSum)
        // الجزيرة تتجدّد وحدها عند أقرب عتبة: ٣ ساعات، ساعتين، البداية، النهاية
        var marks = [target.start.addingTimeInterval(-3 * 3600), target.start.addingTimeInterval(-2 * 3600), target.start,
                     target.end.addingTimeInterval(-3 * 3600), target.end.addingTimeInterval(-2 * 3600), target.end]
        // أثناء النوبة: تجديد كل ربع ساعة باش المبلغ يتحدّث
        var q = target.start.addingTimeInterval(900)
        while q < target.end { marks.append(q); q = q.addingTimeInterval(900) }
        let stale = marks.filter { $0 > Date().addingTimeInterval(5) }.min() ?? target.end
        let content = ActivityContent(state: state, staleDate: stale)
        Task {
            for a in Activity<MiqatAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            _ = try? Activity.request(attributes: MiqatAttributes(name: "ميقات"), content: content)
        }
    }

    // تنبيه يفتح الجزيرة كبيرة ثم تصغر لحالها. إشعار عادي فقط إذا الجزيرة غير متاحة
    func announce(_ text: String, kind: Int = 0, until: Date? = nil) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            let c = UNMutableNotificationContent()
            c.title = "ميقات"; c.body = text; c.sound = .default
            c.interruptionLevel = .timeSensitive
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
                identifier: "ann" + UUID().uuidString, content: c,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)))
            return
        }
        let now = Date()
        let st = MiqatAttributes.ContentState(start: until ?? now, end: now.addingTimeInterval(3600), timeText: text, earn: 0, phase: "alert", style: kind)
        let content = ActivityContent(state: st, staleDate: now.addingTimeInterval(3600))
        let cfg = AlertConfiguration(title: "ميقات", body: LocalizedStringResource(stringLiteral: text), sound: .default)
        if let a = Activity<MiqatAttributes>.activities.first {
            await a.update(content, alertConfiguration: cfg)
        } else {
            _ = try? Activity.request(attributes: MiqatAttributes(name: "ميقات"), content: content)
        }
        // ترجع للشكل العادي بعد ثواني
        try? await Task.sleep(nanoseconds: 9_000_000_000)
        startActivityIfNeeded(force: false, skipAlert: true)
    }

    // إذا تغيّرت نوباتك في الأيام الجاية، الجزيرة تفتح وتقول
    func announceChanges() async {
        let start = rome.startOfDay(for: Date())
        var byDate: [String: String] = [:]
        for i in 0..<7 {
            let d = rome.date(byAdding: .day, value: i, to: start)!
            byDate[String(Int(d.timeIntervalSince1970))] = days.first(where: { rome.isDate($0.date, inSameDayAs: d) })?.intervals.map { $0.text }.joined(separator: ",") ?? ""
        }
        let key = "shiftSig"
        let old = UserDefaults.standard.dictionary(forKey: key) as? [String: String]
        UserDefaults.standard.set(byDate, forKey: key)
        guard let old else { return }
        for i in 0..<7 {
            let d = rome.date(byAdding: .day, value: i, to: start)!
            let k = String(Int(d.timeIntervalSince1970))
            guard let o = old[k], let n = byDate[k], o != n else { continue }
            let when = i == 0 ? "اليوم" : i == 1 ? "غدوة" : dayNames[rome.component(.weekday, from: d) - 1]
            let what = n.isEmpty ? "راحة" : ltr(n.replacingOccurrences(of: ",", with: "  "))
            await announce("تغيّرت نوبتك \(when): \(what)")
            return
        }
    }

    // حالة الطريق: تبقى ظاهرة في الجزيرة طول المشي، وتنبّه بصوت فقط لما تتغيّر الحالة
    func commuteStatus(_ text: String, kind: Int, until: Date, alert: Bool) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            if alert { await announce(text) }
            return
        }
        let now = Date()
        let st = MiqatAttributes.ContentState(start: until, end: until, timeText: text, earn: 0, phase: "alert", style: kind)
        let content = ActivityContent(state: st, staleDate: now.addingTimeInterval(600))
        if let a = Activity<MiqatAttributes>.activities.first {
            if alert {
                await a.update(content, alertConfiguration: AlertConfiguration(title: "ميقات", body: LocalizedStringResource(stringLiteral: text), sound: .default))
            } else {
                await a.update(content)
            }
        } else {
            _ = try? Activity.request(attributes: MiqatAttributes(name: "ميقات"), content: content)
        }
    }

    // نبضة كل دقيقة والتطبيق شغّال: تقفل حالة الطريق وقت تبدأ النوبة وتجدّد المبلغ
    func heartbeat() {
        if Commute.shared.commuting, let n = nextShift, n.start <= Date() {
            Commute.shared.finish()
            return
        }
        if let a = Activity<MiqatAttributes>.activities.first {
            let c = a.content.state
            if c.phase != "alert", Date() >= c.start, Date() < c.end {
                startActivityIfNeeded(force: false, skipAlert: true)
            }
        }
    }

    func stopActivity() {
        Task { for a in Activity<MiqatAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct MiqatAlarmData: AlarmMetadata {}
#endif
