import SwiftUI

// MARK: الفريق
// كل زميل شارة باسمه وشريط ساتان على محور الوقت. الفضي هو الوقت الذي تعملان فيه معًا، والداكن وقته وحده

struct TeamPage: View {
    let day: Date?
    let asked: Int
    let size: CGSize
    let top: CGFloat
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
        let entries = self.entries
        let current = entries.first { e in picked.map { rome.isDate(e.date, inSameDayAs: $0) } ?? false } ?? entries.first
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(tr("الفريق", "The team", "Das Team", "Il team")).font(.suit(39, .semi, relativeTo: .largeTitle)).foregroundStyle(Ink.chalk).padding(.horizontal, 20).accessibilityAddTraits(.isHeader)
                if store.teamState == "nokey" || store.teamState == "badkey" {
                    TeamKeyCard(bad: store.teamState == "badkey").padding(.horizontal, 16)
                } else if let cur = current {
                    DayStrip(days: entries.map { plan(for: $0.date) }, selected: cur.date) { d in withAnimation(.snappy(duration: 0.3)) { picked = d } }
                    TimelineView(.periodic(from: .now, by: 60)) { ctx in
                        TeamBoard(day: cur.day, date: cur.date, mine: plan(for: cur.date), now: Demo.hour == nil ? ctx.date : Demo.now)
                    }
                    .padding(.horizontal, 16)
                } else {
                    Empty(title: store.loading ? waitWord : tr("لا توجد بيانات للفريق بعد", "No team data yet", "Noch keine Teamdaten", "Ancora nessun dato del team")).padding(.top, 40)
                }
            }
            .padding(.top, top + 14).padding(.bottom, Sash.tall(size.height) + 26)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh() }
        .frame(width: size.width, height: size.height)
        .background { Lining() }
        .overlay(alignment: .top) { Veil(height: top) }
        .onChange(of: asked, initial: true) { _, _ in if let day { picked = day } }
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
        let me: Bool
        let bars: [TeamBar]
    }

    private static let nameWidth: CGFloat = 84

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
            .map { Row(id: $0.offset + 1, name: teamLabel($0.element.name), me: false, bars: Self.bars($0.element.times)) }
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
            VStack(alignment: .leading, spacing: -3) {
                Text(relativeDayName(date).firstUp).font(.suit(30, .semi)).foregroundStyle(Ink.chalk)
                Text(summary(me, others)).font(.suit(21)).foregroundStyle(Ink.ash).lineLimit(2).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6).id(date).transition(.opacity)
            .accessibilityElement(children: .combine)
            if rows.isEmpty {
                Text(tr("لا أحد في الجدول هذا اليوم", "Nobody is scheduled this day", "An diesem Tag ist niemand eingeteilt", "Nessuno in orario questo giorno"))
                    .font(.suit(21)).foregroundStyle(Ink.ash)
                    .padding(.horizontal, 6)
            } else {
                Group {
                    VStack(spacing: 0) {
                        HStack(spacing: 8) {
                            Color.clear.frame(width: Self.nameWidth, height: 1)
                            TeamAxis(lo: lo, hi: hi, nowHour: nowHour).frame(height: 24)
                        }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                            HStack(spacing: 8) {
                                NameTag(name: row.name, size: 17, me: row.me).frame(width: Self.nameWidth, alignment: .leading)
                                TeamTrack(bars: row.bars, shared: row.me ? [] : me, me: row.me, lo: lo, hi: hi, nowHour: nowHour)
                                    .frame(height: 42)
                                    .modifier(Unroll(turn: i, day: date))
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(row.name + comma + row.bars.map { $0.label }.joined(separator: andWord))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                    .dynamicTypeSize(...DynamicTypeSize.large)
                    .panel()
                }
                if !me.isEmpty {
                    HStack(spacing: 16) {
                        legend(TeamTrack.shared, tr("وقت مشترك معك", "Together with you", "Gemeinsam mit dir", "Insieme a te"))
                        legend(TeamTrack.idle, tr("وقت آخر", "Other time", "Andere Zeit", "Altro orario"))
                    }
                    .padding(.horizontal, 6)
                }
            }
        }
    }

    private func legend(_ satin: [Color], _ text: String) -> some View {
        HStack(spacing: 7) {
            Ribbon().fill(LinearGradient(colors: satin, startPoint: .top, endPoint: .bottom)).frame(width: 26, height: 11)
            Text(text).font(.suit(18)).foregroundStyle(Ink.ash)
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
                    .font(.suit(16))
                    .foregroundColor(Ink.ash)
                ctx.draw(label, at: CGPoint(x: trackX(h, lo, hi, size.width), y: size.height / 2))
                h += 3
            }
            if let nowHour, nowHour >= lo, nowHour <= hi {
                let x = trackX(nowHour, lo, hi, size.width)
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: size.height - 7, width: 7, height: 7)), with: .color(Ink.thread))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// شريط ساتان مقصوص الطرفين
private struct Ribbon: Shape {
    var bite: CGFloat = 3.6
    func path(in r: CGRect) -> Path {
        let b = min(bite, r.width / 4)
        return Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - b, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + b, y: r.midY))
            p.closeSubpath()
        }
    }
}

