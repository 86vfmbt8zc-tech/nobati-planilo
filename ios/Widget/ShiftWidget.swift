import AppIntents
import SwiftUI
import WidgetKit

// أداة الشاشة الرئيسية وشاشة القفل: نوبتك الجارية أو القادمة، وأجر اليوم

struct ShiftConfig: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "نوبتك القادمة" }
    static var description: IntentDescription { IntentDescription("النوبة القادمة وأجر اليوم") }

    // احتياط: بعض شهادات التوقيع لا تسمح للأداة بقراءة المفتاح من التطبيق
    @Parameter(title: "مفتاح الفريق") var key: String?
}

struct ShiftEntry: TimelineEntry {
    enum Content {
        case shift(Interval, today: [Interval], then: Interval?)
        case nothing
        case needsKey
    }
    let date: Date
    let content: Content
    var week: [DayPlan] = []        // الأيام التالية، للمقاس الكبير
    var lang = Lang.now
}

struct ShiftProvider: AppIntentTimelineProvider {
    private static let cache = "shifts"

    func placeholder(in context: Context) -> ShiftEntry { Self.sample }
    func snapshot(for config: ShiftConfig, in context: Context) async -> ShiftEntry {
        Self.readLang()
        if context.isPreview { return Self.sample }
        return await timeline(for: config, in: context).entries.first ?? Self.sample
    }

    /// اللغة كما اختارها التطبيق: من سلسلة المفاتيح، وإلا فآخر لغة أرسلها إلى الجزيرة
    private static func readLang() {
        if let l = KeyBox.read(.lang).flatMap(Lang.init) ?? Lang.saved { Lang.now = l }
    }

    func timeline(for config: ShiftConfig, in context: Context) async -> Timeline<ShiftEntry> {
        Self.readLang()
        let now = Date()
        let typed = config.key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let key = typed.isEmpty ? KeyBox.read() : typed, !key.isEmpty else {
            return Timeline(entries: [ShiftEntry(date: now, content: .needsKey)], policy: .after(now.addingTimeInterval(3600)))
        }
        let ud = UserDefaults.standard
        if let file = await SealedFile.download(Repo.shifts) {
            guard let plain = file.open(key) else {
                return Timeline(entries: [ShiftEntry(date: now, content: .needsKey)], policy: .after(now.addingTimeInterval(3600)))
            }
            ud.set(plain, forKey: Self.cache)
        }
        let saved = ud.data(forKey: Self.cache).flatMap { try? JSONDecoder().decode(RemoteFile.self, from: $0) }
        let plans = (saved?.days ?? []).compactMap(DayPlan.init(remote:)).sorted { $0.date < $1.date }
        let shifts = plans.flatMap(\.intervals).sorted { $0.start < $1.start }
        // تتغيّر الأداة عند بداية كل نوبة ونهايتها، وكل ربع ساعة أثناءها ليتجدّد المبلغ
        var marks: Set<Date> = [now, rome.startOfDay(for: now.addingTimeInterval(86400))]
        for s in shifts where s.end > now && s.start < now.addingTimeInterval(86400) {
            var t = s.start
            while t < s.end { marks.insert(t); t = t.addingTimeInterval(900) }
            marks.insert(s.end)
        }
        let entries = marks.filter { $0 >= now }.sorted().map { t -> ShiftEntry in
            let c = Self.content(shifts, at: t)
            var from = t
            if case let .shift(s, _, _) = c { from = s.start }          // بعد إجازة طويلة: الأيام التي تلي أول نوبة
            return ShiftEntry(date: t, content: c, week: Array(plans.filter { $0.date > from }.prefix(5)))
        }
        return Timeline(entries: entries, policy: .after(now.addingTimeInterval(2 * 3600)))
    }

    private static func content(_ all: [Interval], at now: Date) -> ShiftEntry.Content {
        let left = all.filter { $0.end > now }
        guard let s = left.first else { return .nothing }
        return .shift(s, today: all.filter { rome.isDate($0.start, inSameDayAs: s.start) }, then: left.dropFirst().first)
    }

