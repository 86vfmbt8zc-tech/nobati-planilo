import SwiftUI

// MARK: الشهر
// الشهر كله في نظرة: تحت كل يوم «خط اليوم» مصغّرًا، فيظهر الصباح والمساء وطول العمل.
// اسحب الشبكة يمينًا أو يسارًا لتبدّل الشهر. وتحتها ثلاث حسابات للساعات: الجدول، وحضورك الفعلي، وما حسبه الفندق

struct MonthPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var stays = Stays.shared
    @State private var month = MonthPage.first(of: Date())
    @State private var picked = rome.startOfDay(for: Date())
    @State private var ahead = true           // آخر تبديل كان إلى الأمام
    @State private var recap: String?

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
                VStack(alignment: .leading, spacing: 18) {
                    head.padding(.horizontal, 16)
                    grid.padding(.horizontal, 16)
                    MonthDay(date: picked, plan: plan(picked), slip: store.slips.first { $0.hours(on: picked) != nil })
                        .padding(.horizontal, 16)
                        .id(picked).transition(.opacity)
                    MonthTotals(month: month, plans: dates.compactMap(plan), slip: slip)
                        .padding(.horizontal, 16)
                    if let s = slip {
                        NoticeBar(icon: "sparkles", title: tr("حصاد الشهر", "Month recap", "Monatsrückblick", "Riepilogo del mese"), line: tr("شاهد شهرك في نصف دقيقة", "Your month in half a minute", "Dein Monat in einer halben Minute", "Il tuo mese in mezzo minuto"), hue: .green) { recap = s.month }
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 10).padding(.bottom, 28)
            }
            .sheet(item: Binding(get: { recap.map { Tag(id: $0) } }, set: { recap = $0?.id })) { HarvestPage(month: $0.id).modifier(Tongue()) }
        }
    }
    private struct Tag: Identifiable { let id: String }

    // MARK: الرأس

    private var head: some View {
        let n = rome.component(.month, from: month)
        let work = max(dates.compactMap(plan).filter { !$0.isRest }.count, slip.map { Int($0.days) } ?? 0)
        return ZStack(alignment: .top) {
            DayScene(art: n <= 3 || n == 12 ? "dawn" : n <= 6 ? "whole" : n <= 9 ? "lake" : "dusk", tone: (n <= 3 || n == 12 ? Hue.navy : n <= 6 ? .green : n <= 9 ? .petrol : .graphite).tone, veil: 0.99, lift: -0.17)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(monthNames[n - 1].firstUp).font(.kufi(32, relativeTo: .title)).foregroundStyle(Ink.gilt)
                    Text(loc("\(rome.component(.year, from: month))") + (work > 0 ? comma + tr("أيام العمل \(loc("\(work)"))", "\(work) working days", "\(work) Arbeitstage", "\(work) giorni di lavoro") : "")).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.92))
                }
                .contentTransition(.opacity)
                Spacer()
                HStack(spacing: 8) {
                    arrow("chevron.backward", -1, tr("الشهر السابق", "Previous month", "Voriger Monat", "Mese precedente"))
                    arrow("chevron.forward", 1, tr("الشهر التالي", "Next month", "Nächster Monat", "Mese successivo"))
                }
            }
            .padding(16)
        }
        .frame(height: 172)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func arrow(_ icon: String, _ step: Int, _ label: String) -> some View {
        let can = bounds.contains(rome.date(byAdding: .month, value: step, to: month)!)
        return Button { go(step) } label: {
            Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(Ink.pale.opacity(can ? 1 : 0.35)).frame(width: 40, height: 40).background(.white.opacity(can ? 0.16 : 0.07), in: Circle())
        }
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

    // MARK: الشبكة

    private var dates: [Date] {
        rome.range(of: .day, in: .month, for: month)!.map { rome.date(byAdding: .day, value: $0 - 1, to: month)! }
    }
    private func plan(_ d: Date) -> DayPlan? { store.days.first { rome.isDate($0.date, inSameDayAs: d) } }

    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(shortDayNames[(i + 1) % 7]).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            weeks(columns)
                .id(month)
                .transition(.asymmetric(insertion: .move(edge: ahead ? .trailing : .leading).combined(with: .opacity), removal: .move(edge: ahead ? .leading : .trailing).combined(with: .opacity)))
        }
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
            let dx = v.predictedEndTranslation.width, dy = v.predictedEndTranslation.height
            guard abs(dx) > 60, abs(dx) > abs(dy) * 1.6 else { return }
            go((Lang.now.rtl ? dx > 0 : dx < 0) ? 1 : -1)
        })
    }
    private func weeks(_ columns: [GridItem]) -> some View {
        let lead = (rome.component(.weekday, from: month) + 5) % 7          // الأسبوع يبدأ الاثنين
        let list = dates
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(0..<(lead + list.count), id: \.self) { i in
                if i < lead { Color.clear.frame(height: 52) } else { cell(list[i - lead]) }
            }
        }
    }

    private func cell(_ d: Date) -> some View {
        let on = rome.isDate(d, inSameDayAs: picked), today = rome.isDateInToday(d)
        let p = plan(d), counted = slip?.hours(on: d) ?? 0
        return Button { tap(.soft); withAnimation(.snappy(duration: 0.22)) { picked = d } } label: {
            VStack(spacing: 5) {
                Text(loc("\(rome.component(.day, from: d))"))
                    .font(.system(.body, design: .rounded).weight(today ? .heavy : .medium))
                    .foregroundStyle(on ? Ink.gilt : today ? .accentColor : isHoliday(d) ? .red : .primary)
                Group {
                    if let p, !p.isRest {
                        MiniDay(intervals: p.intervals, day: d, tint: on ? .white : nil)
                    } else if counted > 0 {
                        Text(hoursText(counted)).font(.caption2.monospacedDigit()).foregroundStyle(on ? .white : .secondary)
                    } else if p?.isRest == true {
                        Image(systemName: "leaf.fill").font(.system(size: 8)).foregroundStyle(on ? .white : Color(.systemGray3))
                    } else {
                        Color.clear
                    }
                }
                .frame(height: 12)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background { if on { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Hue.petrol.tone.top.color).transition(.scale(scale: 0.8).combined(with: .opacity)) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(fullDateLine(d) + (isHoliday(d) ? comma + holidayWord : "") + comma + (p.map { $0.isRest ? restWord : hoursLabel($0.hours) } ?? ""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// «خط اليوم» مصغّرًا: من السادسة صباحًا (يسار) إلى منتصف الليل (يمين)
struct MiniDay: View {
    let intervals: [Interval]
    let day: Date
    var tint: Color?

    var body: some View {
        Canvas { ctx, size in
            let y = size.height / 2 - 2.5
            func x(_ h: Double) -> CGFloat { size.width * min(1, max(0, (h - 5) / 19)) }
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: y, width: size.width, height: 5), cornerRadius: 2.5),
                     with: .color((tint ?? Color(.systemGray3)).opacity(tint == nil ? 0.45 : 0.3)))
            for iv in intervals {
                let a = x(dayHour(iv.start, in: day)), b = x(dayHour(iv.end, in: day))
                ctx.fill(Path(roundedRect: CGRect(x: a, y: y, width: max(5, b - a), height: 5), cornerRadius: 2.5),
                         with: .color(tint ?? iv.period.color))
            }
        }
        .padding(.horizontal, 5)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: اليوم المختار

private struct MonthDay: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var stays = Stays.shared
    let date: Date
    let plan: DayPlan?
    let slip: Payslip?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(fullDateLine(date)).font(.title3.weight(.bold))
                Spacer()
                if isHoliday(date) { Text(holidayWord).font(.subheadline.weight(.semibold)).foregroundStyle(.red) }
            }
            .padding(.horizontal, 4)
            Panel {
                if let p = plan, !p.isRest {
                    ForEach(Array(p.intervals.enumerated()), id: \.offset) { i, iv in
                        if i > 0 { Divider().padding(.leading, 14) }
                        shift(iv)
                    }
                    Divider().padding(.leading, 14)
                    line(tr("أجر اليوم", "Day's pay", "Tagesverdienst", "Paga del giorno"), approx(euroText(store.earn(p.hours))))
                    if isHoliday(date), let rate = store.slips.last(where: { $0.holiday != nil })?.holiday?.rate {
                        Divider().padding(.leading, 14)
                        line(tr("زيادة العطلة قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"),
                             approx(euroText(Int((min(p.hours, Payslip.contractDay) * rate).rounded()))))
                    }
                } else if slip == nil {
                    Text(plan == nil ? tr("لا يوجد جدول لهذا اليوم", "No schedule for this day", "Kein Plan für diesen Tag", "Nessun orario per questo giorno") : restWord)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                if let h = slip?.hours(on: date) {
                    if plan.map({ !$0.isRest }) ?? false { Divider().padding(.leading, 14) }
                    line(tr("حسبه الفندق", "Counted by the hotel", "Vom Hotel gezählt", "Contato dall'hotel"),
                         h > 0 ? hoursLabel(h) : tr("لا ساعات", "No hours", "Keine Stunden", "Nessuna ora"))
                }
            }
        }
    }

    private func shift(_ iv: Interval) -> some View {
        let stay = stays.stay(for: iv)
        return HStack(spacing: 12) {
            Image(systemName: iv.period.icon).foregroundStyle(iv.period.color).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(iv.period.name).font(.headline)
                if let s = stay, let text = presence(s) {
                    Text(text).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(ltr(iv.text)).font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit()
                Text(hoursLabel(iv.hours)).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }

    private func presence(_ s: Stay) -> String? {
        func came(_ d: Date) -> String { tr("دخلت ", "in at ", "da ab ", "entrata ") + ltr(clockText(d)) }
        func left(_ d: Date) -> String { tr("خرجت ", "out at ", "weg um ", "uscita ") + ltr(clockText(d)) }
        let parts = [s.came.map(came), s.left.map(left)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: comma).firstUp
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).font(.system(.body, design: .rounded).weight(.semibold))
        }
        .padding(.horizontal, 14)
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

    var body: some View {
        let now = Date()
        let shifts = plans.flatMap(\.intervals)
        let planned = shifts.reduce(0) { $0 + $1.hours }
        let done = shifts.filter { $0.end <= now }.reduce(0) { $0 + $1.hours }
        let recorded = stays.all.filter { rome.isDate($0.start, equalTo: month, toGranularity: .month) }.compactMap(\.hours)
        if planned > 0 || slip != nil {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("حصيلة الشهر", "Month summary", "Monatsübersicht", "Riepilogo del mese")).font(.title3.weight(.bold)).padding(.horizontal, 4)
                Panel {
                    if planned > 0 {
                        row(tr("في الجدول", "Scheduled", "Laut Plan", "Previste"), hoursLabel(done), done < planned ? tr("من ", "of ", "von ", "su ") + hoursLabel(planned) : nil)
                    }
                    if !recorded.isEmpty {
                        Divider().padding(.leading, 14)
                        let n = loc("\(recorded.count)"), one = recorded.count == 1
                        row(tr("حضورك الفعلي", "Actually there", "Tatsächlich da", "Presenza reale"), hoursLabel(recorded.reduce(0, +)),
                            tr("في \(n) نوبة مسجّلة", "over \(n) recorded shift\(one ? "" : "s")", "in \(n) erfassten Schicht\(one ? "" : "en")", one ? "in 1 turno registrato" : "in \(n) turni registrati"))
                    }
                    if let s = slip {
                        if planned > 0 || !recorded.isEmpty { Divider().padding(.leading, 14) }
                        let n = loc("\(Int(s.days))")
                        row(tr("حسبها الفندق", "Counted by the hotel", "Vom Hotel gezählt", "Contate dall'hotel"), hoursLabel(s.hours),
                            tr("في \(n) يوم عمل", "over \(n) working days", "an \(n) Arbeitstagen", "in \(n) giorni di lavoro"))
                    } else {
                        Divider().padding(.leading, 14)
                        row(tr("ربحت حتى الآن", "Earned so far", "Bisher verdient", "Guadagnato finora"), approx(euroText(store.earn(done))), nil)
                    }
                }
                if slip == nil {
                    Text(tr("المبلغ تقدير بعد الضرائب. الرقم الأكيد يظهر وحده حين يصدر كشف الراتب.",
                            "The amount is an estimate after tax. The exact figure appears by itself once the payslip is out.",
                            "Der Betrag ist eine Schätzung nach Steuern. Die genaue Zahl erscheint von selbst, sobald die Lohnabrechnung da ist.",
                            "L'importo è una stima al netto delle tasse. La cifra esatta appare da sola quando esce la busta paga."))
                        .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                }
            }
        }
    }

    private func row(_ title: String, _ value: String, _ note: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).font(.system(.body, design: .rounded).weight(.semibold))
                if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

private var holidayWord: String { tr("عطلة رسمية", "Public holiday", "Feiertag", "Festivo") }
