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
            .navigationTitle(monthNames[rome.component(.month, from: month) - 1] + " " + loc("\(rome.component(.year, from: month))"))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    arrow("chevron.backward", -1, "الشهر السابق")
                    arrow("chevron.forward", 1, "الشهر التالي")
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
        .accessibilityLabel(fullDateLine(d) + (isHoliday(d) ? "، عطلة رسمية" : "") + "، " + (p.map { $0.isRest ? "راحة" : hoursText($0.hours) + " ساعة" } ?? ""))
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
                if isHoliday(date) { Text("عطلة رسمية").font(.subheadline.weight(.semibold)).foregroundStyle(.red) }
            }
            .padding(.horizontal, 4)
            Panel {
                if let p = plan, !p.isRest {
                    ForEach(Array(p.intervals.enumerated()), id: \.offset) { i, iv in
                        if i > 0 { Divider().padding(.leading, 14) }
                        shift(iv)
                    }
                    Divider().padding(.leading, 14)
                    line("أجر اليوم", "نحو " + loc("\(store.earn(p.hours))") + " يورو")
                    if isHoliday(date), let rate = store.slips.last(where: { $0.holiday != nil })?.holiday?.rate {
                        Divider().padding(.leading, 14)
                        line("زيادة العطلة قبل الضرائب", "نحو " + loc("\(Int((min(p.hours, Payslip.contractDay) * rate).rounded()))") + " يورو")
                    }
                } else if slip == nil {
                    Text(plan == nil ? "لا يوجد جدول لهذا اليوم" : "راحة")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                if let h = slip?.hours(on: date) {
                    if plan.map({ !$0.isRest }) ?? false { Divider().padding(.leading, 14) }
                    line("حسبه الفندق", h > 0 ? hoursText(h) + " ساعة" : "لا ساعات")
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
                Text(hoursText(iv.hours) + " ساعة").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }

    private func presence(_ s: Stay) -> String? {
        switch (s.came, s.left) {
        case let (c?, l?): return "دخلت " + ltr(clockText(c)) + "، خرجت " + ltr(clockText(l))
        case let (c?, nil): return "دخلت " + ltr(clockText(c))
        case let (nil, l?): return "خرجت " + ltr(clockText(l))
        default: return nil
        }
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
                Text("حصيلة الشهر").font(.title3.weight(.bold)).padding(.horizontal, 4)
                Panel {
                    if planned > 0 {
                        row("في الجدول", hours(done), done < planned ? "من " + hours(planned) : nil)
                    }
                    if !recorded.isEmpty {
                        Divider().padding(.leading, 14)
                        row("حضورك الفعلي", hours(recorded.reduce(0, +)), "في " + loc("\(recorded.count)") + " نوبة مسجّلة")
                    }
                    if let s = slip {
                        if planned > 0 || !recorded.isEmpty { Divider().padding(.leading, 14) }
                        row("حسبها الفندق", hours(s.hours), "في " + loc("\(Int(s.days))") + " يوم عمل")
                    } else {
                        Divider().padding(.leading, 14)
                        row("ربحت حتى الآن", "نحو " + loc("\(store.earn(done))") + " يورو", nil)
                    }
                }
                if slip == nil {
                    Text("المبلغ تقدير بعد الضرائب. الرقم الأكيد يظهر وحده حين يصدر كشف الراتب.")
                        .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                }
            }
        }
    }

    private func hours(_ h: Double) -> String { hoursText(h) + " ساعة" }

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

private func daysText(_ n: Int) -> String {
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
            Text(latest ? "آخر كشف راتب، " + name : "كشف الراتب").font(.title3.weight(.bold)).padding(.horizontal, 4)
            Panel {
                HStack(alignment: .firstTextBaseline) {
                    Text("الصافي").foregroundStyle(.secondary)
                    Spacer()
                    (Text(loc("\(Int(slip.net.rounded()))")).font(.system(size: 34, weight: .bold, design: .rounded)) + Text(" يورو").font(.headline))
                        .foregroundStyle(.green)
                }
                .padding(14)
                if let b = slip.balance {
                    Divider().padding(.leading, 14)
                    row("رصيد الساعات", b == 0 ? "متعادل" : (b < 0 ? "عليك " : "لك ") + hoursText(abs(b)) + " ساعة", b < 0 ? .red : .green)
                }
                Divider().padding(.leading, 14)
                row("إجازات باقية", hoursText(slip.leaveHours) + " ساعة، نحو " + daysText(Int((slip.leaveHours / Payslip.contractDay).rounded(.down))), .primary)
                if let h = slip.holiday {
                    Divider().padding(.leading, 14)
                    row("زيادة العطل قبل الضرائب", loc("\(Int(h.amount.rounded()))") + " يورو", .primary)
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
