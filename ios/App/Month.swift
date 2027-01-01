import SwiftUI

// الشهر: علبة أزرار مبطّنة بالمخمل، لكل يوم عمل زر من حجر بدلته، والعروة الفارغة راحة.
// اسحب العلبة يمينًا أو يسارًا لتبدّل الشهر. وتحتها حساب الساعات: الجدول، وما زدته عليه، وحضورك الفعلي، وما حسبه الفندق

struct MonthPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var stays = Stays.shared
    @ObservedObject private var attires = Attires.shared
    @State private var month = MonthPage.first(of: Date())
    @State private var picked = rome.startOfDay(for: Date())
    @State private var ahead = true           // آخر تبديل كان إلى الأمام
    @State private var recap: Tag?
    @State private var mend: Interval?       // نوبة تصحّح وقت نهايتها
    @State private var set = false            // الأزرار في أماكنها
    @Environment(\.accessibilityReduceMotion) private var calm
    private struct Tag: Identifiable { let id: String }

    private static func first(of d: Date) -> Date { rome.date(from: rome.dateComponents([.year, .month], from: d))! }

    private var slip: Payslip? { store.slips.first { $0.date == month } }
    private var bounds: ClosedRange<Date> {
        let now = Self.first(of: Date())
        let all = store.slips.compactMap(\.date) + [store.days.first, store.days.last].compactMap { $0.map { Self.first(of: $0.date) } }
        return min(now, all.min() ?? now)...max(now, all.max() ?? now)
    }

    var body: some View {
        Leaf(title: tr("الشهر", "Month", "Monat", "Mese")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    head
                    box
                    MonthDay(date: picked, plan: plan(picked), slip: store.slips.first { $0.hours(on: picked) != nil }) { mend = $0 }
                        .id(picked).transition(.opacity)
                    MonthTotals(month: month, plans: dates.compactMap(plan), slip: slip)
                    if let s = slip {
                        NoticeBar(icon: "sparkles", title: tr("حصاد الشهر", "Month recap", "Monatsrückblick", "Riepilogo del mese"), line: tr("شاهد شهرك في نصف دقيقة", "Your month in half a minute", "Dein Monat in einer halben Minute", "Il tuo mese in mezzo minuto")) { recap = Tag(id: s.month) }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 34)
            }
            .scrollIndicators(.hidden)
            .sheet(item: $recap) { HarvestPage(month: $0.id).modifier(Tongue()) }
            .sheet(item: $mend) { TapePage(shift: $0).modifier(Tongue()) }
        }
        .onAppear { set = true }
    }

    // MARK: الرأس

    private var head: some View {
        let n = rome.component(.month, from: month)
        let work = max(dates.compactMap(plan).filter { !$0.isRest }.count, slip.map { Int($0.days) } ?? 0)
        return HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: -5) {
                Text(monthNames[n - 1].firstUp).font(.suit(40, .semi, relativeTo: .largeTitle)).foregroundStyle(Ink.chalk)
                Text(loc("\(rome.component(.year, from: month))") + (work > 0 ? comma + tr("أيام العمل \(loc("\(work)"))", "\(work) working days", "\(work) Arbeitstage", "\(work) giorni di lavoro") : "")).font(.suit(21)).foregroundStyle(Ink.ash)
            }
            .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.opacity)
            Spacer()
            arrow("chevron.backward", -1, tr("الشهر السابق", "Previous month", "Voriger Monat", "Mese precedente"))
            arrow("chevron.forward", 1, tr("الشهر التالي", "Next month", "Nächster Monat", "Mese successivo"))
        }
        .padding(.horizontal, 6)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func arrow(_ icon: String, _ step: Int, _ label: String) -> some View {
        let can = bounds.contains(rome.date(byAdding: .month, value: step, to: month)!)
        return Button { go(step) } label: { Cuff(icon: icon).opacity(can ? 1 : 0.35) }
            .buttonStyle(Squeeze(by: 0.9))
            .accessibilityLabel(label).accessibilityIdentifier(step > 0 ? "next-month" : "last-month")
            .disabled(!can)
    }

    private func go(_ step: Int) {
        let to = rome.date(byAdding: .month, value: step, to: month)!
        guard bounds.contains(to) else { return haptic(.warning) }
        tap()
        ahead = step > 0
        withAnimation(.snappy(duration: 0.34)) {
            month = to
            picked = rome.isDate(Date(), equalTo: to, toGranularity: .month) ? rome.startOfDay(for: Date()) : to
        }
    }

    // MARK: العلبة

    private var dates: [Date] {
        rome.range(of: .day, in: .month, for: month)!.map { rome.date(byAdding: .day, value: $0 - 1, to: month)! }
    }
    private func plan(_ d: Date) -> DayPlan? { store.days.first { rome.isDate($0.date, inSameDayAs: d) } }

    private var box: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        return VStack(spacing: 4) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    Text(shortDayNames[(i + 1) % 7].firstUp).font(.suit(16.5)).foregroundStyle(Color(hex: 0x4B4E57)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            studs(columns)
                .id(month)
                .transition(.asymmetric(insertion: .move(edge: ahead ? .trailing : .leading).combined(with: .opacity), removal: .move(edge: ahead ? .leading : .trailing).combined(with: .opacity)))
        }
        .padding(.horizontal, 10).padding(.top, 12).padding(.bottom, 10)
        .background { Picture("velvet") }
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        // حافة العلبة: خشب أسود لامع حول المخمل
        .overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 3).blur(radius: 2).clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous)) }
        .padding(9)
        .background { Satin(shape: RoundedRectangle(cornerRadius: 21, style: .continuous)) }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) * 1.6, abs(v.predictedEndTranslation.width) > 90 else { return }
            go((v.translation.width < 0) == Lang.now.rtl ? -1 : 1)
        })
    }
    private func studs(_ columns: [GridItem]) -> some View {
        let lead = (rome.component(.weekday, from: month) + 5) % 7          // الأسبوع يبدأ الاثنين
        let list = dates
        return LazyVGrid(columns: columns, spacing: 0) {
            ForEach(0..<(lead + list.count), id: \.self) { i in
                if i < lead { Color.clear.frame(height: 58) } else { cell(list[i - lead], i - lead) }
            }
        }
    }

    private func cell(_ d: Date, _ i: Int) -> some View {
        let on = rome.isDate(d, inSameDayAs: picked), today = rome.isDateInToday(d)
        let p = plan(d), counted = slip?.hours(on: d) ?? 0, works = p.map { !$0.isRest } ?? (counted > 0), known = p != nil || slip != nil
        let ink = Color(hex: 0x1A1B1F)
        return Button { tap(.soft); withAnimation(.snappy(duration: 0.22)) { picked = d } } label: {
            VStack(spacing: 2) {
                ZStack {
                    if works { Stud(cloth: p.flatMap { attires.of($0)?.cloth } ?? .black, size: 27).scaleEffect(set || calm || Demo.still ? 1 : 0.2).opacity(set || calm || Demo.still ? 1 : 0).animation(.spring(duration: 0.4, bounce: 0.4).delay(0.12 + Double(i) * 0.012), value: set) }
                    else if known { Hole(width: 14) }
                    if on { Circle().strokeBorder(Ink.thread, style: StrokeStyle(lineWidth: 1.8, dash: [4, 3])).frame(width: 37, height: 37).transition(.scale(scale: 0.8).combined(with: .opacity)) }
                }
                .frame(height: 35)
                Text(loc("\(rome.component(.day, from: d))")).font(.suit(17.5, today || on ? .bold : .medium))
                    .foregroundStyle(today || isHoliday(d) ? Color(hex: 0x9C1420) : ink.opacity(known ? 1 : 0.5))
                    .overlay(alignment: .bottom) { if today { Rectangle().fill(Color(hex: 0x9C1420)).frame(height: 1.4).offset(y: 0) } }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(fullDateLine(d) + (isHoliday(d) ? comma + holidayWord : "") + comma + (p.map { $0.isRest ? restWord : hoursLabel($0.hours) } ?? (counted > 0 ? hoursLabel(counted) : "")))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("month-day-\(rome.component(.day, from: d))")
    }
}

// MARK: اليوم المختار

private struct MonthDay: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var stays = Stays.shared
    let date: Date
    let plan: DayPlan?
    let slip: Payslip?
    let mend: (Interval) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(fullDateLine(date)).font(.suit(26, .semi)).foregroundStyle(Ink.chalk)
                Spacer()
                if isHoliday(date) { Text(holidayWord).font(.suit(20, .semi)).foregroundStyle(Ink.rose) }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
            VStack(spacing: 0) {
                if let p = plan, !p.isRest {
                    ForEach(Array(p.shifts.enumerated()), id: \.offset) { i, iv in
                        if i > 0 { SeamLine() }
                        // نوبة بدأت: المسها فتصحّح وقت نهايتها
                        if iv.start <= Date() {
                            Button { tap(); mend(iv) } label: { shift(iv).contentShape(Rectangle()) }
                                .buttonStyle(Squeeze(by: 0.985)).accessibilityIdentifier("mend-\(i + 1)")
                                .accessibilityHint(tr("صحّح وقت النهاية", "Correct the end time", "Ende korrigieren", "Correggi l'ora di fine"))
                        } else { shift(iv) }
                    }
                    SeamLine()
                    Pair(tr("أجر اليوم", "Day's pay", "Tagesverdienst", "Paga del giorno"), approx(euroText(store.earn(p.hours))))
                    if isHoliday(date), let rate = store.slips.last(where: { $0.holiday != nil })?.holiday?.rate {
                        SeamLine()
                        Pair(tr("زيادة العطلة قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"),
                             approx(euroText(Int((min(p.hours, Payslip.contractDay) * rate).rounded()))))
                    }
                } else if slip == nil {
                    Text(plan == nil ? tr("لا يوجد جدول لهذا اليوم", "No schedule for this day", "Kein Plan für diesen Tag", "Nessun orario per questo giorno") : restWord)
                        .font(.suit(21)).foregroundStyle(Ink.ash)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 13)
                }
                if let h = slip?.hours(on: date) {
                    if plan.map({ !$0.isRest }) ?? false { SeamLine() }
                    Pair(tr("حسبه الفندق", "Counted by the hotel", "Vom Hotel gezählt", "Contato dall'hotel"),
                         h > 0 ? hoursLabel(h) : tr("لا ساعات", "No hours", "Keine Stunden", "Nessuna ora"))
                }
            }
            .padding(.horizontal, 16).panel()
        }
    }

    private func shift(_ iv: Interval) -> some View {
        let stay = stays.stay(for: iv)
        return HStack(spacing: 12) {
            Image(systemName: iv.period.icon).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.ash).frame(width: 22)
            VStack(alignment: .leading, spacing: -3) {
                Text(iv.period.name).font(.suit(22, .semi)).foregroundStyle(Ink.chalk)
                if let s = stay, let text = presence(s) { Text(text).font(.suit(17.5)).foregroundStyle(Ink.ash) }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: -3) {
                Text(ltr(iv.text)).font(.suit(24, .semi)).foregroundStyle(Ink.chalk)
                Text(hoursLabel(iv.hours)).font(.suit(17.5)).foregroundStyle(Ink.ash)
                if iv.extra != 0 { Text(extraText(iv, money: false)).font(.suit(17.5, .semi)).foregroundStyle(Ink.rose) }
            }
            if iv.start <= Date() { Image(systemName: "ruler").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.dim) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    private func presence(_ s: Stay) -> String? {
        func came(_ d: Date) -> String { tr("دخلت ", "in at ", "da ab ", "entrata ") + ltr(clockText(d)) }
        func left(_ d: Date) -> String { tr("خرجت ", "out at ", "weg um ", "uscita ") + ltr(clockText(d)) }
        let parts = [s.came.map(came), s.left.map(left)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: comma).firstUp
    }
}

