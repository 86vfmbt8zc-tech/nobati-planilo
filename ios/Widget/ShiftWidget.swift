import AppIntents
import SwiftUI
import WidgetKit

// أداة الشاشة الرئيسية وشاشة القفل. الصغيرة قميص بدلتك وعليه موعدك، والأكبر منها خزانة أيامك القادمة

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
    var suits: [DayKind: Attire] = [:]
    func attire(_ p: DayPlan) -> Attire? { p.isRest ? nil : suits[p.kind] ?? p.kind.usual }
}

struct ShiftProvider: AppIntentTimelineProvider {
    private static let cache = "shifts"

    func placeholder(in context: Context) -> ShiftEntry { Self.sample }
    func snapshot(for config: ShiftConfig, in context: Context) async -> ShiftEntry {
        Self.readLang()
        if context.isPreview { return Self.sample }
        return await timeline(for: config, in: context).entries.first ?? Self.sample
    }

    /// بدلات الأيام كما اختارها الخيّاط في التطبيق
    private static var suits: [DayKind: Attire] { Wardrobe.open(KeyBox.read(.suits)) }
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
        let ends = Ends.shared          // نهاياتك الحقيقية، فالمبلغ هو نفسه في التطبيق
        let saved = ud.data(forKey: Self.cache).flatMap { try? JSONDecoder().decode(RemoteFile.self, from: $0) }
        let plans = (saved?.days ?? []).compactMap { DayPlan(remote: $0, ends: ends) }.sorted { $0.date < $1.date }
        let shifts = plans.flatMap(\.intervals).sorted { $0.start < $1.start }
        // تتغيّر الأداة عند بداية كل نوبة ونهايتها، وكل ربع ساعة أثناءها ليتجدّد المبلغ
        var marks: Set<Date> = [now, rome.startOfDay(for: now.addingTimeInterval(86400))]
        for s in shifts where s.end > now && s.start < now.addingTimeInterval(86400) {
            var t = s.start
            while t < s.end { marks.insert(t); t = t.addingTimeInterval(900) }
            marks.insert(s.end)
        }
        let suits = Self.suits
        let entries = marks.filter { $0 >= now }.sorted().map { t -> ShiftEntry in
            let c = Self.content(shifts, at: t)
            var from = t
            if case let .shift(s, _, _) = c { from = s.start }          // بعد إجازة طويلة: الأيام التي تلي أول نوبة
            return ShiftEntry(date: t, content: c, week: Array(plans.filter { $0.date > from }.prefix(5)), suits: suits)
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
/// ما ربحته حتى الآن، أو أجر اليوم قبل أن يبدأ
private func money(_ today: [Interval], _ now: Date) -> String {
    let soFar = earned(today, now)
    return soFar > 0 ? "+" + loc("\(Int(soFar))") + euroMark : euroText(Pay.net(today.reduce(0) { $0 + $1.hours }))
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

    /// قميص البدلة خلف الموعد، أو ظلمة الخزانة خلف القضيب
    struct Ground: View {
        let entry: ShiftEntry
        let family: WidgetFamily
        var body: some View {
            if family == .systemSmall, case let .shift(s, today, _) = entry.content {
                Image("Widget/" + (entry.suits[DayKind(today, on: s.start)] ?? DayKind(today, on: s.start).usual).cloth.file).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: 0x232327), Color(hex: 0x0B0B0D)], startPoint: .top, endPoint: .bottom)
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
                    Text(loc(clockText(s.end))).font(.suit(17, .semi))
                }
                .progressViewStyle(.circular)
            } else {
                VStack(spacing: -4) {
                    Text(when(s.start, now)).font(.suit(13))
                    Text(loc(clockText(s.start))).font(.suit(23, .semi))
                }
                .minimumScaleFactor(0.6)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: -3) {
                Text(working ? tr("نوبتك جارية", "On shift", "Im Dienst", "In turno") : when(s.start, now) + comma + s.period.name).font(.suit(20, .semi))
                Text(ltr(s.text)).font(.suit(24, .semi))
                Text(tr("أجر اليوم ", "Day's pay ", "Verdienst ", "Paga ") + euroText(Pay.net(today.reduce(0) { $0 + $1.hours }))).font(.suit(16)).foregroundStyle(.secondary)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 0) {
                face(s, today, now).frame(width: 128)
                Rail(days: rows(s, 3), entry: entry, wide: 62)
            }
        case .systemLarge:
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    face(s, today, now)
                    Spacer(minLength: 8)
                    Hanging2(cloth: (entry.suits[DayKind(today, on: s.start)] ?? DayKind(today, on: s.start).usual).cloth, width: 78)
                }
                .frame(height: 138, alignment: .top)
                Rail(days: rows(s, 4), entry: entry, wide: 80).padding(.top, 14)
            }
        default: small(s, today, now)
        }
    }

    /// على القميص: السطور في عرضه بين طيتي الصدر
    private func small(_ s: Interval, _ today: [Interval], _ now: Date) -> some View {
        let working = s.start <= now, full = paint == .fullColor
        return VStack(spacing: 0) {
            Text(working ? endsWord : when(s.start, now) + comma + s.period.name).font(.suit(17.5)).foregroundStyle(full ? Ink.soft : .white)
            Text(ltr(clockText(working ? s.end : s.start))).font(.clock(50)).foregroundStyle(full ? Ink.ink : .white).tight(40)
            Text(money(today, now)).font(.suit(20, .semi)).foregroundStyle(full ? Ink.wine : .white).padding(.top, 1)
        }
        .lineLimit(1).minimumScaleFactor(0.55).multilineTextAlignment(.center)
        .frame(width: 104).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, -2)
        .accessibilityElement(children: .combine)
    }

    /// الموعد على سواد الخزانة
    private func face(_ s: Interval, _ today: [Interval], _ now: Date) -> some View {
        let working = s.start <= now
        return VStack(alignment: .leading, spacing: 0) {
            Text(working ? endsWord : when(s.start, now) + comma + s.period.name).font(.suit(19)).foregroundStyle(Ink.ash)
            Text(ltr(clockText(working ? s.end : s.start))).font(.clock(58)).foregroundStyle(Ink.chalk).tight(47)
            Text(ltr(s.text)).font(.suit(18)).foregroundStyle(Ink.ash)
            Text(money(today, now)).font(.suit(22, .semi)).foregroundStyle(Ink.chalk)
            if working {
                // يتقدم مع كل تجديد للأداة، كل ربع ساعة
                ThreadBar(part: now.timeIntervalSince(s.start) / max(1, s.end.timeIntervalSince(s.start)), weight: 2).padding(.top, 5).padding(.trailing, 14)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1).minimumScaleFactor(0.55)
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    /// الأيام بعد يوم النوبة المعروضة
    private func rows(_ s: Interval, _ n: Int) -> [DayPlan] {
        Array(entry.week.filter { $0.date > s.start && !rome.isDate($0.date, inSameDayAs: s.start) }.prefix(n))
    }

    private func message(_ title: String, _ text: String) -> some View {
        let lock = family == .accessoryInline || family == .accessoryCircular || family == .accessoryRectangular
        return VStack(alignment: .leading, spacing: -2) {
            Spacer(minLength: 0)
            Text(title).font(.suit(lock ? 19 : 29, .semi)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            if family != .accessoryInline, family != .accessoryCircular {
                Text(text).font(.suit(lock ? 15 : 17.5)).foregroundStyle(.white.opacity(0.85)).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// بدلة صغيرة للأداة، والعلّاقة الفارغة راحة
private struct Hanging2: View {
    let cloth: Cloth?
    let width: CGFloat
    var body: some View {
        Image("Tiny/" + (cloth?.file ?? "hanger")).resizable().scaledToFit().frame(width: width, height: width * 252 / 150)
            .environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
    }
}

/// الأيام القادمة على قضيبها
private struct Rail: View {
    let days: [DayPlan]
    let entry: ShiftEntry
    let wide: CGFloat
    var body: some View {
        ZStack(alignment: .top) {
            Rectangle().fill(LinearGradient(colors: [.white, Color(hex: 0xB9BCC3), Color(hex: 0x565960), Color(hex: 0x8F9299)], startPoint: .top, endPoint: .bottom)).frame(height: wide * 0.075).padding(.top, wide * 0.13)
            HStack(alignment: .top, spacing: 0) {
                ForEach(days) { d in
                    VStack(spacing: -4) {
                        Hanging2(cloth: entry.attire(d)?.cloth, width: wide).padding(.bottom, 4)
                        Text(when(d.date, entry.date)).font(.suit(wide * 0.235, .semi)).foregroundStyle(Ink.chalk)
                        if d.isRest { Text(restWord).font(.suit(wide * 0.20)).foregroundStyle(Ink.ash) }
                        // المكان في المتوسطة لسطر واحد: من أول اليوم إلى آخره
                        if wide < 70, let a = d.shifts.first, let b = d.shifts.last { Text(ltr(clockText(a.start) + " - " + clockText(b.end))).font(.suit(wide * 0.20)).foregroundStyle(Ink.ash) }
                        else { ForEach(d.shifts, id: \.self) { Text(ltr($0.text)).font(.suit(wide * 0.20)).foregroundStyle(Ink.ash) } }
                    }
                    .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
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
