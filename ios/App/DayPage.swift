import SwiftUI

// بطاقة اليوم: ورق أبيض مقوّى كدعوات السهرة، تصعد من خلف الحزام وعليها كل ما يخص ذلك اليوم

struct DayPage: View {
    let plan: DayPlan
    /// صفحات الحزام: تُغلق البطاقة وتفتحها
    let away: (Page) -> Void

    @EnvironmentObject private var store: Store
    @ObservedObject private var changes = Changes.shared
    @ObservedObject private var attires = Attires.shared
    @Environment(\.dismiss) private var dismiss
    @State private var over: Page?
    private var isToday: Bool { rome.isDateInToday(plan.date) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                head
                if let c = changes.on(plan.date).last { changed(c) }
                if !plan.isRest { LineList(plan: plan) { over = .end($0) }.modifier(Cascade(turn: 0)); rule }
                facts.modifier(Cascade(turn: 1)); rule
                if !store.crew(plan.date).isEmpty { Mates(plan: plan) { away(.team(plan.date)) }.modifier(Cascade(turn: 2)); rule }
                AirList(plan: plan).modifier(Cascade(turn: 3))
                NoteLine(day: plan.date).modifier(Cascade(turn: 4)); rule
                VStack(spacing: 0) {
                    if !plan.isRest {
                        row(Commute.shared.chosen.icon, tr("الطريق إلى العمل", "Way to work", "Arbeitsweg", "Strada per il lavoro")) { over = .road }.accessibilityIdentifier("card-road")
                        SeamLine(inset: 52, light: true)
                    }
                    row("square.and.arrow.up", tr("شارك هذا اليوم", "Share this day", "Diesen Tag teilen", "Condividi questo giorno")) { Poster.share(day: plan) }
                    if !plan.isRest {
                        SeamLine(inset: 52, light: true)
                        row("scissors", tr("بدلة هذا اليوم", "This day's suit", "Anzug für diesen Tag", "L'abito di questo giorno")) { over = .tailor(plan.kind) }.accessibilityIdentifier("card-look")
                    }
                }
                .modifier(Cascade(turn: 5))
            }
            .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Ink.ink)
        // ما يصعد تحت المقبض يخفت قبل أن يختلط به
        .mask { VStack(spacing: 0) { LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: 30); Rectangle() }.ignoresSafeArea() }
        .background { Paper() }
        .presentationBackground { Paper() }
        .presentationCornerRadius(22)
        .presentationDragIndicator(.visible)
        .environment(\.colorScheme, .light)
        .sheet(item: $over) { p in
            Group {
                switch p {
                case .road: RoadPage()
                case .tailor(let k): TailorPage(kind: k)
                case .end(let s): TapePage(shift: s)
                default: EmptyView()
                }
            }
            .modifier(Tongue()).environment(\.colorScheme, .dark)
        }
    }

    private var rule: some View { Rectangle().fill(Ink.ink.opacity(0.85)).frame(height: 0.8).padding(.vertical, 18).accessibilityHidden(true) }

    private var head: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: -5) {
                Text(relativeDayName(plan.date).firstUp).font(.suit(44, .semi, relativeTo: .largeTitle)).lineLimit(1).minimumScaleFactor(0.6)
                Text((relativeDayName(plan.date) == dayNames[rome.component(.weekday, from: plan.date) - 1] ? "" : dayNames[rome.component(.weekday, from: plan.date) - 1].firstUp + tr(" ", " ", ", ", " ")) + dayMonth(plan.date)).font(.suit(22)).foregroundStyle(Ink.soft)
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Hanging(attire: attires.of(plan), width: 74).frame(height: 104, alignment: .top).clipped()
            DoneButtonLight { dismiss() }
        }
        .padding(.top, 8).padding(.bottom, 14)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func row(_ icon: String, _ title: String, _ go: @escaping () -> Void) -> some View {
        Button { tap(); go() } label: {
            HStack(spacing: 14) {
                Badge(icon: icon, light: true)
                Text(title).font(.suit(22))
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Ink.past)
            }
            .padding(.vertical, 8).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func changed(_ c: Change) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Seam(vertical: true).stroke(Ink.thread, style: Seam.stitch(2.2)).frame(width: 4)
            VStack(alignment: .leading, spacing: -1) {
                Text(tr("الفندق غيّر هذا اليوم", "The hotel changed this day", "Das Hotel hat diesen Tag geändert", "L'hotel ha cambiato questo giorno")).font(.suit(23, .semi)).foregroundStyle(Ink.wine)
                Text(ChangeLine.text(c)).font(.suit(20))
                Text(relativeDayName(c.seen).firstUp + comma + dayMonth(c.seen) + comma + ltr(clockText(c.seen))).font(.suit(17)).foregroundStyle(Ink.soft)
            }
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.bottom, 18)
        .accessibilityElement(children: .combine)
    }

    // الأرقام: ساعات اليوم، والأجر، وزيادة العطلة إن كانت
    @ViewBuilder private var facts: some View {
        if plan.isRest {
            VStack(alignment: .leading, spacing: 0) {
                Text(plan.unknown ? tr("لا جدول لهذا اليوم", "No schedule for this day", "Kein Plan für diesen Tag", "Nessun orario per questo giorno") : tr("يوم لك", "A day for you", "Ein Tag für dich", "Una giornata per te")).font(.suit(28, .semi))
                Text((plan.unknown ? "" : tr("لا نوبات في الجدول. ", "Nothing on the schedule. ", "Keine Schicht im Plan. ", "Nessun turno in orario. ")) + (next ?? "")).font(.suit(21)).foregroundStyle(Ink.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 0) {
                    fact(tr("ساعات العمل", "Working hours", "Arbeitsstunden", "Ore di lavoro"), hoursLabel(plan.hours))
                    Rectangle().fill(Ink.line).frame(width: 1, height: 52).padding(.horizontal, 16)
                    fact(tr("الأجر بعد الضرائب", "Pay after tax", "Verdienst netto", "Paga netta"), euroText(store.earn(plan.hours)))
                }
                if isHoliday(plan.date), let rate = store.slips.last(where: { $0.holiday != nil })?.holiday?.rate {
                    fact(tr("زيادة العطلة قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"), approx(euroText(Int((min(plan.hours, Payslip.contractDay) * rate).rounded()))))
                }
            }
        }
    }
    private func fact(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: -4) { Text(t).font(.suit(18)).foregroundStyle(Ink.soft); Text(v).font(.suit(32, .semi)) }
            .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
    private var next: String? {
        store.days.flatMap(\.intervals).filter { $0.start > plan.date }.min { $0.start < $1.start }.map {
            tr("ترجع إلى العمل ", "Back at work ", "Weiter geht es ", "Torni al lavoro ") + relativeDayName($0.start) + " " + ltr(clockText($0.start)) + "."
        }
    }
}

