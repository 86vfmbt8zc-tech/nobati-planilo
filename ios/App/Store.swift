import ActivityKit
import AppIntents
import CoreLocation
import BackgroundTasks
import CryptoKit
import Foundation
import SwiftUI
import UserNotifications
import WidgetKit
#if canImport(AlarmKit)
import AlarmKit
#endif

struct TeamPerson: Codable { var name: String; var times: [[String]]; var mine: Bool? }
struct TeamDay: Codable { var date: String; var people: [TeamPerson] }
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
    static let secretsPage = "https://github.com/86vfmbt8zc-tech/nobati-planilo/settings/secrets/actions"

    @Published var days: [DayPlan] = [] { didSet { crews = [:] } }
    @Published var updated: String = ""
    @Published var hushed = 0                 // يزيد كلما أسكتّ منبّه يوم أو أرجعته
    @Published var loading = false
    @Published var status = ""
    @Published var alert: String? = nil
    @Published var team: [TeamDay] = [] { didSet { crews = [:] } }
    var crews: [String: [Mate]] = [:]     // من يعمل كل يوم، محسوبًا مرة واحدة
    @Published var teamState = ""      // "" جاهز، "nokey" ما فما مفتاح، "badkey" مفتاح غلط، "empty" ما فما بيانات
    @Published var shiftsState = ""    // "" جاهز، "nokey" ما فما مفتاح، "badkey" مفتاح غلط
    @AppStorage("teamKey") var teamKey: String = ""
    private var passphrase: String { teamKey.trimmingCharacters(in: .whitespacesAndNewlines) }

    @AppStorage("hoursBalance") var hoursBalance: Double = 0
    @AppStorage("wakeOn") var wakeOn: Bool = true
    @AppStorage("wakeMinutes") var wakeMinutes: Int = 55       // قبل نوبة الصباح
    @AppStorage("nightOn") var nightOn: Bool = true
    @Published var slips: [Payslip] = []
    @AppStorage("simpleMinutes") var simpleMinutes: Int = 60
    @AppStorage("strongMinutes") var strongMinutes: Int = 30
    @AppStorage("remindersOn") var remindersOn: Bool = true
    @AppStorage("islandStyle") var islandStyle: Int = 3   // 0-3 شكل ثابت، 4 يتغيّر كل يوم
    var styleToday: Int { 3 }

    func earn(_ hours: Double) -> Int {
        #if DEBUG
        if Store.demo { return hours > 0 ? 51 : 0 }
        #endif
        return Pay.net(hours)
    }

    // النظام يقدر يشغّل التطبيق في الخلفية (خروج من البيت، دخول للشغل) قبل أي تحميل
    func ensureDays() {
        guard days.isEmpty, let d = UserDefaults.standard.data(forKey: "cachedShifts"),
              let file = try? JSONDecoder().decode(RemoteFile.self, from: d) else { return }
        updated = file.updated ?? ""
        days = file.days.compactMap(DayPlan.init(remote:)).sorted { $0.date < $1.date }
        if team.isEmpty, let t = UserDefaults.standard.data(forKey: "cachedTeam") {
            team = (try? JSONDecoder().decode(TeamPayload.self, from: t))?.days ?? []
        }
        if slips.isEmpty, let p = UserDefaults.standard.data(forKey: "cachedPay") {
            slips = (try? JSONDecoder().decode(PayFile.self, from: p))?.slips ?? []
        }
    }
    /// تغيّر وقت انتهيت فيه: تُحسب الأيام من جدولها نفسه
    func rebuild() { days = days.map { DayPlan(remote: $0.raw) ?? $0 } }

    // MARK: التحميل
    func refresh() async {
        #if DEBUG
        if Store.demo { if days.isEmpty { await startDemo() }; return }
        if let c = Store.doneDemo { startDoneDemo(c); return }
        if #available(iOS 26.0, *), AlarmLab.on { if days.isEmpty { days = [DayPlan(raw: RemoteDay(date: "demo", off: true, times: nil), date: Date(), intervals: [])]; Task { await AlarmLab.run() } }; return }
        if Store.motion { if days.isEmpty { days = [DayPlan(raw: RemoteDay(date: "demo", off: true, times: nil), date: Date(), intervals: [])]; Task { await startMotionDemo() } }; return }
        if Store.endLab { if !labbed { labbed = true; await Commute.shared.demoEnds() }; return }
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
            status = data == nil ? tr("لا توجد بيانات بعد", "No data yet", "Noch keine Daten", "Ancora nessun dato")
                                 : tr("بدون إنترنت، آخر نسخة محفوظة", "Offline, last saved version", "Offline, letzte gespeicherte Version", "Offline, ultima versione salvata")
        }
        if let d = data, let file = try? JSONDecoder().decode(RemoteFile.self, from: d) {
            updated = file.updated ?? ""
            days = file.days.compactMap(DayPlan.init(remote:)).sorted { $0.date < $1.date }
            Changes.shared.compare(days)
            await announceChanges()
            Overtime.shared.review()
        }
        // الجزيرة أولا: ما تستنّاش بقية التحميل
        Commute.shared.followShift()
        Commute.shared.locateNow()
        startActivityIfNeeded()
        await checkBot()
        await loadTeam()
        await loadPay()
        if let c = Commute.shared.work ?? Commute.shared.home { await Weather.refresh(near: c) }
        await schedule()
        await PhoneCalendar.sync(days)
        KeyBox.save(passphrase)
        KeyBox.save(Lang.now.rawValue, .lang)
        WidgetCenter.shared.reloadAllTimelines()
        await Overtime.shared.beat()
        startActivityIfNeeded()
        scheduleBackgroundRefresh()
    }

    // نوباتك: مشفّرة بنفس مفتاح الفريق. ترجع nil إذا ما تنجّمش تتقرا، والتطبيق يكمّل بآخر نسخة محفوظة
    private func loadShifts() async -> Data? {
        #if DEBUG
        if Store.sample { Overtime.shared.demo(); return Store.sampleShifts() }
        #endif
        let key = passphrase
        if key.isEmpty { shiftsState = "nokey"; return nil }
        guard let file = await SealedFile.download(Repo.shifts) else {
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
        guard let file = await SealedFile.download(Repo.team) else { teamState = "empty"; return }
        guard let plain = file.open(key),
              let payload = try? JSONDecoder().decode(TeamPayload.self, from: plain) else { teamState = "badkey"; return }
        team = payload.days
        teamState = ""
        UserDefaults.standard.set(plain, forKey: "cachedTeam")
    }

    // كشوف الراتب: يقرؤها البوت من بلانيلو كل شهر
    private func loadPay() async {
        #if DEBUG
        if Store.sample {
            slips = Payslip.samples()
            hoursBalance = slips.last?.balance ?? 0
            Weather.loadSample()
            let soon = rome.startOfDay(for: Date())
            if let d = rome.date(byAdding: .day, value: 2, to: soon) { Notes.shared.load(d, tr("الزي النظيف", "Clean uniform", "Saubere Uniform", "Divisa pulita")) }
            if let d = rome.date(byAdding: .day, value: 3, to: soon), let p = days.first(where: { rome.isDate($0.date, inSameDayAs: d) }) {
                Changes.shared.load([Change(day: d, old: ["6:00 - 12:30"], new: p.intervals.map(\.text), seen: Date().addingTimeInterval(-5400))])
            }
            let here = ProcessInfo.processInfo.arguments.contains("-still")
            Stays.shared.load(sample: days.flatMap(\.intervals).filter { $0.end < Date() && !(here && rome.isDateInToday($0.start)) }.map {
                Stay(start: $0.start, end: $0.end, came: $0.start.addingTimeInterval(-600), left: $0.end.addingTimeInterval(540))
            })
            return
        }
        #endif
        guard !passphrase.isEmpty, let plain = await SealedFile.download(Repo.pay)?.open(passphrase),
              let file = try? JSONDecoder().decode(PayFile.self, from: plain) else { return }
        slips = file.slips
        UserDefaults.standard.set(plain, forKey: "cachedPay")
        if let b = slips.last(where: { $0.balance != nil })?.balance { hoursBalance = b }
    }

    var updatedAt: Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: updated) ?? ISO8601DateFormatter().date(from: updated)
    }

    // هل البوت دخل Planilo؟ وإلا نبّه أمين
    func checkBot() async {
        var problem: String? = nil
        if let url = URL(string: Repo.status + "?t=\(Int(Date().timeIntervalSince1970))") {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 15
            if let d = try? await URLSession.shared.data(for: req).0,
               let st = try? JSONDecoder().decode(BotStatus.self, from: d), !st.ok {
                switch st.reason ?? "" {
                case "login", "session": problem = tr("بلانيلو يطلب كلمة السر. حدّثها", "Planilo wants the password. Update it", "Planilo verlangt das Passwort. Bitte aktualisieren", "Planilo chiede la password. Aggiornala")
                case "secrets": problem = tr("إعدادات البوت ناقصة. حدّثها", "The bot is missing settings. Update them", "Dem Bot fehlen Einstellungen. Bitte aktualisieren", "Al bot mancano delle impostazioni. Aggiornale")
                default: problem = tr("البوت فشل اليوم. افتح التطبيق وتأكد", "The bot failed today. Open the app and check", "Der Bot ist heute gescheitert. Öffne die App und prüfe es", "Oggi il bot non ha funzionato. Apri l'app e controlla")
                }
            }
        }
        if problem == nil, !updated.isEmpty {
            if let t = updatedAt, Date().timeIntervalSince(t) > 30 * 3600 {
                problem = tr("لم تُحدَّث النوبات منذ أكثر من يوم", "Shifts haven't updated for over a day", "Die Schichten wurden seit über einem Tag nicht aktualisiert", "I turni non si aggiornano da più di un giorno")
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
        // قرب التنبيه نطلب إيقاظ التطبيق، ليفتح الجزيرة بنفسه في الموعد
        let soon = due.map { $0.date.addingTimeInterval(-40 * 60) }.filter { $0 > Date() }.min() ?? .distantFuture
        req.earliestBeginDate = min(Date().addingTimeInterval(2 * 3600), soon)
        try? BGTaskScheduler.shared.submit(req)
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
        if evening > 0 && morning == 0 { return Period.evening.name }
        if morning > 0 && evening == 0 { return Period.morning.name }
        return nil
    }

    /// من الاثنين إلى الأحد: صفر هذا الأسبوع، وواحد القادم. الجزيرة وبطاقة الأسبوع تقرآن الرقم نفسه
    func weekDays(_ k: Int = 0) -> [DayPlan] {
        let today = rome.startOfDay(for: Date()), back = (rome.component(.weekday, from: today) + 5) % 7
        return (0..<7).map { i in
            let d = rome.date(byAdding: .day, value: i - back + k * 7, to: today)!
            if let p = days.first(where: { rome.isDate($0.date, inSameDayAs: d) }) { return p }
            return DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: d, intervals: [])
        }
    }

    // MARK: التذكيرات
    func requestPermissions() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge, .timeSensitive])
    }

    struct Reminder: Codable {
        var id: String
        var date: Date
        var title: String
        var body: String
        var start: Date
        var strong = true
        var stop = tr("تمام", "OK", "OK", "OK")
        var kind = 3            // لون الجزيرة: 1 أحمر 2 أخضر 3 أصفر
    }

    /// منبّه الاستيقاظ لأول نوبة في اليوم إذا كانت صباحًا: قبلها بالمدة التي تختارها،
    /// وأبكر من ذلك إذا كان الطريق أطول (مدينة أخرى أو ثلج)
    func wakeTime(for iv: Interval, plan: Commute.Plan?) -> Date? {
        guard wakeOn, rome.component(.hour, from: iv.start) < 12,
              !days.contains(where: { $0.intervals.contains { rome.isDate($0.start, inSameDayAs: iv.start) && $0.start < iv.start } }) else { return nil }
        let usual = iv.start.addingTimeInterval(-Double(wakeMinutes) * 60)
        return plan.map { min(usual, $0.leave.addingTimeInterval(-25 * 60)) } ?? usual
    }

    private func wakeReminder(_ i: Int, _ iv: Interval, _ plan: Commute.Plan?) -> Reminder? {
        guard !Quiet.on(iv.start), let t = wakeTime(for: iv, plan: plan), t > Date() else { return nil }
        return Reminder(id: "w\(i)", date: t, title: tr("صباح الخير، نوبتك ", "Good morning, your shift is at ", "Guten Morgen, deine Schicht beginnt um ", "Buongiorno, il tuo turno è alle ") + ltr(clockText(iv.start)),
                        body: iv.text, start: iv.start, stop: tr("استيقظت", "I'm up", "Bin wach", "Sono sveglio"))
    }

    // تنبيهات النوبات القادمة. تُحسب كلها قبل أن نلمس التنبيهات المجدولة
    func reminders(fresh: Bool = false) async -> [Reminder] {
        var list: [Reminder] = []
        let cm = Commute.shared
        let now = Date()
        guard cm.configured else {
            for (i, iv) in upcoming.prefix(12).enumerated() {
                if iv.start > now, let w = wakeReminder(i, iv, nil) { list.append(w) }
                let simple = iv.start.addingTimeInterval(-Double(simpleMinutes) * 60)
                if simple > now, !ActivityAuthorizationInfo().areActivitiesEnabled {
                    list.append(Reminder(id: "s\(i)", date: simple, title: shiftIn(simpleMinutes), body: iv.text, start: iv.start, strong: false))
                }
                let strong = iv.start.addingTimeInterval(-Double(strongMinutes) * 60)
                if strong > now {
                    list.append(Reminder(id: "x\(i)", date: strong, title: shiftIn(strongMinutes), body: iv.text, start: iv.start))
                }
            }
            return list
        }
        // وضع الطريق: تنبيه التحضير ثم الانطلاق، محسوبان لتصل قبل النوبة بالقدر المعتاد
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
            if let w = wakeReminder(i, iv, p) { list.append(w) }
            if p.prep > now {
                let m = minutesText(p.prepMinutes)
                let t = p.fromHome ? tr("حضّر ملابسك، تخرج بعد \(m)", "Get dressed, you leave in \(m)", "Zieh dich an, in \(m) gehst du los", "Vestiti, esci tra \(m)")
                                   : tr("استعد، تنطلق إلى العمل بعد \(m)", "Get ready, you set off for work in \(m)", "Mach dich fertig, in \(m) geht es zur Arbeit", "Preparati, parti per il lavoro tra \(m)")
                list.append(Reminder(id: "p\(i)", date: p.prep, title: t, body: iv.text, start: iv.start))
            }
            if p.leave > now {
                let t = (p.fromHome ? tr("اخرج الآن، الطريق ", "Leave now, ", "Geh jetzt los, ", "Esci ora, ")
                                    : tr("انطلق الآن، الطريق ", "Set off now, ", "Mach dich jetzt auf den Weg, ", "Parti ora, "))
                    + minutesText(p.minutes) + " " + p.by.how + (p.sky.map { comma + $0.name } ?? "")
                list.append(Reminder(id: "l\(i)", date: p.leave, title: t, body: iv.text, start: iv.start, kind: 2))
            } else if !p.fromHome, UserDefaults.standard.double(forKey: "lateFor") != iv.start.timeIntervalSince1970 {
                // أنت بعيد ووقت الانطلاق فات: تنبيه واحد فورًا
                let margin = Int((iv.start.timeIntervalSince(now) - p.seconds) / 60)
                let t = tr("انطلق الآن، ", "Set off now, ", "Mach dich jetzt auf den Weg, ", "Parti ora, ") + (margin > 0 ? earlyText(margin) : lateText(max(1, -margin)))
                list.append(Reminder(id: "now", date: now.addingTimeInterval(6), title: t, body: iv.text, start: iv.start, kind: margin > 0 ? 2 : 1))
            }
        }
        return list
    }

    // طلبان في وقت واحد لا يتداخلان: الثاني ينتظر دوره، فلا يتكرر أي تنبيه
    private var scheduling = false
    private var scheduleAgain = false
    func schedule(fresh: Bool = false) async {
        #if DEBUG
        if Store.shots || Store.awayDemo || Store.endLab { return }      // صور المحاكي: بدون نوافذ أذونات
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
        guard remindersOn || wakeOn else {
            center.removeAllPendingNotificationRequests()
            due = []
            await cancelAlarms()
            await Commute.shared.refreshNextLeave()
            await scheduleNights(center)
            return
        }
        await requestPermissions()
        // منبّه الاستيقاظ له زرّه وحده، ولا يسكت إذا أُوقف التنبيه قبل النوبة
        let list = await reminders(fresh: fresh).filter { remindersOn || $0.id.hasPrefix("w") }
        center.removeAllPendingNotificationRequests()
        await cancelAlarms()
        for r in list {
            if r.id == "now" { UserDefaults.standard.set(r.start.timeIntervalSince1970, forKey: "lateFor") }
            // منبّه النظام للاستيقاظ فقط، والهاتف مقفل. إذا رنّ والهاتف في يدك وسحبته من الجزيرة ترك النظام مكانه
            // شكلًا أسود فارغًا لا يزول، لذلك بقية التنبيهات تفتحها جزيرة ميقات نفسها، والإشعار احتياط
            let alarm = r.id.hasPrefix("w") ? await scheduleAlarm(at: r.date, text: r.body, title: r.title, stop: r.stop) : false
            if !alarm { await add(center, id: r.id, at: r.date, title: r.title, body: ltr(r.body), strong: r.strong) }
        }
        due = list.filter { $0.strong && !$0.id.hasPrefix("w") }
        waitForDue()
        await scheduleNights(center)
    }

    // MARK: التنبيه من الجزيرة

    /// تنبيهات تنتظر وقتها. تُحفظ لأن النظام قد يعيد تشغيل التطبيق في الخلفية قبل موعدها
    private var due: [Reminder] {
        get { UserDefaults.standard.data(forKey: "due").flatMap { try? JSONDecoder().decode([Reminder].self, from: $0) } ?? [] }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "due") }
    }
    private var waiting: Task<Void, Never>?

    /// ما دام التطبيق مستيقظًا يفتح الجزيرة في الموعد ويلغي إشعاره. وإن كان نائمًا يصلك الإشعار وحده
    func waitForDue() {
        waiting?.cancel()
        guard let r = due.filter({ $0.date.timeIntervalSinceNow > 1 }).min(by: { $0.date < $1.date }) else { return }
        waiting = Task {
            while r.date.timeIntervalSinceNow > 1 {
                try? await Task.sleep(nanoseconds: UInt64(max(0, min(20, r.date.timeIntervalSinceNow - 1)) * 1_000_000_000))
                if Task.isCancelled { return }
            }
            await open(r)
            waitForDue()
        }
    }

    private func open(_ r: Reminder) async {
        // نام التطبيق وفات الموعد: الإشعار وصل. ولا جزيرة في الخلفية: نتركه يصل
        guard r.date.timeIntervalSinceNow > 0, ActivityAuthorizationInfo().areActivitiesEnabled,
              liveActivity != nil || UIApplication.shared.applicationState == .active else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [r.id])
        Task { await announce(r.title, kind: r.kind) }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
    }

    // MARK: ملخص الليلة

    /// كل ليلة إشعار واحد: متى تبدأ غدًا، ومتى تستيقظ وتخرج، ومع من تعمل
    private func scheduleNights(_ center: UNUserNotificationCenter) async {
        guard nightOn else { return }
        let today = rome.startOfDay(for: Date())
        for i in 0..<6 {
            let day = rome.date(byAdding: .day, value: i, to: today)!
            let next = rome.date(byAdding: .day, value: 1, to: day)!
            guard let tomorrow = days.first(where: { rome.isDate($0.date, inSameDayAs: next) }) else { continue }
            let nine = rome.date(bySettingHour: 21, minute: 0, second: 0, of: day)!
            let end = days.first { rome.isDate($0.date, inSameDayAs: day) }?.intervals.map(\.end).max()
            let at = max(nine, end?.addingTimeInterval(15 * 60) ?? nine)
            guard at > Date() else { continue }
            let (title, body) = await night(tomorrow)
            await add(center, id: "n\(i)", at: at, title: title, body: body, strong: false)
        }
    }

    func night(_ d: DayPlan) async -> (String, String) {
        let shifts = d.intervals.sorted { $0.start < $1.start }
        let memo = Notes.shared[d.date]
        guard let first = shifts.first else { return (tr("غدًا راحة", "Day off tomorrow", "Morgen frei", "Domani riposo"),
                    memo.isEmpty ? tr("لا نوبات غدًا. نم مرتاحًا.", "No shifts tomorrow. Sleep well.", "Morgen keine Schicht. Schlaf gut.", "Nessun turno domani. Dormi bene.") : memo) }
        let plan = await Commute.shared.plan(for: first.start)
        var parts: [String] = []
        if !Quiet.on(first.start), let w = wakeTime(for: first, plan: plan) { parts.append(tr("استيقظ ", "wake up at ", "aufstehen um ", "sveglia alle ") + ltr(clockText(w))) }
        if let p = plan { parts.append(tr("اخرج ", "leave at ", "losgehen um ", "esci alle ") + ltr(clockText(p.leave)) + (p.sky.map { " (" + $0.name + ")" } ?? "")) }
        if let m = mates(d.date, from: first.start, to: shifts.last!.end) { parts.append(tr("معك ", "with ", "mit ", "con ") + m) }
        let line = parts.joined(separator: comma).firstUp
        return (tomorrowWord.firstUp + " " + shifts.map { ltr($0.text) }.joined(separator: andWord), memo.isEmpty ? line : line.isEmpty ? memo : memo + "\n" + line)
    }

    /// أسماء من يعمل معك بين وقتين، ثلاثة على الأكثر
    func mates(_ day: Date, from: Date, to: Date, limit: Int = 3) -> String? {
        guard let t = team.first(where: { parseDay($0.date).map { rome.isDate($0, inSameDayAs: day) } ?? false }) else { return nil }
        let names = t.people.filter { p in
            !(p.mine ?? false) && p.times.contains { r in
                guard r.count == 2, let s = DayPlan.time(r[0], on: day), var e = DayPlan.time(r[1], on: day) else { return false }
                if e <= s { e = e.addingTimeInterval(86400) }
                return s < to && e > from
            }
        }.map { arabicName($0.name.split(separator: " ").first.map(String.init) ?? $0.name) }
        guard !names.isEmpty else { return nil }
        let more = names.count - limit
        let rest = more <= 0 ? "" : more == 1 ? tr(" وزميل آخر", " and 1 other", " und 1 weiteren Person", " e un altro collega")
                                              : tr(" و\(loc("\(more)")) آخرون", " and \(more) others", " und \(more) weiteren", " e altri \(more)")
        return names.prefix(limit).joined(separator: comma) + rest
    }

    /// نوبتك بعد نصف ساعة
    private func shiftIn(_ minutes: Int) -> String {
        let t: String
        switch minutes {
        case 30: t = tr("نصف ساعة", "half an hour", "einer halben Stunde", "mezz'ora")
        case 60: t = tr("ساعة", "an hour", "einer Stunde", "un'ora")
        case 120: t = tr("ساعتين", "2 hours", "2 Stunden", "2 ore")
        default: t = tr("\(loc("\(minutes)")) دقيقة", "\(minutes) minutes", "\(minutes) Minuten", "\(minutes) minuti")
        }
        return tr("نوبتك بعد \(t)", "Your shift starts in \(t)", "Deine Schicht beginnt in \(t)", "Il tuo turno inizia tra \(t)")
    }

    private func add(_ c: UNUserNotificationCenter, id: String, at date: Date,
                     title: String, body: String, strong: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = strong ? .default : .default
        content.interruptionLevel = strong ? .timeSensitive : .active
        let soon = date.timeIntervalSinceNow
        let comps = rome.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger: UNNotificationTrigger = soon < 90
            ? UNTimeIntervalNotificationTrigger(timeInterval: max(1, soon), repeats: false)
            : UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        try? await c.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // منبّه الاستيقاظ: يرنّ حتى توقفه، ولو كان الهاتف صامتًا (iOS 26)
    private func scheduleAlarm(at date: Date, text: String, title: String, stop: String) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let mgr = AlarmManager.shared
            guard let state = try? await mgr.requestAuthorization(), state == .authorized else { return false }
            let alert = AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: title),
                stopButton: AlarmButton(text: LocalizedStringResource(stringLiteral: stop), textColor: .white, systemImageName: "checkmark")
            )
            let attrs = AlarmAttributes<MiqatAlarmData>(presentation: AlarmPresentation(alert: alert), tintColor: .green)
            let cfg = AlarmManager.AlarmConfiguration.alarm(schedule: .fixed(date), attributes: attrs, stopIntent: AwakeIntent())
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

    /// منبّه سُحب من الجزيرة يبقى يرنّ عند النظام ويترك مكانه شكلًا فارغًا، ولا يزيله إلا إيقافه.
    /// يُستدعى حين نعرف أنك مستيقظ: فتحت التطبيق، أو خرجت من البيت، أو وصلت
    func stopRungAlarm() {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            for a in (try? AlarmManager.shared.alarms) ?? [] where a.state == .alerting { try? AlarmManager.shared.stop(id: a.id) }
        }
        #endif
    }

    // تجربة فورية: تنفتح الجزيرة كما تنفتح وقت التنبيه
    func testNow() async {
        await requestPermissions()
        if ActivityAuthorizationInfo().areActivitiesEnabled { startActivityIfNeeded(force: true) }
        Task { try? await Task.sleep(nanoseconds: 6_000_000_000); await announce(tr("هكذا يصلك التنبيه", "This is how an alert looks", "So sieht eine Erinnerung aus", "Così arriva un avviso"), kind: 3) }
    }

    // MARK: الجزيرة
    private var liveActivity: Activity<MiqatAttributes>? {
        Activity<MiqatAttributes>.activities.first { $0.activityState == .active || $0.activityState == .stale }
    }

    // النوبة اللي تظهر الآن: الشغّالة أو الجاية. وبعد نهاية نوبة نخلّيو «ربحت» ساعتين إذا الجاية بعيدة
    private var islandShift: Interval? {
        if let o = Overtime.shared.running { return o }          // تعمل بعد وقتك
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
            nextDay = relativeDayName(n.start, from: endDay)
        }
        let weekSum = weekDays(0).reduce(0) { $0 + earn($1.intervals.reduce(0) { $0 + $1.hours }) }
        var s = MiqatAttributes.ContentState(
            start: t.start, end: t.end, timeText: t.text,
            earn: earn(t.hours), phase: t.start <= Date() ? "working" : "before", style: styleToday,
            tomorrow: tomorrow, nextDay: nextDay, next: nextText, week: weekSum, asOf: Date(), mates: matesNow(t))
        if t.open {
            // العداد يصعد من نهاية الجدول، والمبلغ يزيد من أجر النوبة كلها
            s.end = t.planned
            s.earn = earn(t.planned.timeIntervalSince(t.start) / 3600)
            s.over = true
            s.mates = nil
        } else {
            s.stay = Overtime.shared.mayStay(t)
        }
        return s
    }

    /// السؤال بعد خروجك متأخرًا: زران في الجزيرة وشاشة القفل
    private func lateState(_ l: Overstay) -> MiqatAttributes.ContentState? {
        guard let t = Overtime.shared.shift(l.start) else { return nil }
        var s = shiftState(t)
        s.shiftText = t.text
        s.timeText = l.title
        s.note = l.line
        s.phase = "alert"
        s.style = 5
        s.ask = true
        s.stay = nil
        s.noteUntil = l.until
        return s
    }
    /// سؤال جديد لم تجب عنه، وما زال وقته في الجزيرة
    private var freshLate: MiqatAttributes.ContentState? {
        guard let l = Overtime.shared.late, l.lost != true, l.until > Date() else { return nil }
        return lateState(l)
    }
    func askLate(_ l: Overstay, aloud: Bool) async {
        guard let s = lateState(l) else { return }
        let text = l.title + " " + l.line
        guard ActivityAuthorizationInfo().areActivitiesEnabled, await push(s, stale: s.noteUntil, sound: aloud ? sound(text) : nil) else {
            if aloud { await notifyNow(text, asks: l) }
            return
        }
    }
    /// لمست زرًا أو صحّحت وقتًا: الجزيرة تتبدّل في لحظتها
    func showNow() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, !Commute.shared.commuting else { return }
        openUntil = .distantPast
        held = nil
        if let s = freshLate { await push(s, stale: s.noteUntil) } else if let t = islandShift { await push(shiftState(t), stale: nextMark(t)) }
        else { for a in Activity<MiqatAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
    }

    // من يعمل معك في هذه اللحظة. قبل النوبة: من يبدأ معك
    private func matesNow(_ t: Interval) -> String? {
        let at = min(max(Date(), t.start), t.end.addingTimeInterval(-60))
        return mates(rome.startOfDay(for: t.start), from: at, to: at.addingTimeInterval(60), limit: 2)
    }

    // الجزيرة تتجدّد وحدها مرة عند أقرب عتبة، حتى لو التطبيق نايم
    private func nextMark(_ t: Interval) -> Date? { t.open ? Date().addingTimeInterval(900) : nextMark(t.start, t.end) }
    private func nextMark(_ start: Date, _ end: Date) -> Date? {
        let soon = Date().addingTimeInterval(5)
        var marks = [start.addingTimeInterval(-3 * 3600), start.addingTimeInterval(-2 * 3600), start, end]
        var q = start.addingTimeInterval(900)
        while q < end { marks.append(q); q = q.addingTimeInterval(900) }
        return marks.filter { $0 > soon }.min()
    }

    // تنبيه الجزيرة يفتحها نحو خمس ثوانٍ. أي تحديث في هذه المدة يقطع الحركة: تنغلق فارغة ثم تنفتح من جديد.
    // لذلك ينتظر كل تحديث حتى تنغلق، ولا يبقى من المنتظر إلا الأخير
    private var openUntil = Date.distantPast
    private var lastUpdate = Date.distantPast
    private var held: (state: MiqatAttributes.ContentState, stale: Date?)?

    private func holdForLater(_ state: MiqatAttributes.ContentState, _ stale: Date?) {
        let first = held == nil
        held = (state, stale)
        guard first else { return }
        Task {
            let bg = UIApplication.shared.beginBackgroundTask(withName: "miqat.held")
            defer { UIApplication.shared.endBackgroundTask(bg) }
            await waitUntilClosed()
            guard let h = held else { return }
            held = nil
            await push(h.state, stale: h.stale)
        }
    }

    private func waitUntilClosed() async {
        while true {
            let left = openUntil.timeIntervalSinceNow
            if left <= 0 || Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000))
        }
    }

    // تحديث قبل التنبيه بلحظة يفتح الجزيرة فارغة، لأن محتواها الكبير لم يُحمَّل بعد: ثلاث ثوانٍ من الهدوء تكفي
    private func open(_ a: Activity<MiqatAttributes>, _ content: ActivityContent<MiqatAttributes.ContentState>, _ cfg: AlertConfiguration) async {
        // الانتظار ثوانٍ قليلة، ولا يجوز أن ينام التطبيق خلالها فيضيع التنبيه
        let bg = UIApplication.shared.beginBackgroundTask(withName: "miqat.alert")
        defer { UIApplication.shared.endBackgroundTask(bg) }
        await waitUntilClosed()
        let quiet = max(0, 3 - Date().timeIntervalSince(lastUpdate))
        openUntil = Date().addingTimeInterval(quiet + 7)
        held = nil
        if quiet > 0 { try? await Task.sleep(nanoseconds: UInt64(quiet * 1_000_000_000)) }
        await a.update(content, alertConfiguration: cfg)
        lastUpdate = Date()
    }

    private func change(_ a: Activity<MiqatAttributes>, _ content: ActivityContent<MiqatAttributes.ContentState>) async {
        lastUpdate = Date()
        await a.update(content)
    }

    // نحدّث الجزيرة الموجودة. جزيرة جديدة ما تنفتح كان والتطبيق قدّامك (النظام يمنعها من الخلفية)،
    // فما نقفلوش القديمة أبدا قبل ما الجديدة تنجح
    @discardableResult
    private func push(_ state: MiqatAttributes.ContentState, stale: Date?, sound cfg: AlertConfiguration? = nil) async -> Bool {
        if cfg == nil, liveActivity != nil, Date() < openUntil { holdForLater(state, stale); return true }
        let content = ActivityContent(state: state, staleDate: stale)
        let ud = UserDefaults.standard
        let age = Date().timeIntervalSince1970 - ud.double(forKey: "islandBorn")
        let phase = UIApplication.shared.applicationState
        let front = phase != .background
        // النظام يقفل الجزيرة بعد ٨ ساعات: نجدّدوها كي تفتح التطبيق، موش وانت خارج منه
        if let a = liveActivity, !(phase == .active && age > 1800 && cfg == nil) {
            if let cfg { await open(a, content, cfg) } else { await change(a, content) }
            return true
        }
        let old = Activity<MiqatAttributes>.activities
        if front, (try? Activity.request(attributes: MiqatAttributes(name: "ميقات"), content: content)) != nil {
            ud.set(Date().timeIntervalSince1970, forKey: "islandBorn")
            lastUpdate = Date()
            for x in old { await x.end(nil, dismissalPolicy: .immediate) }
            return true
        }
        if let a = liveActivity {
            if let cfg { await open(a, content, cfg) } else { await change(a, content) }
            return true
        }
        return false
    }

    func startActivityIfNeeded(force: Bool = false, skipAlert: Bool = false) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if Commute.shared.commuting, !force { return }      // رسالة الطريق تتحدّث لحالها
        if !force, let s = freshLate { Task { await push(s, stale: s.noteUntil) }; return }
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
        Task { await push(shiftState(target), stale: nextMark(target)) }
    }

    // نبضة: كي تبدأ النوبة تتحوّل الجزيرة لحالة الشغل، وكل ٥ دقايق يتجدّد المبلغ، وكي تكمل تظهر «ربحت»
    func heartbeat() async {
        await Overtime.shared.beat()
        guard let a = liveActivity, Date() >= openUntil else { return }
        var s = a.content.state
        let now = Date()
        if s.phase == "alert", s.shiftText == nil || now < (s.noteUntil ?? .distantFuture) { return }
        guard now >= s.start else { return }
        let last = s.asOf ?? .distantPast, over = s.over == true
        if last >= s.end, !over { return }                                 // حالة النهاية انبعثت
        let turned = s.phase != "working" || (now >= s.end && last < s.end)
        guard turned || now.timeIntervalSince(last) >= 290 else { return }
        if let t = s.shiftText { s.timeText = t }
        s.shiftText = nil
        s.noteUntil = nil
        s.ask = nil
        s.note = nil
        s.stay = over ? nil : Overtime.shared.shift(s.start).map(Overtime.shared.mayStay)
        s.phase = "working"
        s.asOf = now
        s.mates = over ? nil : matesNow(Interval(start: s.start, end: s.end, text: s.timeText))
        await change(a, ActivityContent(state: s, staleDate: over ? now.addingTimeInterval(900) : nextMark(s.start, s.end)))
    }

    private func notifyNow(_ text: String, asks: Overstay? = nil) async {
        let c = UNMutableNotificationContent()
        c.title = appName; c.body = text; c.sound = .default
        c.interruptionLevel = .timeSensitive
        if let l = asks {
            // بلا جزيرة: الزران على الإشعار نفسه
            let yes = UNNotificationAction(identifier: EndIntent.What.yes.rawValue, title: tr("احسبها", "Count it", "Zählen", "Contala"))
            let no = UNNotificationAction(identifier: EndIntent.What.no.rawValue, title: tr("لا، لم أكن أعمل", "No, I wasn't working", "Nein, nicht gearbeitet", "No, non stavo lavorando"))
            UNUserNotificationCenter.current().setNotificationCategories([UNNotificationCategory(identifier: "late", actions: [yes, no], intentIdentifiers: [])])
            c.categoryIdentifier = "late"
            c.userInfo = ["shift": l.start.timeIntervalSince1970]
        }
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: "ann" + UUID().uuidString, content: c, trigger: nil))        // في لحظته، فلا يمسحه جدول التنبيهات
    }

    // النظام يقفل الجزيرة بعد ٨ ساعات وما يخلّيناش نفتحو وحدة جديدة من الخلفية: لمسة وحدة تكفي
    func askToOpenIfNoIsland() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, liveActivity == nil,
              UIApplication.shared.applicationState == .background else { return }
        await notifyNow(tr("اضغط هنا لتظهر نوبتك في الجزيرة", "Tap here to show your shift in the Dynamic Island", "Tippe hier, um deine Schicht in der Dynamic Island zu sehen", "Tocca qui per vedere il turno nella Dynamic Island"))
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
        let list = (-24..<14).map { i -> RemoteDay in
            let d = rome.date(byAdding: .day, value: i, to: rome.startOfDay(for: Date()))!
            let times: [[String]] = (i + 28) % 7 == 5 ? [] : (i + 28) % 7 == 3 ? [["17:00", "22:15"]] : [["07:40", "12:10"], ["18:15", "22:15"]]
            return RemoteDay(date: f.string(from: d), off: times.isEmpty, times: times, guestsMorning: nil, guestsEvening: nil)
        }
        return try? JSONEncoder().encode(RemoteFile(updated: ISO8601DateFormatter().string(from: Date()), days: list))
    }

    static let awayDemo = ProcessInfo.processInfo.arguments.contains("-awayDemo")
    static let endLab = ProcessInfo.processInfo.arguments.contains("-endLab")
    private var labbed: Bool { get { Self.lab } set { Self.lab = newValue } }
    private static var lab = false
    /// متى وصلت لمسة الزر ومتى انتهى عملها، لقياس التأخير في المحاكي
    func note(_ s: String) {
        guard Store.doneDemo != nil, let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let u = d.appendingPathComponent("away.log"), old = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
        try? (old + String(format: "%.2f ", Date().timeIntervalSince1970) + s + "\n").write(to: u, atomically: true, encoding: .utf8)
    }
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
        let f = DateFormatter()
        f.timeZone = rome.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        team = [TeamDay(date: f.string(from: today), people: ["Anna", "Marco", "Karim"].map { TeamPerson(name: $0, times: [["00:00", "23:59"]], mine: false) })]
        /// نوبة من الجدول نفسه، فالأزرار تغيّرها كما في الهاتف
        func real(_ s: Date, _ e: Date) -> DayPlan {
            func hm(_ d: Date) -> String { let c = rome.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour!, c.minute!) }
            return DayPlan(remote: RemoteDay(date: dayKey(s), off: false, times: [[hm(s), hm(e)]], guestsMorning: nil, guestsEvening: nil))!
        }
        let minute = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60)
        switch kind {
        case "stay": days = [real(minute.addingTimeInterval(-6 * 3600 - 120), minute.addingTimeInterval(-120)), plan(1, two)]
        case "ask":
            let p = real(minute.addingTimeInterval(-7 * 3600), minute.addingTimeInterval(-3600)), iv = p.intervals[0]
            days = [p, plan(1, two)]
            startActivityIfNeeded(skipAlert: true)
            Task {
                try? await Task.sleep(nanoseconds: 9_000_000_000)
                let l = Overstay(start: iv.start, due: iv.end, left: iv.end.addingTimeInterval(33 * 60))
                Overtime.shared.load(l)
                await askLate(l, aloud: true)
            }
            return
        case "working": days = [plan(0, [(now.addingTimeInterval(-7200), now.addingTimeInterval(9000), "7:40 - 12:10")]), plan(1, two)]
        case "rest": days = [plan(0, [ended]), plan(1, []), plan(2, [(at(2, 7, 40), at(2, 12, 10), "7:40 - 12:10")])]
        case "today": days = [plan(0, [ended, (now.addingTimeInterval(3 * 3600), now.addingTimeInterval(5 * 3600), "6:45 - 8:45")]), plan(1, two)]
        default: days = [plan(0, [ended]), plan(1, two)]
        }
        startActivityIfNeeded(skipAlert: true)
    }

    // تجربة فتح الجزيرة وانغلاقها: كل حالة تُعاد وحدها وتُصوَّر، وأوقاتها تُكتب في السجل
    static let motion = ProcessInfo.processInfo.arguments.contains("-islandMotion")
    private static let keepAwake = CLLocationManager()
    func startMotionDemo() async {
        let ud = UserDefaults.standard
        startDoneDemo("working")
        Self.keepAwake.allowsBackgroundLocationUpdates = true
        Self.keepAwake.pausesLocationUpdatesAutomatically = false
        Self.keepAwake.startUpdatingLocation()
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("away.log")
        var out = ""
        func log(_ s: String) {
            let n = Activity<MiqatAttributes>.activities.map { "\($0.activityState)" }.joined(separator: ",")
            out += String(format: "%.2f ", Date().timeIntervalSince1970) + s + " [\(n)]\n"
            try? out.write(to: url, atomically: true, encoding: .utf8)
        }
        func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
        func plain() async { if let t = islandShift { await push(shiftState(t), stale: nil) } }
        func alarm(_ text: String) async {
            guard let t = islandShift else { return }
            var st = shiftState(t)
            st.shiftText = t.text; st.timeText = text; st.phase = "alert"; st.style = 2
            st.noteUntil = Date().addingTimeInterval(60)
            await push(st, stale: st.noteUntil, sound: sound(text))
        }
        await wait(45)
        for round in 1...2 {
            log("\(round) PLAIN, then ALERT 0.3 s later"); await plain(); await wait(0.3); await alarm("تحديث قبله بلحظة"); await wait(9); await plain(); await wait(8)
            log("\(round) ALERT, then PLAIN 0.5 s later"); await alarm("تحديث بعده بلحظة"); await wait(0.5); await plain(); await wait(16)
            log("\(round) ALERT twice, 1 s apart"); await alarm("أولى"); await wait(1); await alarm("ثانية"); await wait(9); await plain(); await wait(8)
        }
        log("DONE")
        ud.set(true, forKey: "motionDone")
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
        AlertConfiguration(title: LocalizedStringResource(stringLiteral: appName), body: LocalizedStringResource(stringLiteral: text), sound: .default)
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
            byDate[String(Int(d.timeIntervalSince1970))] = days.first(where: { rome.isDate($0.date, inSameDayAs: d) })?.intervals.map(\.plannedText).joined(separator: ",") ?? ""
        }
        let key = "shiftSig"
        let old = UserDefaults.standard.dictionary(forKey: key) as? [String: String]
        UserDefaults.standard.set(byDate, forKey: key)
        guard let old else { return }
        for i in 0..<7 {
            let d = rome.date(byAdding: .day, value: i, to: start)!
            let k = String(Int(d.timeIntervalSince1970))
            guard let o = old[k], let n = byDate[k], o != n else { continue }
            let when = relativeDayName(d)
            let what = n.isEmpty ? tr("راحة", "day off", "frei", "riposo") : ltr(n.replacingOccurrences(of: ",", with: "  "))
            await announce(tr("تغيّرت نوبتك \(when): \(what)", "Your shift changed \(when): \(what)", "Schicht geändert, \(when): \(what)", "Turno cambiato, \(when): \(what)"))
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

/// إيقاف المنبّه يوقظ التطبيق في الخلفية، فيراقب خروجك من البيت من تلك اللحظة
@available(iOS 26.0, *)
struct AwakeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "بدأ اليوم" }
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        #if DEBUG
        if await AlarmLab.on { await AlarmLab.log("INTENT ran"); return .result() }
        #endif
        await Commute.shared.awake()
        return .result()
    }
}
#endif
