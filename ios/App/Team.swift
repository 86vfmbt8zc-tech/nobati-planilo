import SwiftUI

// MARK: الفريق
// كل زميل خط واحد على محور الوقت. الملوّن هو الوقت الذي تعملان فيه معًا، والرمادي وقته وحده

struct TeamPage: View {
    var day: Date?
    @EnvironmentObject var store: Store
    @State private var picked: Date?

    private var entries: [(date: Date, day: TeamDay)] {
        let today = rome.startOfDay(for: Date())
        return store.team
            .compactMap { d in parseDay(d.date).map { (date: $0, day: d) } }
            .filter { $0.date >= today }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        let entries = self.entries, want = picked ?? day
        let current = entries.first { e in want.map { rome.isDate(e.date, inSameDayAs: $0) } ?? false } ?? entries.first
        Leaf(title: tr("الفريق", "Team", "Team", "Team")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if store.teamState == "nokey" || store.teamState == "badkey" {
                        TeamKeyCard(bad: store.teamState == "badkey").padding(.horizontal, 16)
                    } else if let cur = current {
                        DayStrip(days: entries.map { plan(for: $0.date) }, selected: cur.date) { d in withAnimation(.snappy(duration: 0.3)) { picked = d } }
                        TimelineView(.periodic(from: .now, by: 60)) { ctx in
                            TeamBoard(day: cur.day, date: cur.date, mine: plan(for: cur.date), now: Demo.hour == nil ? ctx.date : Demo.now)
                        }
                        .padding(.horizontal, 16)
                    } else {
                        ContentUnavailableView(tr("لا توجد بيانات للفريق بعد", "No team data yet", "Noch keine Teamdaten", "Ancora nessun dato del team"), systemImage: "person.3")
                            .padding(.top, 60)
                    }
                }
                .padding(.top, 10).padding(.bottom, 28)
            }
        }
    }

    private func plan(for date: Date) -> DayPlan {
        store.days.first { rome.isDate($0.date, inSameDayAs: date) }
            ?? DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: date, intervals: [])
    }
}

// MARK: لوحة اليوم

struct TeamBar {
    let start: Double   // بالساعات من بداية اليوم
    let end: Double
    let label: String

    func overlap(_ other: TeamBar) -> Double { max(0, min(end, other.end) - max(start, other.start)) }
}

struct TeamBoard: View {
    let day: TeamDay
    let date: Date
    let mine: DayPlan
    let now: Date

    private struct Row: Identifiable {
        let id: Int
        let name: String
        var short = ""
        let me: Bool
        let bars: [TeamBar]
    }

    private static let nameWidth: CGFloat = 82

    private static func hour(_ s: String) -> Double? {
        let p = s.split(separator: ":")
        guard p.count == 2, let h = Double(p[0]), let m = Double(p[1]) else { return nil }
        return h + m / 60
    }

    private static func bars(_ times: [[String]]) -> [TeamBar] {
        times.compactMap { t -> TeamBar? in
            guard t.count == 2, let s = hour(t[0]), var e = hour(t[1]) else { return nil }
            if e <= s { e += 24 }
            return TeamBar(start: s, end: e, label: twelveHour(t[0]) + " - " + twelveHour(t[1]))
        }
        .sorted { $0.start < $1.start }
    }

    private var myBars: [TeamBar] {
        if !mine.intervals.isEmpty {
            return mine.intervals
                .map { TeamBar(start: dayHour($0.start, in: date), end: dayHour($0.end, in: date), label: $0.text) }
                .sorted { $0.start < $1.start }
        }
        return day.people.first { $0.mine ?? false }.map { Self.bars($0.times) } ?? []
    }

    private var others: [Row] {
        day.people.enumerated()
            .filter { !($0.element.mine ?? false) }
            .map { Row(id: $0.offset + 1, name: teamLabel($0.element.name), short: arabicName($0.element.name.split(separator: " ").first.map(String.init) ?? ""), me: false, bars: Self.bars($0.element.times)) }
            .filter { !$0.bars.isEmpty }
            .sorted { ($0.bars[0].start, $0.bars[0].end) < ($1.bars[0].start, $1.bars[0].end) }
    }