/// ورق مقوّى، وعليه إطار رفيع مضغوط
struct Paper: View {
    var body: some View {
        LinearGradient(colors: [Color(hex: 0xFDFDFC), Color(hex: 0xF1F2F4)], startPoint: .top, endPoint: .bottom)
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.black.opacity(0.13), lineWidth: 0.8).padding(9).ignoresSafeArea(edges: .bottom) }
            .ignoresSafeArea()
    }
}

struct DoneButtonLight: View {
    let go: () -> Void
    var body: some View {
        Button(action: go) { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.ink).frame(width: 36, height: 36).background(.black.opacity(0.07), in: Circle()).contentShape(Circle()) }
            .buttonStyle(Squeeze(by: 0.9)).accessibilityLabel(tr("إغلاق", "Close", "Schließen", "Chiudi")).accessibilityIdentifier("done")
    }
}

// MARK: خط اليوم

/// محطات اليوم على خيط واحد. ما مضى مخيط بالأحمر وعليه زره، والتالي يعدّ
struct LineList: View {
    let plan: DayPlan
    /// تصحيح وقت النهاية
    let fix: (Interval) -> Void
    @EnvironmentObject private var store: Store
    @ObservedObject private var attires = Attires.shared
    @State private var stops: [Station] = []
    @State private var quiet = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { t in
            let now = Demo.hour == nil ? t.date : Demo.now
            VStack(alignment: .leading, spacing: 0) {
                if stops.isEmpty {
                    ForEach(plan.shifts, id: \.self) { iv in
                        HStack { Text(iv.period.name); Spacer(); Text(ltr(iv.text)) }.font(.suit(22)).frame(minHeight: 48)
                    }
                    .redacted(reason: .placeholder)
                }
                ForEach(Array(stops.enumerated()), id: \.element.id) { i, s in row(s, i, now) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: store.updated + dayKey(plan.date) + plan.ends) {
            quiet = Quiet.on(plan.date)
            stops = await DayLine.build(plan)
        }
    }

    private func row(_ s: Station, _ i: Int, _ now: Date) -> some View {
        let past = s.at <= now
        let next = stops.first { $0.at > now }?.id == s.id && rome.isDateInToday(plan.date)
        // كم مضى من الطريق إلى المحطة التالية
        let part: CGFloat = {
            guard i + 1 < stops.count, now > s.at else { return 0 }
            return CGFloat(min(1, now.timeIntervalSince(s.at) / max(1, stops[i + 1].at.timeIntervalSince(s.at))))
        }()
        return HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 3) {
                ZStack {
                    if past, s.kind != .pause { Stud(cloth: attires.of(plan)?.cloth ?? .black, size: 24) }
                    else {
                        Circle().strokeBorder(next ? Ink.thread : Ink.past.opacity(0.7), style: StrokeStyle(lineWidth: next ? 1.8 : 1.2, dash: next ? [] : [3, 2.6])).frame(width: 26, height: 26)
                        Image(systemName: s.icon).font(.system(size: 11, weight: .semibold)).foregroundStyle(next ? Ink.thread : Ink.soft)
                    }
                }
                .frame(width: 28, height: 28)
                if i + 1 < stops.count {
                    GeometryReader { g in
                        ZStack(alignment: .top) {
                            Seam(vertical: true).stroke(Ink.line, style: Seam.stitch(1.8))
                            Seam(vertical: true).stroke(Ink.thread, style: Seam.stitch(1.8)).mask(alignment: .top) { Rectangle().frame(height: g.size.height * part) }
                        }
                    }
                    .frame(width: 6).frame(minHeight: 14)
                }
            }
            VStack(alignment: .leading, spacing: -3) {
                Text(s.title).font(.suit(22, s.kind == .start || s.kind == .end ? .semi : .medium)).foregroundStyle(past && !next ? Ink.past : Ink.ink)
                if next { Text(tr("بعد \(spanText(s.at.timeIntervalSince(now)))", "in \(spanText(s.at.timeIntervalSince(now)))", "in \(spanText(s.at.timeIntervalSince(now)))", "tra \(spanText(s.at.timeIntervalSince(now)))")).font(.suit(19, .semi)).foregroundStyle(Ink.thread) }
                else if let n = s.note { Text(n).font(.suit(18)).foregroundStyle(Ink.soft) }
                if s.kind == .wake, s.at > now { hush }
                if let iv = s.shift, iv.start <= now { mend(iv) }
            }
            .padding(.top, 0).padding(.bottom, 15)
            Spacer(minLength: 6)
            if s.kind != .pause {
                Text(ltr(clockText(s.at))).font(.suit(27, .semi))
                    .foregroundStyle(s.kind == .wake && quiet || past && !next ? Ink.past : Ink.ink)
                    .strikethrough(s.kind == .wake && quiet)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// انتهيت في وقت غير الجدول: شريط القياس يصحّحه
    private func mend(_ iv: Interval) -> some View {
        Button { tap(); fix(iv) } label: {
            Label { Text(tr("صحّح وقت النهاية", "Correct the end time", "Ende korrigieren", "Correggi l'ora di fine")).font(.suit(18)) } icon: { Image(systemName: "ruler").font(.system(size: 12, weight: .semibold)) }
                .foregroundStyle(Ink.ink).padding(.horizontal, 12).frame(minHeight: 34)
                .background(.black.opacity(0.07), in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(Squeeze()).padding(.top, 8)
        .accessibilityIdentifier(rome.component(.hour, from: iv.start) < 14 ? "mend-1" : "mend-2")
    }

    /// المنبّه يسكت هذا اليوم وحده، وبقية الأيام كما هي
    private var hush: some View {
        Button {
            quiet.toggle()
            tap()
            Quiet.set(plan.date, quiet)
            finish { await Store.shared.schedule() }
        } label: {
            Label { Text(quiet ? tr("لن يرنّ هذا اليوم", "Won't ring this day", "Klingelt an dem Tag nicht", "Quel giorno non suona") : tr("أسكته هذا اليوم فقط", "Mute it this day only", "Nur an dem Tag stumm", "Silenzia solo quel giorno")).font(.suit(18)) }
                icon: { Image(systemName: quiet ? "bell.slash.fill" : "bell.fill").font(.system(size: 12, weight: .semibold)) }
                .foregroundStyle(quiet ? Ink.card : Ink.ink).padding(.horizontal, 12).frame(minHeight: 34)
                .background(quiet ? AnyShapeStyle(Ink.ink) : AnyShapeStyle(.black.opacity(0.07)), in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(Squeeze()).padding(.top, 8)
        .accessibilityIdentifier("hush")
    }
}

// MARK: من معك

private struct Mates: View {
    let plan: DayPlan
    let open: () -> Void
    @EnvironmentObject private var store: Store
    var body: some View {
        let crew = store.crew(plan.date), list = plan.isRest ? crew : crew.filter { $0.shared(plan.intervals) > 0 }
        Button { tap(); open() } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(plan.isRest ? tr("في العمل ذلك اليوم", "Working that day", "An dem Tag im Dienst", "Al lavoro quel giorno") : tr("يعملون معك", "Working with you", "Arbeiten mit dir", "Lavorano con te")).font(.suit(25, .semi))
                    Spacer()
                    Text(loc("\(list.count)")).font(.suit(25, .semi))
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Ink.past)
                }
                if list.isEmpty {
                    Text(tr("لا أحد في وقتك", "Nobody during your hours", "Niemand in deiner Zeit", "Nessuno nel tuo orario")).font(.suit(20)).foregroundStyle(Ink.soft)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 9) {
                            ForEach(list) { m in
                                VStack(spacing: 1) {
                                    NameTag(name: m.name, size: 19)
                                    if !plan.isRest { Text(hoursLabel(m.shared(plan.intervals))).font(.suit(17)).foregroundStyle(Ink.soft) }
                                }
                            }
                        }
                        .padding(.horizontal, 24).padding(.vertical, 3)
                    }
                    .padding(.horizontal, -24)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mates")
    }
}

/// شارة الاسم التي يعلّقها موظفو الفندق: معدن مصقول والاسم محفور
struct NameTag: View {
    let name: String
    var size: CGFloat = 19
    var me = false
    var body: some View {
        Text(name).font(.suit(size, .semi)).foregroundStyle(me ? .white : Color(hex: 0x1B1C20)).lineLimit(1).minimumScaleFactor(0.6)
            .shadow(color: me ? .clear : .white.opacity(0.7), radius: 0, y: 0.8)
            .padding(.horizontal, size * 0.55).padding(.vertical, size * 0.10)
            .frame(minWidth: size * 2.9)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(me ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x3A3B41), Color(hex: 0x0C0C0E)], startPoint: .topLeading, endPoint: .bottomTrailing))
                             : AnyShapeStyle(LinearGradient(stops: [.init(color: Color(hex: 0xFAFAFB), location: 0), .init(color: Color(hex: 0xC4C7CE), location: 0.45), .init(color: Color(hex: 0xE4E6EA), location: 0.62), .init(color: Color(hex: 0xA5A8B1), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(me ? 0.5 : 1), .black.opacity(0.35)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8) }
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1.5)
            }
    }
}

