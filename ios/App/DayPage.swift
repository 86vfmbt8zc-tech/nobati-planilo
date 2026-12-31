import SwiftUI

// بطاقة مفتوحة: ترتفع إلى أعلى الشاشة، وتحتها كل ما يخص ذلك اليوم.
// السحب إلى الأسفل يرجعها، ولمس الكومة في الأسفل كذلك

struct DayPage: View {
    let plan: DayPlan
    let from: CGRect
    let size: CGSize
    let bottom: CGFloat
    let leaving: Bool
    let settled: Bool
    let pile: [CardInfo]
    let close: () -> Void
    let open: (Page) -> Void

    @EnvironmentObject private var store: Store
    @ObservedObject private var looks = Looks.shared
    @ObservedObject private var notes = Notes.shared
    @State private var up = false
    private let top: CGFloat = 6
    private var isToday: Bool { rome.isDateInToday(plan.date) }

    var body: some View {
        let w = max(0, size.width - 32)
        ZStack(alignment: .top) {
            ScrollViewReader { r in
                ScrollView {
                    VStack(spacing: 14) {
                        Group {
                            if isToday { TodayCard(plan: plan, width: w) } else { DayFace(info: CardInfo(plan, guise: looks[plan.kind]), width: w, live: true) }
                        }
                        .shadow(color: .black.opacity(up ? 0.24 : 0), radius: up ? 16 : 6, y: up ? 9 : 0)
                        .offset(y: up ? 0 : from.minY - top)
                        .zIndex(2)
                        .id("top")
                        .accessibilityIdentifier("open-card")
                        Details(plan: plan, open: open)
                            .opacity(leaving ? 0 : 1)
                            .animation(.easeOut(duration: 0.16), value: leaving)
                    }
                    .padding(.horizontal, 16).padding(.top, top).padding(.bottom, 130)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .modifier(PullToClose(on: settled && !leaving, close: close))
                .onChange(of: leaving) { _, go in
                    guard go else { return }
                    withAnimation(.spring(duration: 0.42, bounce: 0.06).speed(1 / Demo.pace)) { up = false; r.scrollTo("top", anchor: .top) }
                }
            }
            if !pile.isEmpty, !leaving {
                let base = HomeView.pileTop(size.height, bottom, 2)
                ZStack(alignment: .top) {
                    ForEach(Array(pile.enumerated()), id: \.element.day) { i, c in
                        let depth = pile.count - 1 - i
                        DayFace(info: c, width: w).shadow(color: .black.opacity(0.24), radius: 6, y: -1).padding(.vertical, 14).drawingGroup().padding(.vertical, -14)
                            .scaleEffect(1 - CGFloat(min(depth, 2)) * 0.045, anchor: .top)
                            .offset(y: HomeView.pileTop(size.height, bottom, depth) - base)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tr("ارجع إلى كل البطاقات", "Back to all cards", "Zurück zu allen Karten", "Torna a tutte le schede"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { close() }
                .accessibilityIdentifier("pile")
                .offset(y: base)
                .transition(.identity)
            }
        }
        .onAppear { withAnimation(.spring(duration: 0.45, bounce: 0.10).speed(1 / Demo.pace)) { up = true } }
        .accessibilityAction(.escape) { close() }
    }
}

// MARK: ما تحت البطاقة

private struct Details: View {
    let plan: DayPlan
    let open: (Page) -> Void
    @EnvironmentObject private var store: Store
    @ObservedObject private var changes = Changes.shared
    private var isToday: Bool { rome.isDateInToday(plan.date) }

    var body: some View {
        VStack(spacing: 14) {
            if isToday, let c = changes.on(plan.date).last { changed(c) }
            if !plan.isRest { LinePanel(plan: plan).modifier(Cascade(turn: 0)) }
            facts.modifier(Cascade(turn: 1))
            if !store.crew(plan.date).isEmpty { MatesPanel(plan: plan) { open(.team(plan.date)) }.modifier(Cascade(turn: 2)) }
            AirPanel(plan: plan).modifier(Cascade(turn: 3))
            NotePanel(day: plan.date).modifier(Cascade(turn: 4))
            if !isToday, let c = changes.on(plan.date).last { changed(c).modifier(Cascade(turn: 4)) }
            VStack(spacing: 0) {
                row("square.and.arrow.up", tr("شارك هذا اليوم", "Share this day", "Diesen Tag teilen", "Condividi questo giorno")) { Poster.share(day: plan) }
                if !isToday {
                    Divider().padding(.leading, 66)
                    row("paintbrush", tr("شكل البطاقة", "Card style", "Kartenstil", "Stile della scheda")) { open(.looks(plan.kind)) }.accessibilityIdentifier("card-look")
                }
            }
            .panel().modifier(Cascade(turn: 5))
        }
    }

    private func row(_ icon: String, _ title: String, _ go: @escaping () -> Void) -> some View {
        Button { tap(); go() } label: {
            HStack(spacing: 13) {
                Badge(icon: icon)
                Text(title).foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14).padding(.vertical, 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func changed(_ c: Change) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Badge(icon: "arrow.triangle.2.circlepath")
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("الفندق غيّر هذا اليوم", "The hotel changed this day", "Das Hotel hat diesen Tag geändert", "L'hotel ha cambiato questo giorno")).font(.headline)
                Text(ChangeLine.text(c)).font(.subheadline).foregroundStyle(.secondary)
                Text(relativeDayName(c.seen).firstUp + comma + dayMonth(c.seen) + comma + ltr(clockText(c.seen))).font(.footnote).foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(14).panel()
        .accessibilityElement(children: .combine)
    }

    // الأرقام: ساعات اليوم، والأجر، وزيادة العطلة إن كانت
    @ViewBuilder private var facts: some View {
        if plan.isRest {
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("يوم لك", "A day for you", "Ein Tag für dich", "Una giornata per te")).font(.headline)
                Text(tr("لا نوبات في الجدول.", "Nothing on the schedule.", "Keine Schicht im Plan.", "Nessun turno in orario.") + (next.map { " " + $0 } ?? "")).font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).panel()
        } else {
            let extra = isHoliday(plan.date) ? store.slips.last { $0.holiday != nil }?.holiday?.rate : nil
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    FactTile(title: tr("ساعات العمل", "Working hours", "Arbeitsstunden", "Ore di lavoro"), value: hoursLabel(plan.hours))
                    FactTile(title: tr("الأجر بعد الضرائب", "Pay after tax", "Verdienst netto", "Paga netta"), value: euroText(store.earn(plan.hours)), tint: Ink.cash)
                }
                if let extra {
                    GridRow {
                        FactTile(title: tr("زيادة العطلة قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"), value: approx(euroText(Int((min(plan.hours, Payslip.contractDay) * extra).rounded())))).gridCellColumns(2)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
    private var next: String? {
        store.days.flatMap(\.intervals).filter { $0.start > plan.date }.min { $0.start < $1.start }.map {
            tr("ترجع إلى العمل ", "Back at work ", "Weiter geht es ", "Torni al lavoro ") + relativeDayName($0.start) + " " + ltr(clockText($0.start)) + tr(".", ".", ".", ".")
        }
    }
}

// MARK: خط اليوم

/// محطات اليوم على خط واحد. ما مضى يمتلئ ذهبًا، والتالي يعدّ
struct LinePanel: View {
    let plan: DayPlan
    @EnvironmentObject private var store: Store
    @State private var stops: [Station] = []
    @State private var quiet = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { t in
            let now = Demo.hour == nil ? t.date : Demo.now
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("خط يومك", "Your day", "Dein Tag", "La tua giornata")).font(.headline).padding(.bottom, 8)
                if stops.isEmpty {
                    ForEach(plan.intervals, id: \.self) { iv in
                        HStack { Text(iv.period.name); Spacer(); Text(ltr(iv.text)).monospacedDigit() }.frame(minHeight: 44)
                    }
                    .redacted(reason: .placeholder)
                }
                ForEach(Array(stops.enumerated()), id: \.element.id) { i, s in row(s, i, now) }
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel()
        }
        .task(id: store.updated + dayKey(plan.date)) {
            quiet = Quiet.on(plan.date)
            stops = await DayLine.build(plan)
        }
    }

    private func row(_ s: Station, _ i: Int, _ now: Date) -> some View {
        let past = s.at <= now
        let next = stops.first { $0.at > now }?.id == s.id && rome.isDateInToday(plan.date)
        let bar = Color(.systemGray4), gold = Color(hex: 0xC9A95A)
        // كم مضى من الطريق إلى المحطة التالية
        let part: CGFloat = {
            guard i + 1 < stops.count, now > s.at else { return 0 }
            return CGFloat(min(1, now.timeIntervalSince(s.at) / max(1, stops[i + 1].at.timeIntervalSince(s.at))))
        }()
        return HStack(alignment: .top, spacing: 13) {
            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(past ? gold : Color(.tertiarySystemFill)).frame(width: 34, height: 34)
                    if next { Circle().strokeBorder(gold, lineWidth: 2).frame(width: 34, height: 34); Pulse(color: gold) }
                    Image(systemName: past && s.kind != .pause ? "checkmark" : s.icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(past ? .white : next ? gold : .secondary)
                }
                .frame(width: 34, height: 34)
                if i + 1 < stops.count {
                    GeometryReader { g in
                        ZStack(alignment: .top) {
                            Capsule().fill(bar)
                            Capsule().fill(gold).frame(height: g.size.height * part)
                        }
                    }
                    .frame(width: 3).frame(minHeight: 14).padding(.vertical, 2)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(s.title).font(s.kind == .start || s.kind == .end ? .body.weight(.semibold) : .body).foregroundStyle(past && !next ? .secondary : .primary)
                if next { Text(tr("بعد \(spanText(s.at.timeIntervalSince(now)))", "in \(spanText(s.at.timeIntervalSince(now)))", "in \(spanText(s.at.timeIntervalSince(now)))", "tra \(spanText(s.at.timeIntervalSince(now)))")).font(.footnote.weight(.semibold)).foregroundStyle(gold) }
                else if let n = s.note { Text(n).font(.footnote).foregroundStyle(.secondary) }
                if s.kind == .wake, s.at > now { hush }
            }
            .padding(.top, 6).padding(.bottom, 12)
            Spacer(minLength: 6)
            if s.kind != .pause {
                Text(ltr(clockText(s.at))).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(s.kind == .wake && quiet ? .tertiary : past && !next ? .secondary : .primary)
                    .strikethrough(s.kind == .wake && quiet).padding(.top, 5)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// المنبّه يسكت هذا اليوم وحده، وبقية الأيام كما هي
    private var hush: some View {
        Button {
            quiet.toggle()
            tap()
            Quiet.set(plan.date, quiet)
            finish { await Store.shared.schedule() }
        } label: {
            Label(quiet ? tr("لن يرنّ هذا اليوم", "Won't ring this day", "Klingelt an dem Tag nicht", "Quel giorno non suona") : tr("أسكته هذا اليوم فقط", "Mute it this day only", "Nur an dem Tag stumm", "Silenzia solo quel giorno"), systemImage: quiet ? "bell.slash.fill" : "bell.fill").font(.footnote.weight(.medium))
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small).padding(.top, 5)
        .accessibilityIdentifier("hush")
    }
}

/// دائرة تتسع وتذوب حول المحطة التالية
private struct Pulse: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    var body: some View {
        Circle().stroke(color, lineWidth: 2).frame(width: 34, height: 34).scaleEffect(on ? 1.55 : 1).opacity(on ? 0 : 0.7)
            .onAppear { guard !calm, !Demo.still else { return }; withAnimation(.easeOut(duration: 1.7).repeatForever(autoreverses: false)) { on = true } }
    }
}

// MARK: من معك

private struct MatesPanel: View {
    let plan: DayPlan
    let open: () -> Void
    @EnvironmentObject private var store: Store
    var body: some View {
        let crew = store.crew(plan.date), list = plan.isRest ? crew : crew.filter { $0.shared(plan.intervals) > 0 }
        Button { tap(); open() } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(plan.isRest ? tr("في العمل ذلك اليوم", "Working that day", "An dem Tag im Dienst", "Al lavoro quel giorno") : tr("يعملون معك", "Working with you", "Arbeiten mit dir", "Lavorano con te")).font(.headline)
                    Spacer()
                    Text(loc("\(list.count)")).font(.system(.headline, design: .rounded)).foregroundStyle(.secondary)
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                if list.isEmpty {
                    Text(tr("لا أحد في وقتك", "Nobody during your hours", "Niemand in deiner Zeit", "Nessuno nel tuo orario")).font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(list) { m in
                                VStack(spacing: 5) {
                                    Ringed(name: m.name, part: plan.hours > 0 ? m.shared(plan.intervals) / plan.hours : 1)
                                    Text(m.name).font(.footnote.weight(.medium)).lineLimit(1)
                                    if !plan.isRest { Text(hoursLabel(m.shared(plan.intervals))).font(.caption2).foregroundStyle(.secondary) }
                                }
                                .frame(minWidth: 54)
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 2)      // حافة الحلقة لا تُقص
                    }
                    .padding(.horizontal, -16)
                }
            }
            .foregroundStyle(.primary).padding(16).panel().contentShape(Rectangle())
        }
        .buttonStyle(Squeeze(by: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mates")
    }
}

/// أول حرف من الاسم، وحوله قوس بقدر ما تعملان معًا
struct Ringed: View {
    let name: String
    let part: Double
    var side: CGFloat = 50
    @State private var on = false
    var body: some View {
        ZStack {
            Circle().stroke(Color(.systemGray5), lineWidth: 3.5)
            Circle().trim(from: 0, to: on ? min(1, part) : 0).stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text(String(name.prefix(1))).font(.system(size: side * 0.40, weight: .semibold, design: .rounded)).foregroundStyle(Color.accentColor)
        }
        .frame(width: side, height: side)
        .onAppear { withAnimation(.spring(duration: 0.8, bounce: 0.1).delay(0.25)) { on = true } }
        .accessibilityHidden(true)
    }
}

// MARK: الجو

/// الجو في كل ساعة من يومك، وساعات العمل بخط تحتها
private struct AirPanel: View {
    let plan: DayPlan
    private var hours: [(h: Int, air: Air)] {
        let day = rome.startOfDay(for: plan.date)
        return stride(from: 6, through: 22, by: 2).compactMap { h in Weather.air(at: day.addingTimeInterval(Double(h) * 3600 + 60)).map { (h, $0) } }
    }
    var body: some View {
        let l = hours
        if l.count > 3, let lo = l.map(\.air.degrees).min(), let hi = l.map(\.air.degrees).max() {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tr("الجو في العمل", "Weather at work", "Wetter bei der Arbeit", "Meteo al lavoro")).font(.headline)
                    Spacer()
                    Text(tr("من ", "", "", "da ") + ltr("\(lo)°") + tr(" إلى ", " to ", " bis ", " a ") + ltr("\(hi)°")).font(.subheadline).foregroundStyle(.secondary)
                }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(l, id: \.h) { x in
                        let on = plan.intervals.contains { dayHour($0.start, in: plan.date) <= Double(x.h) + 1 && dayHour($0.end, in: plan.date) >= Double(x.h) }
                        VStack(spacing: 6) {
                            Text(loc("\(x.h % 12 == 0 ? 12 : x.h % 12)")).font(.caption).foregroundStyle(.secondary)
                            Image(systemName: x.air.icon).symbolRenderingMode(.hierarchical).font(.system(size: 17)).foregroundStyle(Color.accentColor).frame(height: 22)
                            Text(x.air.heat).font(.system(.footnote, design: .rounded).weight(.semibold)).monospacedDigit()
                            Capsule().fill(on ? Color(hex: 0xC9A95A) : .clear).frame(height: 3).padding(.horizontal, 5)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)       // من الصباح إلى الليل، كالقوس فوقها
                if !plan.isRest {
                    HStack(spacing: 6) { Capsule().fill(Color(hex: 0xC9A95A)).frame(width: 16, height: 3); Text(tr("ساعات عملك", "Your working hours", "Deine Arbeitszeit", "Le tue ore di lavoro")).font(.caption).foregroundStyle(.secondary) }
                }
            }
            .padding(16).panel()
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: ملاحظتك

private struct NotePanel: View {
    let day: Date
    @ObservedObject private var notes = Notes.shared
    @Environment(\.scenePhase) private var phase
    @State private var text = ""
    @FocusState private var typing: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Badge(icon: "note.text")
            TextField(tr("اكتب ملاحظة لهذا اليوم", "Write a note for this day", "Notiz für diesen Tag", "Scrivi una nota per questo giorno"), text: $text, axis: .vertical)
                .lineLimit(1...5).focused($typing).submitLabel(.done).padding(.vertical, 9)
                .onChange(of: text) { _, t in if t.contains("\n") { text = t.replacingOccurrences(of: "\n", with: ""); typing = false } }
                .accessibilityIdentifier("note")
            if typing { Button { typing = false } label: { Image(systemName: "checkmark.circle.fill").font(.title2) }.padding(.top, 6) }
        }
        .padding(.horizontal, 14).padding(.vertical, 9).panel()
        .contentShape(Rectangle())
        .onTapGesture { typing = true }
        .onAppear { text = notes[day] }
        .onChange(of: typing) { _, on in if !on { save() } }
        .onChange(of: phase) { _, p in if p != .active { save() } }
        .onDisappear(perform: save)
    }
    private func save() {
        guard notes[day] != text.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        notes[day] = text
        finish { await Store.shared.schedule() }       // تظهر في ملخص الليلة
    }
}