/// اسم وقيمته على طرفي السطر
struct Pair: View {
    let title: String, value: String
    var note: String?
    init(_ t: String, _ v: String, _ n: String? = nil) { title = t; value = v; note = n }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.suit(21)).foregroundStyle(Ink.ash)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: -4) {
                Text(value).font(.suit(23, .semi)).foregroundStyle(Ink.chalk)
                if let note { Text(note).font(.suit(17.5)).foregroundStyle(Ink.ash) }
            }
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

// MARK: حصيلة الشهر

private struct MonthTotals: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var stays = Stays.shared
    let month: Date
    let plans: [DayPlan]
    let slip: Payslip?
    private static func scheduled(_ l: [Interval]) -> Double { l.reduce(0) { $0 + $1.planned.timeIntervalSince($1.start) / 3600 } }

    var body: some View {
        let now = Date()
        let shifts = plans.flatMap(\.intervals)
        // الجدول كما كتبه الفندق، ثم ما زدته أنت عليه
        let past = shifts.filter { $0.end <= now }, planned = Self.scheduled(shifts), done = Self.scheduled(past)
        let real = past.reduce(0) { $0 + $1.hours }, mended = past.filter { $0.extra != 0 }
        let recorded = stays.all.filter { rome.isDate($0.start, equalTo: month, toGranularity: .month) }.compactMap(\.hours)
        if planned > 0 || slip != nil {
            VStack(alignment: .leading, spacing: 8) {
                Heading(tr("حصيلة الشهر", "Month summary", "Monatsübersicht", "Riepilogo del mese"))
                VStack(spacing: 0) {
                    if planned > 0 {
                        Pair(tr("في الجدول", "Scheduled", "Laut Plan", "Previste"), hoursLabel(done), done < planned ? tr("من ", "of ", "von ", "su ") + hoursLabel(planned) : nil)
                    }
                    if !mended.isEmpty {
                        SeamLine()
                        let n = loc("\(mended.count)"), one = mended.count == 1, more = real >= done
                        Pair(more ? tr("زيادة على الجدول", "Beyond the schedule", "Über dem Plan", "Oltre l'orario") : tr("أقل من الجدول", "Under the schedule", "Unter dem Plan", "Sotto l'orario"), spanText(abs(real - done) * 3600),
                            tr(one ? "في نوبة صحّحتها" : "في \(n) نوبات صحّحتها", "over \(n) corrected shift\(one ? "" : "s")", "in \(n) korrigierten Schicht\(one ? "" : "en")", one ? "in 1 turno corretto" : "in \(n) turni corretti"))
                    }
                    if !recorded.isEmpty {
                        if planned > 0 { SeamLine() }
                        let n = loc("\(recorded.count)"), one = recorded.count == 1
                        Pair(tr("حضورك الفعلي", "Actually there", "Tatsächlich da", "Presenza reale"), hoursLabel(recorded.reduce(0, +)),
                            tr("في \(n) نوبة مسجّلة", "over \(n) recorded shift\(one ? "" : "s")", "in \(n) erfassten Schicht\(one ? "" : "en")", one ? "in 1 turno registrato" : "in \(n) turni registrati"))
                    }
                    if let s = slip {
                        if planned > 0 || !recorded.isEmpty { SeamLine() }
                        let n = loc("\(Int(s.days))")
                        Pair(tr("حسبها الفندق", "Counted by the hotel", "Vom Hotel gezählt", "Contate dall'hotel"), hoursLabel(s.hours),
                            tr("في \(n) يوم عمل", "over \(n) working days", "an \(n) Arbeitstagen", "in \(n) giorni di lavoro"))
                    } else {
                        SeamLine()
                        Pair(tr("ربحت حتى الآن", "Earned so far", "Bisher verdient", "Guadagnato finora"), approx(euroText(store.earn(real))))
                    }
                }
                .padding(.horizontal, 16).panel()
                if slip == nil {
                    Text(tr("المبلغ تقدير بعد الضرائب. الرقم الأكيد يظهر وحده حين يصدر كشف الراتب.",
                            "The amount is an estimate after tax. The exact figure appears by itself once the payslip is out.",
                            "Der Betrag ist eine Schätzung nach Steuern. Die genaue Zahl erscheint von selbst, sobald die Lohnabrechnung da ist.",
                            "L'importo è una stima al netto delle tasse. La cifra esatta appare da sola quando esce la busta paga."))
                        .font(.suit(18)).foregroundStyle(Ink.ash).padding(.horizontal, 6)
                }
            }
        }
    }
}

private var holidayWord: String { tr("عطلة رسمية", "Public holiday", "Feiertag", "Festivo") }