    static var sample: ShiftEntry {
        let day = rome.startOfDay(for: Date().addingTimeInterval(86400))
        func iv(_ a: String, _ b: String) -> Interval {
            Interval(start: DayPlan.time(a, on: day)!, end: DayPlan.time(b, on: day)!, text: twelveHour(a) + " - " + twelveHour(b))
        }
        let list = [iv("07:40", "12:10"), iv("18:15", "22:15")]
        let week = (2...7).map { i -> DayPlan in
            let d = rome.date(byAdding: .day, value: i, to: rome.startOfDay(for: Date()))!
            func at(_ a: String, _ b: String) -> Interval { Interval(start: DayPlan.time(a, on: d)!, end: DayPlan.time(b, on: d)!, text: twelveHour(a) + " - " + twelveHour(b)) }
            return DayPlan(raw: RemoteDay(date: "-", off: i == 4, times: nil), date: d, intervals: i == 4 ? [] : i == 6 ? [at("17:00", "22:15")] : [at("07:40", "12:10"), at("18:15", "22:15")])
        }
        return ShiftEntry(date: Date(), content: .shift(list[0], today: list, then: list[1]), week: week)
    }
}

// MARK: الشكل

private func when(_ d: Date, _ now: Date) -> String { relativeDayName(d, from: now).firstUp }
private var endsWord: String { tr("تنتهي نوبتك", "Shift ends", "Schicht endet", "Fine turno") }
private func earned(_ today: [Interval], _ now: Date) -> Double {
    today.reduce(0) { $0 + max(0, min(now, $1.end).timeIntervalSince($1.start)) / 3600 } * Pay.netPerHour
}

/// اليوم والوقت والأجر فوق منظر اليوم
private struct Main: View {
    let shift: Interval
    let today: [Interval]
    let now: Date
    var wide = false

