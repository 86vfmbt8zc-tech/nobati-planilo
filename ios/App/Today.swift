import SwiftUI

// MARK: اليوم
// صفحة واحدة تجيب على ثلاثة أسئلة بالترتيب: أين أنا من يومي؟ ما هي نوباتي؟ كم ربحت؟

struct TodayView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var commute = Commute.shared
    @State private var picked: Date?

    private var days: [DayPlan] { store.weekDays(0) + store.weekDays(1) }

    var body: some View {
        let days = self.days
        let plan = days.first { d in picked.map { rome.isDate(d.date, inSameDayAs: $0) } ?? false } ?? days[0]
        let isToday = rome.isDateInToday(plan.date)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(dateLine(plan.date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                    if let a = store.alert {
                        AlertBanner(text: a).padding(.horizontal, 16)
                    }
                    if !store.shiftsState.isEmpty {
                        TeamKeyCard(bad: store.shiftsState == "badkey", title: tr("أدخل مفتاح الفريق لعرض نوباتك", "Enter the team key to see your shifts", "Team-Schlüssel eingeben, um deine Schichten zu sehen", "Inserisci la chiave del team per vedere i tuoi turni"))
                            .padding(.horizontal, 16)
                    }
                    DayStrip(days: days, selected: plan.date) { picked = $0 }
                    TimelineView(.periodic(from: .now, by: 20)) { ctx in
                        DayDetail(plan: plan, now: ctx.date, isToday: isToday,
                                  trip: commute.onTheWay || commute.arrivedFor == commute.next?.start ? nil : commute.next)
                    }
                    .padding(.horizontal, 16)
                    if isToday, let r = commute.routes {
                        RouteCard(routes: r)
                            .padding(.horizontal, 16)
                            .padding(.top, 6)
                    }
                    WeekSummary()
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                }
                .padding(.bottom, 28)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(relativeDayName(plan.date).firstUp)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if store.loading {
                        ProgressView()
                    } else if !isToday {
                        Button(todayWord.firstUp) { picked = nil }
                    }
                }
            }
            // المكان يتجدّد كل دقيقة ما دامت الصفحة أمامك
            .task {
                while !Task.isCancelled {
                    if UIApplication.shared.applicationState == .active { commute.locateNow() }
                    try? await Task.sleep(nanoseconds: 60_000_000_000)
                }
            }
        }
    }

    private func dateLine(_ d: Date) -> String {
        let wd = dayNames[rome.component(.weekday, from: d) - 1]
        // العنوان الكبير يحمل اسم اليوم إذا لم يكن اليوم أو غدًا، فلا نكرره
        if rome.isDateInToday(d) || rome.isDateInTomorrow(d) { return (wd + tr(" ", " ", ", ", " ") + dayMonth(d)).firstUp }
        return dayMonth(d)
    }
}

func arriveText(_ d: Date) -> String {
    let at = ltr(clockText(d))
    return tr("تصل \(at)", "arrive \(at)", "Ankunft \(at)", "arrivi \(at)")
}
func earlyText(_ minutes: Int) -> String {
    let m = minutesText(minutes)
    return tr("تصل قبل النوبة بـ \(m)", "you'll be \(m) early", "du bist \(m) vor Beginn da", "arrivi \(m) prima del turno")
}
func lateText(_ minutes: Int) -> String {
    let m = minutesText(minutes)
    return tr("ستتأخر \(m)", "you'll be \(m) late", "du kommst \(m) zu spät", "farai \(m) di ritardo")
}
var balanceTitle: String { tr("رصيد الساعات", "Hours balance", "Stundenkonto", "Banca ore") }

// MARK: تفاصيل اليوم المختار

private struct DayDetail: View {
    @EnvironmentObject var store: Store
    let plan: DayPlan
    let now: Date
    let isToday: Bool
    let trip: Commute.Plan?

    private enum Moment {
        case working(Interval)
        case waiting(Interval)
        case finished
        case planned
    }