    var body: some View {
        let me = myBars
        let others = self.others
        let all = me + others.flatMap { $0.bars }
        let lo = min(6, (all.map { $0.start }.min() ?? 6).rounded(.down))
        let hi = max(22, (all.map { $0.end }.max() ?? 22).rounded(.up))
        let nowHour: Double? = rome.isDateInToday(date) ? dayHour(now, in: date) : nil
        let rows = (me.isEmpty ? [] : [Row(id: 0, name: tr("أنت", "You", "Du", "Tu"), me: true, bars: me)]) + others

        VStack(alignment: .leading, spacing: 12) {
            TeamHead(date: date, line: summary(me, others), names: others.filter { o in me.isEmpty || o.bars.contains { b in me.contains { b.overlap($0) > 0 } } }.map(\.short), kind: DayKind(mine.intervals, on: date))
            if rows.isEmpty {
                Text(tr("لا أحد في الجدول هذا اليوم", "Nobody is scheduled this day", "An diesem Tag ist niemand eingeteilt", "Nessuno in orario questo giorno"))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            } else {
                Panel {
                    VStack(spacing: 0) {
                        HStack(spacing: 8) {
                            Color.clear.frame(width: Self.nameWidth, height: 1)
                            TeamAxis(lo: lo, hi: hi, nowHour: nowHour).frame(height: 24)
                        }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                            HStack(spacing: 8) {
                                Text(row.name)
                                    .font(row.me ? .subheadline.weight(.bold) : .subheadline)
                                    .foregroundStyle(row.me ? Color.accentColor : Color.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(width: Self.nameWidth, alignment: .leading)
                                TeamTrack(bars: row.bars, shared: row.me ? [] : me, me: row.me, lo: lo, hi: hi, nowHour: nowHour)
                                    .frame(height: 42)
                                    .modifier(Unroll(turn: i, day: date))
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(row.name + comma + row.bars.map { $0.label }.joined(separator: andWord))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
                if !me.isEmpty {
                    HStack(spacing: 16) {
                        legend(.accentColor, tr("وقت مشترك معك", "Together with you", "Gemeinsam mit dir", "Insieme a te"))
                        legend(TeamTrack.idle, tr("وقت آخر", "Other time", "Andere Zeit", "Altro orario"))
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 18, height: 8)
            Text(text).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func summary(_ me: [TeamBar], _ others: [Row]) -> String {
        if me.isEmpty {
            let n = loc("\(others.count)")
            return tr("أنت في راحة · في العمل: \(n)", "You're off · At work: \(n)", "Du hast frei · In der Arbeit: \(n)", "Sei di riposo · Al lavoro: \(n)")
        }
        func with(_ p: Period) -> Int? {
            let mineP = me.filter { Period(startHour: $0.start) == p }
            guard !mineP.isEmpty else { return nil }
            return others.filter { o in o.bars.contains { b in mineP.contains { b.overlap($0) > 0 } } }.count
        }
        var parts: [String] = []
        if let n = with(.morning) { parts.append(tr("في الصباح: \(loc("\(n)"))", "\(n) in the morning", "\(n) am Morgen", "\(n) al mattino")) }
        if let n = with(.evening) { parts.append(tr("في المساء: \(loc("\(n)"))", "\(n) in the evening", "\(n) am Abend", "\(n) la sera")) }
        return tr("معك ", "With you: ", "Mit dir: ", "Con te: ") + parts.joined(separator: " · ")
    }
}

// MARK: الرسم

private func trackX(_ h: Double, _ lo: Double, _ hi: Double, _ width: CGFloat) -> CGFloat {
    let inset: CGFloat = 16
    return inset + CGFloat((h - lo) / max(hi - lo, 1)) * (width - inset * 2)
}

/// أرقام الساعات فوق اللوحة (من اليسار إلى اليمين مثل أوقات النوبات)
private struct TeamAxis: View {
    let lo: Double, hi: Double
    let nowHour: Double?

    var body: some View {
        Canvas { ctx, size in
            var h = (lo / 3).rounded(.up) * 3
            while h <= hi {
                let n = Int(h) % 12 == 0 ? 12 : Int(h) % 12
                let mark = h == 6 ? tr(" ص", " am", "", "") : h == 18 ? tr(" م", " pm", "", "") : ""
                let label = Text((Lang.now.rtl ? "\u{2067}" : "\u{2066}") + loc("\(n)") + mark + "\u{2069}")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(Color(.secondaryLabel))
                ctx.draw(label, at: CGPoint(x: trackX(h, lo, hi, size.width), y: size.height / 2))
                h += 3
            }
            if let nowHour, nowHour >= lo, nowHour <= hi {
                let x = trackX(nowHour, lo, hi, size.width)
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: size.height - 6, width: 6, height: 6)), with: .color(Color(.label)))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// خط شخص واحد: الشريط فوق، ووقته مكتوب تحته
private struct TeamTrack: View {
    static let idle = Color(.systemGray2)

    let bars: [TeamBar]
    let shared: [TeamBar]   // نوباتي، لتلوين الوقت المشترك
    let me: Bool
    let lo: Double, hi: Double
    let nowHour: Double?

    var body: some View {
        Canvas { ctx, size in
            // خطوط خفيفة كل ثلاث ساعات
            var h = (lo / 3).rounded(.up) * 3
            while h <= hi {
                let x = trackX(h, lo, hi, size.width)
                ctx.fill(Path(CGRect(x: x - 0.5, y: 0, width: 1, height: size.height)), with: .color(Color(.separator).opacity(0.5)))
                h += 3
            }
            if let nowHour, nowHour >= lo, nowHour <= hi {
                let x = trackX(nowHour, lo, hi, size.width)
                ctx.fill(Path(CGRect(x: x - 0.5, y: 0, width: 1, height: size.height)), with: .color(Color(.label).opacity(0.55)))
            }

            let top: CGFloat = 8, height: CGFloat = 12
            var lastLabelEnd = -CGFloat.infinity
            for bar in bars {
                let x1 = trackX(bar.start, lo, hi, size.width), x2 = trackX(bar.end, lo, hi, size.width)
                let rect = CGRect(x: x1, y: top, width: max(6, x2 - x1), height: height)
                let shape = Path(roundedRect: rect, cornerRadius: height / 2)
                ctx.fill(shape, with: .color(me ? Color.accentColor : Self.idle))
                if !me {
                    var clipped = ctx
                    clipped.clip(to: shape)
                    for mine in shared {
                        let s = max(bar.start, mine.start), e = min(bar.end, mine.end)
                        guard e > s else { continue }
                        let a = trackX(s, lo, hi, size.width), b = trackX(e, lo, hi, size.width)
                        clipped.fill(Path(CGRect(x: a, y: top, width: b - a, height: height)), with: .color(.accentColor))
                    }
                }

                let label = ctx.resolve(
                    Text(ltr(bar.label))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(Color(.secondaryLabel))
                )
                let w = label.measure(in: size).width
                var cx = min(max(rect.midX, w / 2), size.width - w / 2)
                if cx - w / 2 < lastLabelEnd + 6 { cx = lastLabelEnd + 6 + w / 2 }
                ctx.draw(label, at: CGPoint(x: cx, y: top + height + 12))
                lastLabelEnd = cx + w / 2
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: مفتاح الفريق

struct TeamKeyCard: View {
    @EnvironmentObject var store: Store
    @State private var text = ""
    let bad: Bool
    let title: String

    init(bad: Bool, title: String = tr("أدخل مفتاح الفريق لعرض زملائك", "Enter the team key to see your colleagues", "Team-Schlüssel eingeben, um deine Kollegen zu sehen", "Inserisci la chiave del team per vedere i colleghi")) {
        self.bad = bad
        self.title = title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(bad ? tr("المفتاح غير صحيح، حاول مرة أخرى", "Wrong key, try again", "Falscher Schlüssel, versuch es nochmal", "Chiave errata, riprova") : title, systemImage: "key.fill")
                .font(.headline)
            TextField(tr("الصق المفتاح هنا", "Paste the key here", "Schlüssel hier einfügen", "Incolla qui la chiave"), text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Button {
                store.teamKey = text
                Task { await store.refresh() }
            } label: {
                Text(tr("حفظ", "Save", "Speichern", "Salva")).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// رأس الصفحة: تاريخ اليوم على منظره، ومن معك فيه
private struct TeamHead: View {
    let date: Date
    let line: String
    let names: [String]
    let kind: DayKind
    var body: some View {
        ZStack(alignment: .topLeading) {
            DayScene(kind: kind, veil: 0.99, lift: -0.19)
            VStack(alignment: .leading, spacing: 9) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(relativeDayName(date).firstUp).font(.kufi(27, relativeTo: .title2)).foregroundStyle(Ink.gilt)
                    Text(line).font(.subheadline.weight(.medium)).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                HStack(spacing: -10) {
                    ForEach(Array(names.prefix(7).enumerated()), id: \.offset) { i, n in
                        Text(String(n.prefix(1))).font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundStyle(Color(hex: 0x0A2A34))
                            .frame(width: 38, height: 38).background(i % 2 == 0 ? Ink.gilt : Ink.pale, in: Circle())
                            .overlay { Circle().strokeBorder(kind.heaven.0.body.color, lineWidth: 2) }.zIndex(Double(9 - i))
                    }
                }
            }
            .padding(16)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .id(date).transition(.opacity)
        .accessibilityElement(children: .combine)
    }
}

/// خطوط الزملاء تنفرد من بداية اليوم إلى نهايته، واحدًا خلف واحد
private struct Unroll: ViewModifier {
    let turn: Int
    let day: Date
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) { Rectangle().scaleEffect(x: on || calm || Demo.still ? 1 : 0, anchor: .leading) }
            .environment(\.layoutDirection, .leftToRight)
            .onAppear { roll() }
            .onChange(of: day) { _, _ in on = false; roll() }
    }
    private func roll() { withAnimation(.spring(duration: 0.55, bounce: 0.04).delay(0.12 + Double(min(turn, 10)) * 0.035)) { on = true } }
}