// MARK: الجو

/// الجو في كل ساعة من يومك، وساعات العمل مخيطة تحتها
private struct AirList: View {
    let plan: DayPlan
    private var hours: [(h: Int, air: Air)] {
        let day = rome.startOfDay(for: plan.date)
        return stride(from: 6, through: 22, by: 2).compactMap { h in Weather.air(at: day.addingTimeInterval(Double(h) * 3600 + 60)).map { (h, $0) } }
    }
    var body: some View {
        let l = hours
        if l.count > 3, let lo = l.map(\.air.degrees).min(), let hi = l.map(\.air.degrees).max() {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tr("الجو في العمل", "Weather at work", "Wetter bei der Arbeit", "Meteo al lavoro")).font(.suit(25, .semi))
                    Spacer()
                    Text(tr("من ", "", "", "da ") + ltr("\(lo)°") + tr(" إلى ", " to ", " bis ", " a ") + ltr("\(hi)°")).font(.suit(20)).foregroundStyle(Ink.soft)
                }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(l, id: \.h) { x in
                        let on = plan.intervals.contains { dayHour($0.start, in: plan.date) <= Double(x.h) + 1 && dayHour($0.end, in: plan.date) >= Double(x.h) }
                        VStack(spacing: 3) {
                            Text(loc("\(x.h % 12 == 0 ? 12 : x.h % 12)")).font(.suit(17)).foregroundStyle(Ink.soft)
                            Image(systemName: x.air.icon).symbolRenderingMode(.hierarchical).font(.system(size: 16)).frame(height: 22)
                            Text(x.air.heat).font(.suit(19, .semi))
                            Seam().stroke(on ? Ink.thread : .clear, style: Seam.stitch(2)).frame(height: 3)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)       // من الصباح إلى الليل
                if !plan.isRest {
                    HStack(spacing: 7) { Seam().stroke(Ink.thread, style: Seam.stitch(2)).frame(width: 24, height: 3); Text(tr("ساعات عملك", "Your working hours", "Deine Arbeitszeit", "Le tue ore di lavoro")).font(.suit(17)).foregroundStyle(Ink.soft) }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .combine)
            Rectangle().fill(Ink.ink.opacity(0.85)).frame(height: 0.8).padding(.vertical, 18).accessibilityHidden(true)
        }
    }
}

// MARK: ملاحظتك

private struct NoteLine: View {
    let day: Date
    @ObservedObject private var notes = Notes.shared
    @Environment(\.scenePhase) private var phase
    @State private var text = ""
    @FocusState private var typing: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Badge(icon: "pencil.line", light: true)
            VStack(spacing: 2) {
                TextField("", text: $text, prompt: Text(tr("اكتب ملاحظة لهذا اليوم", "Write a note for this day", "Notiz für diesen Tag", "Scrivi una nota per questo giorno")).foregroundStyle(Ink.past), axis: .vertical)
                    .font(.suit(22)).tint(Ink.thread)
                    .lineLimit(1...5).focused($typing).submitLabel(.done).padding(.top, 5)
                    .onChange(of: text) { _, t in if t.contains("\n") { text = t.replacingOccurrences(of: "\n", with: ""); typing = false } }
                    .accessibilityLabel(tr("ملاحظة", "Note", "Notiz", "Nota")).accessibilityIdentifier("note")
                SeamLine(light: true)
            }
            if typing { Button { typing = false } label: { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Ink.ink) }.padding(.top, 5) }
        }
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