/// خط شخص واحد: الشريط فوق، ووقته مكتوب تحته
private struct TeamTrack: View {
    static let mine = [Color.white, Color(hex: 0xCFD2D9)]
    static let shared = [Color(hex: 0xE2E4E9), Color(hex: 0x8F929B)]
    static let idle = [Color(hex: 0x5B5D66), Color(hex: 0x33343A)]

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
                ctx.fill(Path(CGRect(x: x - 0.5, y: 0, width: 1, height: size.height)), with: .color(.white.opacity(0.07)))
                h += 3
            }
            if let nowHour, nowHour >= lo, nowHour <= hi {
                let x = trackX(nowHour, lo, hi, size.width)
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(line, with: .color(Ink.thread), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [4, 3.4]))
            }

            let top: CGFloat = 6, height: CGFloat = 14
            func satin(_ c: [Color]) -> GraphicsContext.Shading { .linearGradient(Gradient(colors: c), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: top + height)) }
            var lastLabelEnd = -CGFloat.infinity
            for bar in bars {
                let x1 = trackX(bar.start, lo, hi, size.width), x2 = trackX(bar.end, lo, hi, size.width)
                let rect = CGRect(x: x1, y: top, width: max(6, x2 - x1), height: height)
                let shape = Ribbon().path(in: rect)
                ctx.fill(shape, with: satin(me ? Self.mine : Self.idle))
                if !me {
                    var clipped = ctx
                    clipped.clip(to: shape)
                    for mine in shared {
                        let s = max(bar.start, mine.start), e = min(bar.end, mine.end)
                        guard e > s else { continue }
                        let a = trackX(s, lo, hi, size.width), b = trackX(e, lo, hi, size.width)
                        clipped.fill(Path(CGRect(x: a, y: top, width: b - a, height: height)), with: satin(Self.shared))
                    }
                }

                let label = ctx.resolve(
                    Text(ltr(bar.label))
                        .font(.suit(16))
                        .foregroundColor(Ink.ash)
                )
                let w = label.measure(in: size).width
                var cx = min(max(rect.midX, w / 2), size.width - w / 2)
                if cx - w / 2 < lastLabelEnd + 6 { cx = lastLabelEnd + 6 + w / 2 }
                // خط الآن لا يمر على الأرقام
                var gap = ctx
                gap.blendMode = .clear
                gap.fill(Path(CGRect(x: cx - w / 2 - 2, y: top + height + 3, width: w + 4, height: 16)), with: .color(.black))
                ctx.draw(label, at: CGPoint(x: cx, y: top + height + 11))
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
    let saved: (() -> Void)?

    init(bad: Bool, title: String = tr("أدخل مفتاح الفريق لعرض زملائك", "Enter the team key to see your colleagues", "Team-Schlüssel eingeben, um deine Kollegen zu sehen", "Inserisci la chiave del team per vedere i colleghi"), saved: (() -> Void)? = nil) {
        self.bad = bad
        self.title = title
        self.saved = saved
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label { Text(bad ? tr("المفتاح غير صحيح، حاول مرة أخرى", "Wrong key, try again", "Falscher Schlüssel, versuch es nochmal", "Chiave errata, riprova") : title).font(.suit(23, .semi)) } icon: { Image(systemName: "key.fill").foregroundStyle(Ink.thread) }
                .foregroundStyle(Ink.chalk)
            TextField("", text: $text, prompt: Text(tr("الصق المفتاح هنا", "Paste the key here", "Schlüssel hier einfügen", "Incolla qui la chiave")).foregroundStyle(Ink.dim))
                .font(.suit(21)).foregroundStyle(Ink.chalk).tint(Ink.thread)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 15).frame(height: 50)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Button {
                tap()
                store.teamKey = text
                Task { await store.refresh() }
                saved?()
            } label: { Pill(text: tr("حفظ", "Save", "Speichern", "Salva")) }
            .buttonStyle(Squeeze())
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            .opacity(text.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }
}

/// المفتاح وحده، حين يطلبه التطبيق من الصفحة الأولى
struct KeyPage: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        TeamKeyCard(bad: store.shiftsState == "badkey", title: tr("أدخل مفتاح الفريق لعرض نوباتك", "Enter the team key to see your shifts", "Team-Schlüssel eingeben, um deine Schichten zu sehen", "Inserisci la chiave del team per vedere i tuoi turni")) { dismiss() }
            .padding(16).frame(maxHeight: .infinity, alignment: .top).padding(.top, 14)
            .presentationDetents([.height(270)]).presentationDragIndicator(.visible).presentationCornerRadius(30).presentationBackground { Lining() }
    }
}

/// شرائط الزملاء تنفرد من بداية اليوم إلى نهايته، واحدًا خلف واحد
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