    private var shifts: [Interval] { plan.intervals.sorted { $0.start < $1.start } }

    private var moment: Moment {
        guard isToday else { return .planned }
        if let cur = shifts.first(where: { $0.start <= now && $0.end > now }) { return .working(cur) }
        if let next = shifts.first(where: { $0.start > now }) { return .waiting(next) }
        return .finished
    }

    var body: some View {
        VStack(spacing: 18) {
            if plan.isRest {
                rest
            } else {
                DayArc(intervals: shifts, day: plan.date, now: isToday ? now : nil)
                    .aspectRatio(1.85, contentMode: .fit)
                    .frame(maxWidth: 380)
                    .overlay(alignment: .bottom) { center }
                    .frame(maxWidth: .infinity)
                Panel {
                    if let t = trip, t.start > now, rome.isDate(t.start, inSameDayAs: plan.date) {
                        leaveRow(t)
                        Divider().padding(.leading, 66)
                    }
                    ForEach(Array(shifts.enumerated()), id: \.offset) { _, iv in
                        shiftRow(iv)
                        Divider().padding(.leading, 66)
                    }
                    moneyRow
                }
            }
        }
    }

    // MARK: وسط القوس

    @ViewBuilder private var center: some View {
        VStack(spacing: 4) {
            switch moment {
            case .working(let iv):
                countdown(to: iv.end)
                Text(tr("حتى نهاية \(iv.period.shift)", "until the \(iv.period.shift) ends", "bis Ende der \(iv.period.shift)", "alla fine del \(iv.period.shift)"))
            case .waiting(let iv):
                countdown(to: iv.start)
                Text(shifts.first?.start == iv.start
                     ? tr("حتى بداية \(iv.period.shift)", "until the \(iv.period.shift) starts", "bis Beginn der \(iv.period.shift)", "all'inizio del \(iv.period.shift)")
                     : tr("راحة حتى \(iv.period.shift)", "break until the \(iv.period.shift)", "Pause bis zur \(iv.period.shift)", "pausa fino al \(iv.period.shift)"))
            case .finished:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.green)
                    .padding(.bottom, 2)
                Text(tr("انتهى عمل اليوم", "Done for today", "Feierabend für heute", "Per oggi hai finito"))
            case .planned:
                (Text(loc("\(store.earn(plan.hours))")).font(.system(size: 46, weight: .bold, design: .rounded))
                    + Text(euroMark).font(.title3.weight(.semibold)))
                    .foregroundStyle(.primary)
                Text(tr("\(hoursText(plan.hours)) ساعة عمل", "\(hoursLabel(plan.hours)) of work", "\(hoursLabel(plan.hours)) Arbeit", "\(hoursLabel(plan.hours)) di lavoro"))
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }

    private func countdown(to end: Date) -> some View {
        Text(timerInterval: min(now, end)...end, countsDown: true, showsHours: true)
            .font(.system(size: 46, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: الصفوف

    private func badge(_ icon: String, _ color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 40, height: 40)
            .background(color.opacity(0.16), in: Circle())
    }

    private func bigTime(_ text: String) -> some View {
        Text(ltr(text))
            .font(.system(.title3, design: .rounded).weight(.semibold))
            .monospacedDigit()
    }

    private func shiftRow(_ iv: Interval) -> some View {
        HStack(spacing: 12) {
            badge(iv.period.icon, iv.period.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(iv.period.name).font(.headline)
                status(iv)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                bigTime(iv.text)
                Text(hoursLabel(iv.hours))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func status(_ iv: Interval) -> some View {
        if isToday {
            if iv.end <= now {
                Label(tr("انتهت", "Finished", "Beendet", "Finito"), systemImage: "checkmark")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if iv.start <= now {
                Text(tr("جارية الآن", "Running now", "Läuft gerade", "In corso"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
            } else {
                let left = spanText(iv.start.timeIntervalSince(now))
                Text(tr("تبدأ بعد \(left)", "Starts in \(left)", "Beginnt in \(left)", "Inizia tra \(left)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func leaveRow(_ t: Commute.Plan) -> some View {
        let late = t.leave <= now
        let margin = Int((t.start.timeIntervalSince(now) - t.seconds) / 60)
        let road = minutesText(t.minutes) + " " + t.by.how
        let result: String
        if !late {
            result = arriveText(t.arrive)
        } else if margin > 0 {
            result = earlyText(margin)
        } else {
            result = lateText(max(1, -margin))
        }
        return HStack(spacing: 12) {
            badge(t.by.icon, late ? .red : .green)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.fromHome ? tr("اخرج من البيت", "Leave home", "Von zu Hause los", "Esci di casa")
                                : tr("انطلق من موقعك الحالي", "Set off from where you are", "Von deinem Standort los", "Parti da dove sei")).font(.headline)
                Text(road + comma + result)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let sky = t.sky {
                    Label(sky.text, systemImage: sky.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.cyan)
                }
            }
            Spacer(minLength: 8)
            if late {
                Text(tr("الآن", "Now", "Jetzt", "Ora"))
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(.red)
            } else {
                bigTime(clockText(t.leave))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    // المبلغ يتوزع على ساعات اليوم كلها، فلا يختلف مجموع النوبتين عن أجر اليوم
    private var moneyRow: some View {
        let total = store.earn(plan.hours)
        let worked = isToday ? shifts.reduce(0.0) { $0 + max(0, min(now, $1.end).timeIntervalSince($1.start)) } / 3600 : 0
        let soFar = plan.hours > 0 ? Double(total) * min(1, worked / plan.hours) : 0
        let running = worked > 0 && soFar < Double(total)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(worked > 0 ? tr("ربحت اليوم", "Earned today", "Heute verdient", "Guadagnato oggi")
                                : tr("أجر اليوم", "Day's pay", "Tagesverdienst", "Paga del giorno"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                if running {
                    Text(euros(soFar))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundColor(.green)
                        + Text(tr(" من ", " of ", " von ", " su ") + euroText(total))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    Text(euroText(total))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundColor(worked > 0 ? .green : .primary)
                }
            }
            if isToday {
                ProgressView(value: soFar, total: Double(max(total, 1)))
                    .tint(.green)
            }
        }
        .padding(14)
        .accessibilityElement(children: .combine)
    }

    private var rest: some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 44))
                .foregroundStyle(Palette.evening)
                .padding(.bottom, 4)
            Text(restWord).font(.system(size: 40, weight: .bold))
            if isToday, let n = store.nextShift {
                Text(tr("نوبتك القادمة: ", "Next shift: ", "Nächste Schicht: ", "Prossimo turno: ") + relativeDayName(n.start) + " " + ltr(clockText(n.start)))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}

// MARK: قوس اليوم
// نصف دائرة تمثل يوم العمل من الفجر إلى الليل. النوبات قطع ملوّنة عليها، والنقطة البيضاء هي الآن.

struct DayArc: View {
    let intervals: [Interval]
    let day: Date
    let now: Date?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let starts = intervals.map { dayHour($0.start, in: day) }
        let ends = intervals.map { dayHour($0.end, in: day) }
        let lo = min(5, ((starts.min() ?? 6) - 0.5).rounded(.down))
        let hi = max(22, ((ends.max() ?? 21) + 0.5).rounded(.up))
        let track = scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)

        Canvas { ctx, size in
            let lw: CGFloat = 14
            let c = CGPoint(x: size.width / 2, y: size.height - lw / 2 - 2)
            let r = max(10, min(size.width / 2, c.y) - lw / 2 - 2)

            func frac(_ h: Double) -> Double { (h - lo) / (hi - lo) }
            func point(_ f: Double, _ radius: CGFloat) -> CGPoint {
                let a = Double.pi * (1 + f)
                return CGPoint(x: c.x + radius * CGFloat(cos(a)), y: c.y + radius * CGFloat(sin(a)))
            }
            func arc(_ f1: Double, _ f2: Double) -> Path {
                var p = Path()
                let steps = max(2, Int((f2 - f1) * 120))
                for i in 0...steps {
                    let f = f1 + (f2 - f1) * Double(i) / Double(steps)
                    if i == 0 { p.move(to: point(f, r)) } else { p.addLine(to: point(f, r)) }
                }
                return p
            }
            let round = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)

            // المسار
            ctx.stroke(arc(0, 1), with: .color(track), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))

            // أرقام الساعات (كل ثلاث ساعات)
            var h = (lo / 3).rounded(.up) * 3
            while h <= hi {
                if h > lo, h < hi {
                    let n = Int(h) % 12 == 0 ? 12 : Int(h) % 12
                    let label = Text(loc("\(n)"))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(Color(.secondaryLabel))
                    ctx.draw(label, at: point(frac(h), r - 24))
                }
                h += 3
            }

            // النوبات: الجزء الذي مضى بلون كامل، والباقي خافت
            let cap = Double(lw / 2) / (Double.pi * Double(r))
            for iv in intervals {
                let f1 = frac(dayHour(iv.start, in: day)), f2 = frac(dayHour(iv.end, in: day))
                let a = f1 + cap, b = max(a + 0.001, f2 - cap)
                let color = iv.period.color
                guard let now else {
                    ctx.stroke(arc(a, b), with: .color(color), style: round)
                    continue
                }
                ctx.stroke(arc(a, b), with: .color(color.opacity(0.38)), style: round)
                if now >= iv.end {
                    ctx.stroke(arc(a, b), with: .color(color), style: round)
                } else if now > iv.start {
                    let e = min(b, max(a + 0.001, frac(dayHour(now, in: day))))
                    ctx.stroke(arc(a, e), with: .color(color), style: round)
                }
            }

            // الآن
            if let now {
                let f = frac(dayHour(now, in: day))
                if f >= 0, f <= 1 {
                    let p = point(f, r)
                    let inside = intervals.first { $0.start <= now && $0.end > now }
                    var lifted = ctx
                    lifted.addFilter(.shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 2))
                    lifted.fill(Path(ellipseIn: CGRect(x: p.x - 11, y: p.y - 11, width: 22, height: 22)), with: .color(.white))
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)),
                             with: .color(inside?.period.color ?? Color(.systemGray)))
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: الحصيلة

/// كم يبعد العمل عن مكانك الآن، وكم تستغرق كل وسيلة
private struct RouteCard: View {
    @ObservedObject private var commute = Commute.shared
    let routes: Commute.Routes

    var body: some View {
        let chosen = commute.chosen
        let far = chosen != .walk
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("الطريق إلى العمل", "Way to work", "Arbeitsweg", "Strada per il lavoro"))
                    .font(.title3.weight(.bold))
                Spacer()
                Text(tr("تبعد \(distanceText(routes.meters))", "\(distanceText(routes.meters)) away", "\(distanceText(routes.meters)) entfernt", "a \(distanceText(routes.meters))"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            Panel {
                HStack(spacing: 0) {
                    ForEach(routes.list) { r in
                        // المشي لا يُختار من بعيد، والقريب لا يحتاج اختيارًا
                        if far, r.by != .walk, r.seconds != nil {
                            Button { commute.farTravel = r.by } label: { tile(r, on: r.by == chosen) }
                                .buttonStyle(.plain)
                                .accessibilityHint(tr("تحسب التنبيهات بهذه الوسيلة", "Alerts will use this option", "Erinnerungen richten sich danach", "Gli avvisi useranno questo mezzo"))
                        } else {
                            tile(r, on: r.by == chosen)
                        }
                    }
                }
                .padding(6)
            }
            Text(far ? tr("من موقعك الحالي إذا انطلقت الآن. المظلّلة هي التي يُحسب بها التنبيه، اضغط على الأخرى لتغييرها.",
                          "From where you are, if you set off now. Alerts use the highlighted option. Tap the other one to switch.",
                          "Von deinem Standort, wenn du jetzt losgehst. Erinnerungen nutzen die markierte Option. Tippe auf die andere, um zu wechseln.",
                          "Da dove sei, se parti ora. Gli avvisi usano l'opzione evidenziata. Tocca l'altra per cambiarla.")
                     : tr("من موقعك الحالي إذا انطلقت الآن.", "From where you are, if you set off now.",
                          "Von deinem Standort, wenn du jetzt losgehst.", "Da dove sei, se parti ora."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func tile(_ r: Commute.Route, on: Bool) -> some View {
        let color: Color = r.seconds == nil ? .secondary : on ? .green : .primary
        return VStack(spacing: 5) {
            Image(systemName: r.by.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color)
                .frame(height: 26)
            Text(r.seconds.map { duration($0) } ?? tr("لا يوجد", "None", "Keine", "Nessuno"))
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(r.seconds == nil ? Color.secondary : Color.primary)
            Text(r.by.how)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(arrival(r))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(on ? Color.green.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func arrival(_ r: Commute.Route) -> String {
        guard let t = r.arrival, let s = r.seconds, s <= 24 * 3600 else { return " " }
        return rome.isDateInTomorrow(t) ? tr("تصل غدًا ", "Tomorrow ", "Morgen ", "Domani ") + ltr(clockText(t)) : arriveText(t)
    }

    private func duration(_ s: TimeInterval) -> String {
        s > 24 * 3600 ? tr("أكثر من يوم", "Over a day", "Über 1 Tag", "Oltre 1 giorno") : minutesText(max(1, Int((s / 60).rounded(.up))))
    }
}

private struct WeekSummary: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let thisWeek = store.weekDays(0), nextWeek = store.weekDays(1)
        let nextHours = nextWeek.reduce(0) { $0 + $1.hours }
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("الحصيلة", "Summary", "Übersicht", "Riepilogo"))
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            Panel {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 0) {
                    week(tr("هذا الأسبوع", "This week", "Diese Woche", "Questa settimana"), thisWeek)
                    if nextHours > 0 {
                        Divider()
                        week(tr("الأسبوع القادم", "Next week", "Nächste Woche", "Prossima settimana"), nextWeek)
                    }
                    Divider()
                    GridRow {
                        Text(balanceTitle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 13)
                        Text(ltr(euros(store.hoursBalance)) + hoursUnit)
                            .font(.subheadline)
                            .foregroundStyle(store.hoursBalance < 0 ? Color.red : Color.secondary)
                            .gridColumnAlignment(.trailing)
                        Text(approx(euroText(Int(abs(store.hoursBalance) * 9.64))))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .gridColumnAlignment(.trailing)
                    }
                }
                .padding(.horizontal, 14)
            }
            Text(tr("المبالغ بعد الضرائب. رصيد الساعات يجمع الساعات الزائدة لتُعوَّض لاحقًا.",
                    "Amounts are after tax. The hours balance collects extra hours to be taken off later.",
                    "Beträge nach Steuern. Das Stundenkonto sammelt Überstunden, die du später ausgleichst.",
                    "Importi al netto delle tasse. La banca ore raccoglie le ore in più, da recuperare dopo."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func week(_ title: String, _ days: [DayPlan]) -> some View {
        let hours = days.reduce(0) { $0 + $1.hours }
        let money = days.reduce(0) { $0 + store.earn($1.hours) }
        return GridRow {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 13)
            Text(hoursLabel(hours))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            Text(euroText(money))
                .font(.system(.body, design: .rounded).weight(.semibold))
                .gridColumnAlignment(.trailing)
        }
    }
}

// MARK: تنبيه البوت

struct AlertBanner: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
            if let url = URL(string: Store.secretsPage) {
                Link(destination: url) {
                    Label(tr("افتح صفحة كلمة السر وحدّثها", "Open the password page and update it", "Passwortseite öffnen und aktualisieren", "Apri la pagina della password e aggiornala"), systemImage: "arrow.up.forward.app")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