    var body: some View {
        let working = shift.start <= now
        let total = Pay.net(today.reduce(0) { $0 + $1.hours }), soFar = earned(today, now)
        VStack(alignment: .leading, spacing: 0) {
            Text(working ? endsWord : when(shift.start, now)).font(.kufi(wide ? 22 : 20)).foregroundStyle(Ink.gilt)
            if !working { Label(shift.period.name, systemImage: shift.period.icon).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.9)) }
            Spacer(minLength: 0)
            Text(ltr(clockText(working ? shift.end : shift.start))).font(.system(size: wide ? 46 : 38, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ltr(shift.text)).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(.white.opacity(0.88))
                Spacer(minLength: 2)
                Text(soFar > 0 ? "+" + loc("\(Int(soFar))") + euroMark : euroText(total)).font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(Ink.money)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct ShiftWidgetView: View {
    @Environment(\.widgetFamily) private var actual
    @Environment(\.widgetRenderingMode) private var paint
    let entry: ShiftEntry
    var shown: WidgetFamily?          // للتصوير خارج الشاشة الرئيسية
    private var family: WidgetFamily { shown ?? actual }

    var body: some View {
        // الرسم قد يجري في تشغيل آخر غير الذي حسب المواعيد، فاللغة تأتي مع كل موعد
        let _ = (Lang.now = entry.lang)
        Group {
            switch entry.content {
            case .needsKey: message(tr("المفتاح ناقص", "Key missing", "Schlüssel fehlt", "Manca la chiave"),
                                    tr("اضغط مطولًا، ثم تعديل الأداة، والصق مفتاح الفريق", "Touch and hold, choose Edit Widget, then paste the team key",
                                       "Lange drücken, „Widget bearbeiten“ wählen und den Team-Schlüssel einfügen", "Tieni premuto, scegli Modifica widget e incolla la chiave del team"))
            case .nothing: message(restWord, tr("لا نوبات قادمة", "No shifts coming up", "Keine Schichten geplant", "Nessun turno in programma"))
            case let .shift(s, today, then): shift(s, today, then)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .environment(\.layoutDirection, entry.lang.rtl ? .rightToLeft : .leftToRight)
        .containerBackground(for: .widget) { Ground(entry: entry, family: family) }
    }

    /// منظر اليوم المعروض
    struct Ground: View {
        let entry: ShiftEntry
        let family: WidgetFamily
        var body: some View {
            if case let .shift(s, today, _) = entry.content {
                DayScene(kind: DayKind(today, on: s.start), veil: family == .systemLarge ? 0.52 : 0.74, ink: family == .systemMedium ? 0.34 : 0.6)
            } else {
                DayScene(kind: .rest, veil: 0.9)
            }
        }
    }

    @ViewBuilder private func shift(_ s: Interval, _ today: [Interval], _ then: Interval?) -> some View {
        let now = entry.date, working = s.start <= now
        switch family {
        case .accessoryInline:
            Text(working ? endsWord + " " + loc(clockText(s.end)) : when(s.start, now) + " " + loc(clockText(s.start)))
        case .accessoryCircular:
            if working {
                ProgressView(timerInterval: s.start...s.end, countsDown: false) { EmptyView() } currentValueLabel: {
                    Text(loc(clockText(s.end))).font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .progressViewStyle(.circular)
            } else {
                VStack(spacing: 0) {
                    Text(when(s.start, now)).font(.system(size: 10))
                    Text(loc(clockText(s.start))).font(.system(size: 17, weight: .bold, design: .rounded))
                }
                .minimumScaleFactor(0.6)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Label(working ? tr("نوبتك جارية", "On shift", "Im Dienst", "In turno") : when(s.start, now) + comma + s.period.name, systemImage: s.period.icon).font(.headline)
                Text(ltr(s.text)).font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit()
                Text(tr("أجر اليوم ", "Day's pay ", "Verdienst ", "Paga ") + euroText(Pay.net(today.reduce(0) { $0 + $1.hours }))).font(.footnote).foregroundStyle(.secondary)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 14) {
                Main(shift: s, today: today, now: now, wide: true)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(rows(s, then, 2), id: \.date) { line($0, now) }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
            }
        case .systemLarge:
            VStack(spacing: 0) {
                Main(shift: s, today: today, now: now, wide: true).frame(height: 138)
                    .overlay(alignment: .topTrailing) { SunPath(intervals: today, day: s.start, now: rome.isDate(now, inSameDayAs: s.start) ? now : nil, flat: paint != .fullColor).frame(width: 190, height: 84).padding(.top, 6) }
                    .padding(.bottom, 12)
                VStack(spacing: 0) {
                    ForEach(Array(rows(s, then, 5).enumerated()), id: \.element.date) { _, d in
                        Rectangle().fill(Ink.gilt.opacity(0.25)).frame(height: 0.6)
                        line(d, now).frame(maxHeight: .infinity)
                    }
                }
            }
        default:
            Main(shift: s, today: today, now: now)
        }
    }

    /// الأيام بعد يوم النوبة المعروضة
    private func rows(_ s: Interval, _ then: Interval?, _ n: Int) -> [DayPlan] {
        Array(entry.week.filter { $0.date > s.start && !rome.isDate($0.date, inSameDayAs: s.start) }.prefix(n))
    }
    private func line(_ d: DayPlan, _ now: Date) -> some View {
        let small = family == .systemMedium
        let name = Text(when(d.date, now)).font(.kufi(15)).foregroundStyle(Ink.gilt)
        let times = VStack(alignment: small ? .leading : .trailing, spacing: 0) {
            if d.isRest { Text(restWord).font(.kufi(14)).foregroundStyle(Color(hex: 0xA9DDBE)) }
            ForEach(d.intervals.sorted { $0.start < $1.start }, id: \.self) { iv in
                HStack(spacing: 5) {
                    Image(systemName: iv.period.icon).font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.gilt)
                    Text(ltr(iv.text)).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
                }
            }
        }
        return Group {
            if small { VStack(alignment: .leading, spacing: 0) { name; times }.frame(maxWidth: .infinity, alignment: .leading) }
            else { HStack { name; Spacer(minLength: 6); times } }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }

    private func message(_ title: String, _ text: String) -> some View {
        let lock = family == .accessoryInline || family == .accessoryCircular || family == .accessoryRectangular
        return VStack(alignment: .leading, spacing: 3) {
            Spacer(minLength: 0)
            Text(title).font(lock ? .headline : .kufi(24)).foregroundStyle(lock ? .white : Ink.gilt)
            if family != .accessoryInline, family != .accessoryCircular {
                Text(text).font(.footnote).foregroundStyle(.white.opacity(0.9)).minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct ShiftWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MiqatShift", intent: ShiftConfig.self, provider: ShiftProvider()) { ShiftWidgetView(entry: $0) }
            .configurationDisplayName("ميقات")
            .description("نوبتك القادمة وأجر اليوم")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}
