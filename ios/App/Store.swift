import ActivityKit
import BackgroundTasks
import CryptoKit
import Foundation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
#endif

// شكل النوبات بعد فك التشفير (data/shifts.enc)، وهي نفسها النسخة المحفوظة في الهاتف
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
struct TeamPayload: Codable { var days: [TeamDay] }

// غلاف الملفات المشفّرة (النوبات والفريق): data = base64( iv 12 ++ النص المشفّر ++ tag 16 )
struct SealedFile: Codable {
    var v: Int
    var updated: String?
    var data: String

    func open(_ passphrase: String) -> Data? {
        let key = SymmetricKey(data: SHA256.hash(data: Data(passphrase.utf8)))
        guard let raw = Data(base64Encoded: data), let box = try? AES.GCM.SealedBox(combined: raw) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }
}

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
    static let dataURL = "https://raw.githubusercontent.com/86vfmbt8zc-tech/nobati-planilo/main/data/shifts.enc"

    @Published var days: [DayPlan] = []
    @Published var updated: String = ""
    @Published var loading = false
    @Published var status = ""
    @Published var alert: String? = nil
    @Published var team: [TeamDay] = []
    @Published var teamState = ""      // "" جاهز، "nokey" ما فما مفتاح، "badkey" مفتاح غلط، "empty" ما فما بيانات
    @Published var shiftsState = ""    // "" جاهز، "nokey" ما فما مفتاح، "badkey" مفتاح غلط
    @AppStorage("teamKey") var teamKey: String = ""
    private var passphrase: String { teamKey.trimmingCharacters(in: .whitespacesAndNewlines) }
    static let teamURL = "https://raw.githubusercontent.com/86vfmbt8zc-tech/nobati-planilo/main/data/team.enc"

    @AppStorage("hoursBalance") var hoursBalance: Double = -7.84
    @AppStorage("simpleMinutes") var simpleMinutes: Int = 60
    @AppStorage("strongMinutes") var strongMinutes: Int = 30
    @AppStorage("remindersOn") var remindersOn: Bool = true
    @AppStorage("islandStyle") var islandStyle: Int = 3   // 0-3 شكل ثابت، 4 يتغيّر كل يوم
    var styleToday: Int { 3 }

    func earn(_ hours: Double) -> Int {
        #if DEBUG
        if Store.demo { return hours > 0 ? 51 : 0 }
        #endif
        return Int((hours * netPerHour).rounded())
    }

    // النظام يقدر يشغّل التطبيق في الخلفية (خروج من البيت، دخول للشغل) قبل أي تحميل
    func ensureDays() {
        guard days.isEmpty, let d = UserDefaults.standard.data(forKey: "cachedShifts"),
              let file = try? JSONDecoder().decode(RemoteFile.self, from: d) else { return }
        updated = file.updated ?? ""
        days = file.days.compactMap(Store.plan).sorted { $0.date < $1.date }
    }

    // MARK: التحميل
    func refresh() async {
        #if DEBUG
        if Store.demo { if days.isEmpty { await startDemo() }; return }
        if let c = Store.doneDemo { startDoneDemo(c); return }
        if Store.awayDemo { if days.isEmpty { team = Store.sampleTeam(); await Commute.shared.demoAway() }; return }
        #endif
        loading = true
        defer { loading = false }
        let data: Data?
        if let d = await loadShifts() {
            data = d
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
        // الجزيرة أولا: ما تستنّاش بقية التحميل
        Commute.shared.followShift()
        Commute.shared.locateNow()
        startActivityIfNeeded()
        await checkBot()
        await loadTeam()
        await schedule()
        startActivityIfNeeded()
        scheduleBackgroundRefresh()
    }

    private func download(_ address: String) async -> SealedFile? {
        guard let url = URL(string: address + "?t=\(Int(Date().timeIntervalSince1970))") else { return nil }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        guard let (d, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(SealedFile.self, from: d)
    }

    // نوباتك: مشفّرة بنفس مفتاح الفريق. ترجع nil إذا ما تنجّمش تتقرا، والتطبيق يكمّل بآخر نسخة محفوظة
    private func loadShifts() async -> Data? {
        #if DEBUG
        if Store.sample { return Store.sampleShifts() }
        #endif
        let key = passphrase
        if key.isEmpty { shiftsState = "nokey"; return nil }
        guard let file = await download(Store.dataURL) else {
            if shiftsState == "nokey" { shiftsState = "" }
            return nil
        }
        guard let plain = file.open(key),
              var shifts = try? JSONDecoder().decode(RemoteFile.self, from: plain) else { shiftsState = "badkey"; return nil }
        shiftsState = ""
        shifts.updated = file.updated
        return try? JSONEncoder().encode(shifts)
    }

    // زملاء الشغل: ملف مشفّر ما يتفتح كان بالمفتاح اللي عندك
    func loadTeam() async {
        #if DEBUG
        if Store.shots { team = Store.sampleTeam(); teamState = ""; return }
        #endif
        let key = passphrase
        if key.isEmpty { teamState = "nokey"; return }
        guard let file = await download(Store.teamURL) else { teamState = "empty"; return }
        guard let plain = file.open(key),
              let payload = try? JSONDecoder().decode(TeamPayload.self, from: plain) else { teamState = "badkey"; return }
        team = payload.days
        teamState = ""
    }

    var updatedAt: Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: updated) ?? ISO8601DateFormatter().date(from: updated)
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
            if let t = updatedAt, Date().timeIntervalSince(t) > 30 * 3600 {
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

    // تحديث تلقائي في الخلفية: البوت يخدم كل ساعتين، والنظام هو اللي يختار اللحظة بالضبط
    func scheduleBackgroundRefresh() {
        let req = BGAppRefreshTaskRequest(identifier: Store.refreshID)
        req.earliestBeginDate = Date().addingTimeInterval(2 * 3600)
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
    /// أول نوبة لم تبدأ بعد (أثناء نوبة الصباح هي نوبة المساء)
    var nextStart: Interval? { upcoming.first { $0.start > Date() } }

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

    struct Reminder {
        var id: String
        var date: Date
        var title: String
        var body: String
        var start: Date
        var strong = true
    }

    // تنبيهات النوبات القادمة. تُحسب كلها قبل أن نلمس التنبيهات المجدولة
    func reminders(fresh: Bool = false) async -> [Reminder] {
        var list: [Reminder] = []
        let cm = Commute.shared
        let now = Date()
        guard cm.configured else {
            for (i, iv) in upcoming.prefix(12).enumerated() {
                let simple = iv.start.addingTimeInterval(-Double(simpleMinutes) * 60)
                if simple > now, !ActivityAuthorizationInfo().areActivitiesEnabled {
                    list.append(Reminder(id: "s\(i)", date: simple, title: "نوبتك بعد " + loc(duration(simpleMinutes)), body: iv.text, start: iv.start, strong: false))
                }
                let strong = iv.start.addingTimeInterval(-Double(strongMinutes) * 60)
                if strong > now {
                    list.append(Reminder(id: "x\(i)", date: strong, title: "نوبتك بعد " + loc(duration(strongMinutes)), body: iv.text, start: iv.start))
                }
            }
            return list
        }
        // وضع الطريق: تنبيه التحضير ثم الانطلاق، محسوبين لتصل قبل النوبة بخمس دقائق
        if !fresh { await cm.refreshNextLeave() }
        let first = nextStart?.start
        var lastEnd = Date.distantPast
        for (i, iv) in upcoming.prefix(10).enumerated() {
            let gap = iv.start.timeIntervalSince(lastEnd)
            lastEnd = max(lastEnd, iv.end)
            guard iv.start > now, gap > 40 * 60 else { continue }            // استراحة قصيرة: تبقى في العمل
            if iv.start == first, cm.onTheWay || cm.arrivedFor == iv.start { continue }
            let known = iv.start == first && cm.next?.start == iv.start ? cm.next : nil
            var plan = known
            if plan == nil { plan = await cm.plan(for: iv.start) }
            guard let p = plan else { continue }
            if p.prep > now {
                let t = p.fromHome ? "حضّر ملابسك، تخرج بعد " + minutesText(p.prepMinutes)
                                   : "استعد، تنطلق إلى العمل بعد " + minutesText(p.prepMinutes)
                list.append(Reminder(id: "p\(i)", date: p.prep, title: t, body: iv.text, start: iv.start))
            }
            if p.leave > now {
                let t = (p.fromHome ? "اخرج الآن، الطريق " : "انطلق الآن، الطريق ") + minutesText(p.minutes) + " " + p.by.how
                list.append(Reminder(id: "l\(i)", date: p.leave, title: t, body: iv.text, start: iv.start))
            } else if !p.fromHome, UserDefaults.standard.double(forKey: "lateFor") != iv.start.timeIntervalSince1970 {
                // أنت بعيد ووقت الانطلاق فات: تنبيه واحد فورًا
                let margin = Int((iv.start.timeIntervalSince(now) - p.seconds) / 60)
                let t = "انطلق الآن، " + (margin > 0 ? "تصل قبل النوبة بـ " + minutesText(margin) : "ستتأخر " + minutesText(max(1, -margin)))
                list.append(Reminder(id: "now", date: now.addingTimeInterval(4), title: t, body: iv.text, start: iv.start))
            }
        }
        return list
    }

    // طلبان في وقت واحد لا يتداخلان: الثاني ينتظر دوره، فلا يتكرر أي تنبيه
    private var scheduling = false
    private var scheduleAgain = false
    func schedule(fresh: Bool = false) async {
        #if DEBUG
        if Store.shots || Store.awayDemo { return }      // صور المحاكي: بدون نوافذ أذونات
        #endif
        if scheduling { scheduleAgain = true; return }
        scheduling = true
        defer { scheduling = false }
        var fresh = fresh
        repeat {
            scheduleAgain = false
            await scheduleOnce(fresh: fresh)
            fresh = false
        } while scheduleAgain
    }

    private func scheduleOnce(fresh: Bool) async {
        ensureDays()
        guard !days.isEmpty else { return }              // لم تُحمّل النوبات بعد: لا نمسح ما هو مجدول
        let center = UNUserNotificationCenter.current()
        guard remindersOn else {
            center.removeAllPendingNotificationRequests()
            await cancelAlarms()
            await Commute.shared.refreshNextLeave()
            return
        }
        await requestPermissions()
        let list = await reminders(fresh: fresh)
        center.removeAllPendingNotificationRequests()
        await cancelAlarms()
        for r in list {
            if r.id == "now" { UserDefaults.standard.set(r.start.timeIntervalSince1970, forKey: "lateFor") }
            // بدون عنوانَي البيت والعمل يذكر التنبيه وقت النوبة نفسه
            let title = r.id.hasPrefix("x") ? r.title + " • " + ltr(r.body) : r.title
            let alarm = r.strong ? await scheduleAlarm(at: r.date, text: r.body, title: title) : false
            if !alarm { await add(center, id: r.id, at: r.date, title: r.title, body: ltr(r.body), strong: r.strong) }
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
        let soon = date.timeIntervalSinceNow
        let comps = rome.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger: UNNotificationTrigger = soon < 90
            ? UNTimeIntervalNotificationTrigger(timeInterval: max(1, soon), repeats: false)
            : UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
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
            // التنبيه الذي يرنّ الآن نتركه يكمل
            for a in (try? AlarmManager.shared.alarms) ?? [] where a.state != .alerting { try? AlarmManager.shared.cancel(id: a.id) }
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

    // MARK: الجزيرة
    private var liveActivity: Activity<MiqatAttributes>? {
        Activity<MiqatAttributes>.activities.first { $0.activityState == .active || $0.activityState == .stale }
    }

    // النوبة اللي تظهر الآن: الشغّالة أو الجاية. وبعد نهاية نوبة نخلّيو «ربحت» ساعتين إذا الجاية بعيدة
    private var islandShift: Interval? {
        let now = Date()
        let next = nextShift.flatMap { $0.start.timeIntervalSince(now) < 24 * 3600 ? $0 : nil }
        if let n = next, n.start.timeIntervalSince(now) < 2 * 3600 { return n }
        let last = days.flatMap { $0.intervals }.filter { $0.end <= now && now.timeIntervalSince($0.end) < 2 * 3600 }.max { $0.end < $1.end }
        return last ?? next
    }

    private func shiftState(_ t: Interval) -> MiqatAttributes.ContentState {
        // معلومات «بعد النوبة»: غدًا، النوبة القادمة، مجموع الأسبوع
        let endDay = rome.startOfDay(for: t.end)
        let tmr = rome.date(byAdding: .day, value: 1, to: endDay)!
        let tomorrow = days.first(where: { rome.isDate($0.date, inSameDayAs: tmr) })?.intervals.map { $0.text }.joined(separator: " و ") ?? ""
        var nextDay = "", nextText = ""
        if let n = days.flatMap({ $0.intervals }).filter({ $0.start >= t.end }).min(by: { $0.start < $1.start }) {
            nextText = n.text
            nextDay = rome.isDate(n.start, inSameDayAs: endDay) ? "اليوم" : rome.isDate(n.start, inSameDayAs: tmr) ? "غدًا" : dayNames[rome.component(.weekday, from: n.start) - 1]
        }
        let weekSum = weekDays(0).reduce(0) { $0 + earn($1.intervals.reduce(0) { $0 + $1.hours }) }
        return MiqatAttributes.ContentState(
            start: t.start, end: t.end, timeText: t.text,
            earn: earn(t.hours), phase: t.start <= Date() ? "working" : "before", style: styleToday,
            tomorrow: tomorrow, nextDay: nextDay, next: nextText, week: weekSum, asOf: Date())
    }

    // الجزيرة تتجدّد وحدها مرة عند أقرب عتبة، حتى لو التطبيق نايم
    private func nextMark(_ start: Date, _ end: Date) -> Date? {
        let soon = Date().addingTimeInterval(5)
        var marks = [start.addingTimeInterval(-3 * 3600), start.addingTimeInterval(-2 * 3600), start, end]
        var q = start.addingTimeInterval(900)
        while q < end { marks.append(q); q = q.addingTimeInterval(900) }
        return marks.filter { $0 > soon }.min()
    }

    // نحدّث الجزيرة الموجودة. جزيرة جديدة ما تنفتح كان والتطبيق قدّامك (النظام يمنعها من الخلفية)،
    // فما نقفلوش القديمة أبدا قبل ما الجديدة تنجح
    @discardableResult
    private func push(_ state: MiqatAttributes.ContentState, stale: Date?, sound cfg: AlertConfiguration? = nil) async -> Bool {
        let content = ActivityContent(state: state, staleDate: stale)
        let ud = UserDefaults.standard
        let age = Date().timeIntervalSince1970 - ud.double(forKey: "islandBorn")
        let front = UIApplication.shared.applicationState != .background
        // النظام يقفل الجزيرة بعد ٨ ساعات: نجدّدوها كي تفتح التطبيق
        if let a = liveActivity, !(front && age > 1800 && cfg == nil) {
            await a.update(content, alertConfiguration: cfg)
            return true
        }
        let old = Activity<MiqatAttributes>.activities
        if front, (try? Activity.request(attributes: MiqatAttributes(name: "ميقات"), content: content)) != nil {
            ud.set(Date().timeIntervalSince1970, forKey: "islandBorn")
            for x in old { await x.end(nil, dismissalPolicy: .immediate) }
            return true
        }
        if let a = liveActivity {
            await a.update(content, alertConfiguration: cfg)
            return true
        }
        return false
    }

    func startActivityIfNeeded(force: Bool = false, skipAlert: Bool = false) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if Commute.shared.commuting, !force { return }      // رسالة الطريق تتحدّث لحالها
        let shift = islandShift
        let near = shift.map { $0.start.timeIntervalSinceNow < 2 * 3600 } ?? false
        if !skipAlert, !near, let a = alert {
            let now = Date()
            let st = MiqatAttributes.ContentState(start: now, end: now.addingTimeInterval(3600), timeText: a, earn: 0, phase: "alert", style: 0)
            Task { await push(st, stale: now.addingTimeInterval(6 * 3600)) }
            return
        }
        let target: Interval
        if let n = shift {
            target = n
        } else if force {
            let s = Date().addingTimeInterval(90 * 60)
            target = Interval(start: s, end: s.addingTimeInterval(5 * 3600), text: "5:00 - 10:15")
        } else {
            // ما فيش نوبة قريبة: نقفل الجزيرة القديمة
            Task { for a in Activity<MiqatAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        Task { await push(shiftState(target), stale: nextMark(target.start, target.end)) }
    }

    // نبضة: كي تبدأ النوبة تتحوّل الجزيرة لحالة الشغل، وكل ٥ دقايق يتجدّد المبلغ، وكي تكمل تظهر «ربحت»
    func heartbeat() async {
        guard let a = liveActivity else { return }
        var s = a.content.state
        let now = Date()
        if s.phase == "alert", s.shiftText == nil || now < (s.noteUntil ?? .distantFuture) { return }
        guard now >= s.start else { return }
        let last = s.asOf ?? .distantPast
        if last >= s.end { return }                                        // حالة النهاية انبعثت
        let turned = s.phase != "working" || now >= s.end
        guard turned || now.timeIntervalSince(last) >= 290 else { return }
        if let t = s.shiftText { s.timeText = t }
        s.shiftText = nil
        s.noteUntil = nil
        s.phase = "working"
        s.asOf = now
        await a.update(ActivityContent(state: s, staleDate: nextMark(s.start, s.end)))
    }

    private func notifyNow(_ text: String) async {
        let c = UNMutableNotificationContent()
        c.title = "ميقات"; c.body = text; c.sound = .default
        c.interruptionLevel = .timeSensitive
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: "ann" + UUID().uuidString, content: c,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)))
    }

    // النظام يقفل الجزيرة بعد ٨ ساعات وما يخلّيناش نفتحو وحدة جديدة من الخلفية: لمسة وحدة تكفي
    func askToOpenIfNoIsland() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, liveActivity == nil,
              UIApplication.shared.applicationState == .background else { return }
        await notifyNow("اضغط هنا لتظهر نوبتك في الجزيرة")
    }

    #if DEBUG
    // صور التصميم في المحاكي: فريق تجريبي بأسماء وهمية
    static let shots = ProcessInfo.processInfo.arguments.contains("-shots")
    static func sampleTeam() -> [TeamDay] {
        let f = DateFormatter()
        f.calendar = rome
        f.timeZone = rome.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let people: [(String, [[String]])] = [
            ("Anna", [["06:50", "12:10"], ["18:00", "23:15"]]),
            ("Marco", [["07:40", "12:10"], ["18:15", "22:15"]]),
            ("Paolo", [["07:40", "12:10"], ["18:15", "22:15"]]),
            ("Laura", [["08:00", "16:30"]]),
            ("Karim", [["14:30", "23:30"]]),
            ("Elena", [["18:15", "22:15"]]),
            ("Lisa", [["18:15", "22:15"]]),
            ("Omar", [["18:15", "22:15"]])
        ]
        return (0..<5).map { i in
            let d = rome.date(byAdding: .day, value: i, to: rome.startOfDay(for: Date()))!
            let list = people.enumerated().filter { ($0.offset + i) % 4 != 3 }.map { TeamPerson(name: $0.element.0, times: $0.element.1, mine: false) }
            return TeamDay(date: f.string(from: d), people: list)
        }
    }

    // صور المحاكي تُنشر للعموم، لذلك نوباتها تجريبية دائما ولا تقرأ الجدول الحقيقي
    static let sample = ProcessInfo.processInfo.arguments.contains { $0 == "-shots" || $0.hasPrefix("-liquid") }
    static func sampleShifts() -> Data? {
        let f = DateFormatter()
        f.calendar = rome
        f.timeZone = rome.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let list = (0..<14).map { i -> RemoteDay in
            let d = rome.date(byAdding: .day, value: i, to: rome.startOfDay(for: Date()))!
            let times: [[String]] = i % 7 == 5 ? [] : i % 7 == 3 ? [["17:00", "22:15"]] : [["07:40", "12:10"], ["18:15", "22:15"]]
            return RemoteDay(date: f.string(from: d), off: times.isEmpty, times: times, guestsMorning: nil, guestsEvening: nil)
        }
        return try? JSONEncoder().encode(RemoteFile(updated: ISO8601DateFormatter().string(from: Date()), days: list))
    }

    static let awayDemo = ProcessInfo.processInfo.arguments.contains("-awayDemo")
    func setDemo(start: Date, hours: Double) {
        let text = clockText(start) + " - " + clockText(start.addingTimeInterval(hours * 3600))
        days = [DayPlan(raw: RemoteDay(date: "demo", off: false, times: nil), date: rome.startOfDay(for: start),
                        intervals: [Interval(start: start, end: start.addingTimeInterval(hours * 3600), text: text)])]
    }

    // الجزيرة بعد نهاية النوبة: two = غدًا نوبتان، rest = غدًا راحة، today = نوبة أخرى مساء اليوم
    static let doneDemo = UserDefaults.standard.string(forKey: "islandDone")
    func startDoneDemo(_ kind: String) {
        let now = Date(), today = rome.startOfDay(for: now)
        func plan(_ offset: Int, _ list: [(Date, Date, String)]) -> DayPlan {
            DayPlan(raw: RemoteDay(date: "demo\(offset)", off: false, times: nil), date: rome.date(byAdding: .day, value: offset, to: today)!,
                    intervals: list.map { Interval(start: $0.0, end: $0.1, text: $0.2) })
        }
        func at(_ day: Int, _ h: Int, _ m: Int) -> Date {
            rome.date(bySettingHour: h, minute: m, second: 0, of: rome.date(byAdding: .day, value: day, to: today)!)!
        }
        let ended = (now.addingTimeInterval(-7260), now.addingTimeInterval(-60), "6:45 - 8:45")
        let two = [(at(1, 6, 0), at(1, 12, 30), "6:00 - 12:30"), (at(1, 18, 45), at(1, 20, 45), "6:45 - 8:45")]
        switch kind {
        case "rest": days = [plan(0, [ended]), plan(1, []), plan(2, [(at(2, 7, 40), at(2, 12, 10), "7:40 - 12:10")])]
        case "today": days = [plan(0, [ended, (now.addingTimeInterval(3 * 3600), now.addingTimeInterval(5 * 3600), "6:45 - 8:45")]), plan(1, two)]
        default: days = [plan(0, [ended]), plan(1, two)]
        }
        startActivityIfNeeded(skipAlert: true)
    }

    static let demo = ProcessInfo.processInfo.arguments.contains("-islandDemo")
    func startDemo() async {
        let s = Date().addingTimeInterval(420)     // المحاكي البارد يتأخر في أول رسم للجزيرة
        days = [DayPlan(raw: RemoteDay(date: "demo", off: false, times: nil), date: rome.startOfDay(for: Date()),
                        intervals: [Interval(start: s, end: s.addingTimeInterval(12 * 60), text: "6:00 - 12:30")])]
        startActivityIfNeeded(force: true)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        Commute.shared.demoWalk()
    }
    #endif

    private func sound(_ text: String) -> AlertConfiguration {
        AlertConfiguration(title: "ميقات", body: LocalizedStringResource(stringLiteral: text), sound: .default)
    }

    // تنبيه يفتح الجزيرة كبيرة ثم تصغر لحالها. إشعار عادي فقط إذا الجزيرة غير متاحة
    func announce(_ text: String, kind: Int = 0) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { await notifyNow(text); return }
        let now = Date()
        var st = MiqatAttributes.ContentState(start: now, end: now.addingTimeInterval(3600), timeText: text, earn: 0, phase: "alert", style: kind)
        var stale = now.addingTimeInterval(3600)
        if let t = islandShift {
            st = shiftState(t)
            st.shiftText = t.text
            st.timeText = text
            st.phase = "alert"
            st.style = kind
            stale = now.addingTimeInterval(60)
            st.noteUntil = stale
        }
        guard await push(st, stale: stale, sound: sound(text)) else { await notifyNow(text); return }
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
            let when = i == 0 ? "اليوم" : i == 1 ? "غدًا" : dayNames[rome.component(.weekday, from: d) - 1]
            let what = n.isEmpty ? "راحة" : ltr(n.replacingOccurrences(of: ",", with: "  "))
            await announce("تغيّرت نوبتك \(when): \(what)")
            return
        }
    }

    // حالة الطريق: تبقى ظاهرة طول المشي، تنبّه بصوت فقط لما تتغيّر، وتنتهي وحدها وقت تبدأ النوبة
    func commuteStatus(_ text: String, kind: Int, shift: Interval, alert: Bool) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            if alert { await notifyNow(text) }
            return
        }
        var st = shiftState(shift)
        st.shiftText = shift.text
        st.timeText = text
        st.phase = "alert"
        st.style = kind
        st.noteUntil = shift.start
        let ok = await push(st, stale: shift.start, sound: alert ? sound(text) : nil)
        if !ok, alert { await notifyNow(text) }
    }

    func stopActivity() {
        Task { for a in Activity<MiqatAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct MiqatAlarmData: AlarmMetadata {}
#endif
