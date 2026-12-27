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
        let shifts = (saved?.days ?? []).compactMap(DayPlan.init(remote:)).flatMap(\.intervals).sorted { $0.start < $1.start }
        // تتغيّر الأداة عند بداية كل نوبة ونهايتها، وكل ربع ساعة أثناءها ليتجدّد المبلغ
        var marks: Set<Date> = [now, rome.startOfDay(for: now.addingTimeInterval(86400))]
        for s in shifts where s.end > now && s.start < now.addingTimeInterval(86400) {
            var t = s.start
            while t < s.end { marks.insert(t); t = t.addingTimeInterval(900) }
            marks.insert(s.end)
        }
        let entries = marks.filter { $0 >= now }.sorted().map { ShiftEntry(date: $0, content: Self.content(shifts, at: $0)) }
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
        return ShiftEntry(date: Date(), content: .shift(list[0], today: list, then: list[1]))
    }
}

// MARK: الشكل

private let morning = Palette.morning, evening = Palette.evening, money = Color(red: 0.19, green: 0.72, blue: 0.36)
private func shiftColor(_ s: Interval) -> Color { rome.component(.hour, from: s.start) < 14 ? morning : evening }
private func name(_ s: Interval) -> String {
    rome.component(.hour, from: s.start) < 14 ? tr("الصباح", "morning", "Frühschicht", "mattina") : tr("المساء", "evening", "Spätschicht", "sera")
}
private func when(_ d: Date, _ now: Date) -> String { relativeDayName(d, from: now).firstUp }
/// اليوم، المساء
private func whenShift(_ s: Interval, _ now: Date) -> String { when(s.start, now) + comma + name(s) }
private var endsWord: String { tr("تنتهي نوبتك", "Your shift ends", "Schicht endet", "Il turno finisce") }
private func earned(_ today: [Interval], _ now: Date) -> Double {
    today.reduce(0) { $0 + max(0, min(now, $1.end).timeIntervalSince($1.start)) / 3600 } * Pay.netPerHour
}

private struct DayTrack: View {
    let shifts: [Interval]
    let now: Date
    var body: some View {
        Canvas { ctx, size in
            func x(_ d: Date) -> CGFloat {
                size.width * min(1, max(0, (d.timeIntervalSince(rome.startOfDay(for: shifts[0].start)) / 3600 - 5) / 19))
            }
            let y = size.height / 2 - 4
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: y, width: size.width, height: 8), cornerRadius: 4), with: .color(.gray.opacity(0.25)))
            for s in shifts {
                ctx.fill(Path(roundedRect: CGRect(x: x(s.start), y: y, width: max(8, x(s.end) - x(s.start)), height: 8), cornerRadius: 4), with: .color(shiftColor(s)))
            }
            if rome.isDate(now, inSameDayAs: shifts[0].start) {
                let dot = Path(ellipseIn: CGRect(x: min(max(x(now), 7), size.width - 7) - 6, y: y - 2, width: 12, height: 12))
                ctx.fill(dot, with: .color(.white))
                ctx.stroke(dot, with: .color(.gray.opacity(0.5)), lineWidth: 1)
            }
        }
        .frame(height: 14)
        .environment(\.layoutDirection, .leftToRight)
    }
}

private struct Main: View {
    let shift: Interval
    let today: [Interval]
    let now: Date

    var body: some View {
        let working = shift.start <= now
        let total = Pay.net(today.reduce(0) { $0 + $1.hours })
        let soFar = earned(today, now)
        VStack(alignment: .leading, spacing: 0) {
            Text(working ? endsWord : whenShift(shift, now))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(working ? money : shiftColor(shift))
            Text(ltr(clockText(working ? shift.end : shift.start)))
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(ltr(shift.text)).font(.footnote).foregroundStyle(.secondary)
            Spacer(minLength: 6)
            DayTrack(shifts: today, now: now)
            Spacer(minLength: 6)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(loc("\(soFar > 0 ? Int(soFar) : total)")).font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(money)
                Text(soFar > 0 ? tr("من ", "of ", "von ", "su ") + euroText(total) : euroMark.trimmingCharacters(in: .whitespaces)).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct ShiftWidgetView: View {
    @Environment(\.widgetFamily) private var actual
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
        .environment(\.layoutDirection, entry.lang.rtl ? .rightToLeft : .leftToRight)
        .containerBackground(for: .widget) { Color(.systemBackground) }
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
                Text(working ? tr("نوبتك جارية", "On shift", "Im Dienst", "In turno") : whenShift(s, now)).font(.headline)
                Text(ltr(s.text)).font(.system(.body, design: .rounded).weight(.semibold))
                Text(tr("أجر اليوم ", "Day's pay ", "Verdienst ", "Paga ") + euroText(Pay.net(today.reduce(0) { $0 + $1.hours }))).font(.footnote).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 16) {
                Main(shift: s, today: today, now: now)
                if let t = then {
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tr("بعدها", "Then", "Danach", "Poi")).font(.footnote).foregroundStyle(.secondary)
                        Text(whenShift(t, now)).font(.headline).foregroundStyle(shiftColor(t))
                        Text(ltr(t.text)).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                        Text(hoursLabel(t.hours)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        default:
            Main(shift: s, today: today, now: now)
        }
    }

    private func message(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            if family != .accessoryInline, family != .accessoryCircular {
                Text(text).font(.footnote).foregroundStyle(.secondary).minimumScaleFactor(0.8)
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
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}
