import SwiftUI

// MARK: الشهر
// الشهر كله في نظرة: تحت كل يوم «خط اليوم» مصغّرًا، فيظهر الصباح والمساء وطول العمل.
// ثم ثلاث حسابات للساعات جنبًا إلى جنب: الجدول، وحضورك الفعلي، وما حسبه الفندق في كشف الراتب.

struct MonthView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var stays = Stays.shared
    @State private var month = MonthView.first(of: Date())
    @State private var picked = rome.startOfDay(for: Date())

    private static func first(of d: Date) -> Date { rome.date(from: rome.dateComponents([.year, .month], from: d))! }

    private var slip: Payslip? { store.slips.first { $0.date == month } }
    private var bounds: ClosedRange<Date> {
        let now = Self.first(of: Date())
        let all = store.slips.compactMap(\.date) + [store.days.first, store.days.last].compactMap { $0.map { Self.first(of: $0.date) } }
        return min(now, all.min() ?? now)...max(now, all.max() ?? now)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    grid.padding(.horizontal, 12)
                    MonthDay(date: picked, plan: plan(picked), slip: store.slips.first { $0.hours(on: picked) != nil })
                        .padding(.horizontal, 16)
                    MonthTotals(month: month, plans: dates.compactMap(plan), slip: slip)
                        .padding(.horizontal, 16)
                    if let s = slip ?? store.slips.last {
                        SlipCard(slip: s, latest: slip == nil).padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 28)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(monthNames[rome.component(.month, from: month) - 1].firstUp + " " + loc("\(rome.component(.year, from: month))"))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    arrow("chevron.backward", -1, tr("الشهر السابق", "Previous month", "Voriger Monat", "Mese precedente"))
                    arrow("chevron.forward", 1, tr("الشهر التالي", "Next month", "Nächster Monat", "Mese successivo"))
                }
            }
        }
    }

    private func arrow(_ icon: String, _ step: Int, _ label: String) -> some View {
        let to = rome.date(byAdding: .month, value: step, to: month)!
        return Button { go(to) } label: { Image(systemName: icon) }
            .accessibilityLabel(label)
            .disabled(!bounds.contains(to))
    }

    private func go(_ to: Date) {
        month = to
        picked = rome.isDate(Date(), equalTo: to, toGranularity: .month) ? rome.startOfDay(for: Date()) : to
    }

    // MARK: الشبكة

    private var dates: [Date] {
        rome.range(of: .day, in: .month, for: month)!.map { rome.date(byAdding: .day, value: $0 - 1, to: month)! }
    }
    private func plan(_ d: Date) -> DayPlan? { store.days.first { rome.isDate($0.date, inSameDayAs: d) } }

    private var grid: some View {
        let lead = (rome.component(.weekday, from: month) + 5) % 7          // الأسبوع يبدأ الاثنين
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(shortDayNames[(i + 1) % 7])
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<(lead + dates.count), id: \.self) { i in
                    if i < lead { Color.clear.frame(height: 52) } else { cell(dates[i - lead]) }
                }
            }
        }
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func cell(_ d: Date) -> some View {
        let on = rome.isDate(d, inSameDayAs: picked), today = rome.isDateInToday(d)
        let p = plan(d), counted = slip?.hours(on: d) ?? 0
        return Button { picked = d } label: {
            VStack(spacing: 5) {
                Text(loc("\(rome.component(.day, from: d))"))
                    .font(.system(.body, design: .rounded).weight(today ? .heavy : .medium))
                    .foregroundStyle(on ? .white : today ? .green : isHoliday(d) ? .red : .primary)
                Group {
                    if let p, !p.isRest {
                        MiniDay(intervals: p.intervals, day: d, tint: on ? .white : nil)
                    } else if counted > 0 {
                        Text(hoursText(counted)).font(.caption2.monospacedDigit()).foregroundStyle(on ? .white : .secondary)
                    } else {
                        Color.clear
                    }
                }
                .frame(height: 12)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(on ? Color.green : .clear, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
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
                        row(tr("في الجدول", "Scheduled", "Laut Plan", "Da orario"), hoursLabel(done), done < planned ? tr("من ", "of ", "von ", "su ") + hoursLabel(planned) : nil)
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

private func daysText(_ n: Int) -> String {
    guard Lang.now == .ar else { return "\(n)" + tr("", n == 1 ? " day" : " days", n == 1 ? " Tag" : " Tage", n == 1 ? " giorno" : " giorni") }
    switch n {
    case 1: return "يوم"
    case 2: return "يومان"
    case 3...10: return loc("\(n)") + " أيام"
    default: return loc("\(n)") + " يومًا"
    }
}

// MARK: كشف الراتب

private struct SlipCard: View {
    let slip: Payslip
    let latest: Bool

    var body: some View {
        let name = slip.date.map { monthNames[rome.component(.month, from: $0) - 1] } ?? ""
        VStack(alignment: .leading, spacing: 10) {
            Text(latest ? tr("آخر كشف راتب، \(name)", "Latest payslip, \(name)", "Letzte Lohnabrechnung, \(name)", "Ultima busta paga, \(name)")
                        : tr("كشف الراتب", "Payslip", "Lohnabrechnung", "Busta paga")).font(.title3.weight(.bold)).padding(.horizontal, 4)
            Panel {
                HStack(alignment: .firstTextBaseline) {
                    Text(tr("الصافي", "Net", "Netto", "Netto")).foregroundStyle(.secondary)
                    Spacer()
                    (Text(loc("\(Int(slip.net.rounded()))")).font(.system(size: 34, weight: .bold, design: .rounded)) + Text(euroMark).font(.headline))
                        .foregroundStyle(.green)
                }
                .padding(14)
                if let b = slip.balance {
                    Divider().padding(.leading, 14)
                    let h = hoursLabel(abs(b))
                    row(balanceTitle, b == 0 ? tr("متعادل", "Even", "Ausgeglichen", "In pari")
                        : b < 0 ? tr("عليك \(h)", "You owe \(h)", "Du schuldest \(h)", "Devi \(h)") : tr("لك \(h)", "\(h) in your favour", "\(h) Guthaben", "\(h) a credito"), b < 0 ? .red : .green)
                }
                Divider().padding(.leading, 14)
                row(tr("إجازات باقية", "Leave remaining", "Resturlaub", "Ferie residue"),
                    hoursLabel(slip.leaveHours) + comma + approx(daysText(Int((slip.leaveHours / Payslip.contractDay).rounded(.down)))), .primary)
                if let h = slip.holiday {
                    Divider().padding(.leading, 14)
                    row(tr("زيادة العطل قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"), euroText(Int(h.amount.rounded())), .primary)
                }
            }
        }
    }

    private func row(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Text(value).font(.system(.body, design: .rounded).weight(.semibold)).foregroundStyle(color)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}
