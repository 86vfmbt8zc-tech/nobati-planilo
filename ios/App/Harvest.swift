import SwiftUI

// الحصاد: شهرك في نصف دقيقة. صفحات تتقدم وحدها، والمس الجانب لتقفز، واضغط مطوّلًا لتقف.
// كل رقم من كشف الراتب والجدول، لا تقدير فيه

struct Harvest {
    let slip: Payslip
    let date: Date
    var worked: Int { Int(slip.days) }
    var rest: Int { max(0, count - worked) }
    let count: Int                       // أيام الشهر
    let longest: (day: Date, hours: Double)?
    let weekday: (index: Int, hours: Double)?      // أكثر يوم من الأسبوع عملت فيه
    let weekdays: [Double]               // من الاثنين إلى الأحد
    let sundays: Int
    let year: (slips: Int, net: Double, hours: Double, days: Double)?

    init?(_ s: Payslip, _ all: [Payslip]) {
        guard let d = s.date else { return nil }
        slip = s
        date = d
        count = rome.range(of: .day, in: .month, for: d)?.count ?? 30
        func day(_ i: Int) -> Date { rome.date(byAdding: .day, value: i, to: d)! }
        longest = s.daily.enumerated().filter { $0.element > 0 }.max { $0.element < $1.element }.map { (day($0.offset), $0.element) }
        var w = [Double](repeating: 0, count: 7)
        for (i, h) in s.daily.enumerated() { w[(rome.component(.weekday, from: day(i)) + 5) % 7] += h }
        weekdays = w
        weekday = w.enumerated().max { $0.element < $1.element }.flatMap { $0.element > 0 ? ($0.offset, $0.element) : nil }
        sundays = s.daily.enumerated().filter { $0.element > 0 && rome.component(.weekday, from: day($0.offset)) == 1 }.count
        let y = String(s.month.prefix(4)), same = all.filter { $0.month.hasPrefix(y) && $0.month <= s.month }
        year = same.count > 1 ? (same.count, same.reduce(0) { $0 + $1.net }, same.reduce(0) { $0 + $1.hours }, same.reduce(0) { $0 + $1.days }) : nil
    }
}

struct HarvestPage: View {
    let month: String
    @EnvironmentObject private var store: Store
    @AppStorage("harvestSeen") private var seen = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var at = 0
    @State private var fill = 0.0            // كم مضى من الصفحة
    @State private var held = false
    @State private var ready = 0             // آخر منظر رُسم تحت الحالي

    private enum Part: CaseIterable { case cover, days, hours, week, money, year, end }
    private let long = 4.5

    var body: some View {
        if let s = store.slips.first(where: { $0.month == month }) ?? store.slips.last, let h = Harvest(s, store.slips) {
            story(h).task { if month == store.slips.last?.month { seen = month } }
        } else {
            ContentUnavailableView(tr("لا حصاد بعد", "No recap yet", "Noch kein Rückblick", "Ancora nessun riepilogo"), systemImage: "sparkles", description: Text(tr("يظهر مع أول كشف راتب.", "It appears with your first payslip.", "Er erscheint mit der ersten Abrechnung.", "Appare con la prima busta paga.")))
        }
    }

    private func parts(_ h: Harvest) -> [Part] { Part.allCases.filter { ($0 != .week || h.weekday != nil) && ($0 != .year || h.year != nil) } }

    private func story(_ h: Harvest) -> some View {
        let list = parts(h), i = min(at, list.count - 1), part = list[i]
        return ZStack(alignment: .top) {
            grounds(list, i)
            page(part, h)
                .id(i)
                .transition(calm ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 26)).animation(.spring(duration: 0.5, bounce: 0.05).delay(0.1)), removal: .opacity.combined(with: .offset(y: -18)).animation(.easeOut(duration: 0.2))))
                .padding(.horizontal, 26).padding(.top, 74).padding(.bottom, 30)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(1)           // بلا رقم ينزل الخارج تحت المنظر فيختفي كلامه دفعة واحدة
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { step(-1, list.count) }.frame(maxWidth: 110)
                Color.clear.contentShape(Rectangle()).onTapGesture { step(1, list.count) }
            }
            .padding(.top, 70).padding(.bottom, part == .end ? 130 : 0)
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.22).sequenced(before: DragGesture(minimumDistance: 0)).onChanged { v in if case .second = v { held = true } }.onEnded { _ in held = false })
            .accessibilityHidden(true)
            .zIndex(2)
            VStack(spacing: 14) {
                HStack(spacing: 5) {
                    ForEach(0..<list.count, id: \.self) { k in
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.26))
                                Capsule().fill(Ink.gilt).frame(width: g.size.width * (k < i ? 1 : k == i ? fill : 0))
                            }
                        }
                        .frame(height: 3.5)
                    }
                }
                HStack {
                    Text(tr("حصاد \(name(h))", "\(name(h)) recap", "Rückblick \(name(h))", "Riepilogo \(name(h))")).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.92))
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).frame(width: 34, height: 34).background(.white.opacity(0.16), in: Circle()) }
                        .accessibilityLabel(tr("إغلاق", "Close", "Schließen", "Chiudi")).accessibilityIdentifier("close-harvest")
                }
            }
            .padding(.horizontal, 18).padding(.top, 16)
            .zIndex(3)
        }
        .foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .environment(\.colorScheme, .dark)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(34)
        .task(id: "\(i)-\(held)") { await run(list.count) }
        .task(id: i) {
            try? await Task.sleep(for: .seconds(1.8))        // بعد أن تهدأ حركة الصفحة
            if !Task.isCancelled { ready = i + 1 }
        }
        .accessibilityAction(named: tr("التالي", "Next", "Weiter", "Avanti")) { step(1, list.count) }
    }

    private func run(_ n: Int) async {
        guard !held, !Demo.still else { return }
        let slice = 0.05
        while fill < 1 {
            try? await Task.sleep(for: .seconds(slice))
            if Task.isCancelled { return }
            withAnimation(.linear(duration: slice)) { fill = min(1, fill + slice / long) }
        }
        if at < n - 1 { step(1, n) }
    }
    private func step(_ d: Int, _ n: Int) {
        let to = at + d
        guard to >= 0, to < n else { if d < 0 { fill = 0 }; return }
        tap(.soft)
        fill = 0
        withAnimation(.spring(duration: 0.5, bounce: 0.05)) { at = to }
    }
    private func name(_ h: Harvest) -> String { monthNames[rome.component(.month, from: h.date) - 1] }

    // MARK: الخلفية

    /// المناظر مرصوصة والحالي فوق التالي: التالي يُرسم قبل دوره، ثم يخفت الحالي فينكشف
    private func grounds(_ list: [Part], _ i: Int) -> some View {
        let last = min(max(i, ready), i + 1, list.count - 1)
        return ForEach(max(0, i - 1)...last, id: \.self) { k in
            ground(list[k]).ignoresSafeArea().opacity(k < i ? 0 : 1).transition(.identity).zIndex(-Double(k) / 100)
        }
    }

    @ViewBuilder private func ground(_ p: Part) -> some View {
        switch p {
        case .cover: DayScene(art: "whole", tone: Hue.petrol.tone, veil: 0.99, ink: 0.8)
        case .days: DayScene(art: "dawn", tone: Hue.petrol.tone, veil: 0.99, ink: 0.55)
        case .hours: DayScene(art: "dusk", tone: Hue.navy.tone, veil: 0.99, ink: 0.55)
        case .week: DayScene(art: "whole", tone: Hue.graphite.tone, veil: 0.99, ink: 0.5)
        case .money: LinearGradient(colors: [Hue.green.tone.top.color, Hue.green.tone.body.color], startPoint: .top, endPoint: .bottom).overlay { Rays(middle: UnitPoint(x: 0.5, y: 0.40), color: Ink.gilt.opacity(0.13)) }
        case .year: DayScene(art: "dusk", tone: Hue.wine.tone, veil: 0.99, ink: 0.5)
        case .end: DayScene(art: "lake", tone: Hue.petrol.tone, veil: 0.99, ink: 0.55)
        }
    }

    // MARK: الصفحات

    @ViewBuilder private func page(_ p: Part, _ h: Harvest) -> some View {
        switch p {
        case .cover:
            VStack(spacing: 10) {
                Spacer()
                LiveCrest(side: 250)
                Text(name(h).firstUp).font(.kufi(52, relativeTo: .largeTitle)).foregroundStyle(Ink.gilt).modifier(Late(0.3))
                Text(tr("هذا ما فعلته في \(loc("\(h.count)")) يومًا", "What you did in \(h.count) days", "Das hast du in \(h.count) Tagen geschafft", "Cosa hai fatto in \(h.count) giorni")).font(.title3).foregroundStyle(.white.opacity(0.9)).modifier(Late(0.45))
                Spacer(); Spacer()
            }
        case .days:
            VStack(alignment: .leading, spacing: 20) {
                Big(value: Double(h.worked), unit: tr("يوم عمل", "days worked", "Arbeitstage", "giorni di lavoro"))
                if !h.slip.daily.isEmpty { DotMonth(harvest: h).modifier(Late(0.2)) }
                Text(h.rest > 0 ? tr("وارتحت \(daysText(h.rest))", "And \(daysText(h.rest)) off", "Und \(daysText(h.rest)) frei", "E \(daysText(h.rest)) di riposo") : "").font(.title2.weight(.semibold)).modifier(Late(1.0))
                Spacer()
            }
        case .hours:
            VStack(alignment: .leading, spacing: 18) {
                Big(value: h.slip.hours, unit: tr("ساعة حسبها الفندق", "hours counted by the hotel", "vom Hotel gezählte Stunden", "ore contate dall'hotel"), digits: 1)
                Text(tr("أي \(hoursText(h.slip.hours / 24)) أيام كاملة، ليلًا ونهارًا", "That's \(hoursText(h.slip.hours / 24)) full days, day and night", "Das sind \(hoursText(h.slip.hours / 24)) volle Tage, rund um die Uhr", "Sono \(hoursText(h.slip.hours / 24)) giorni interi, giorno e notte")).font(.title3).foregroundStyle(.white.opacity(0.9)).modifier(Late(0.5))
                if !h.slip.daily.isEmpty { HourBars(daily: h.slip.daily).frame(height: 130).modifier(Late(0.25)).padding(.top, 8) }
                if let l = h.longest {
                    line("crown.fill", tr("أطول يوم", "Longest day", "Längster Tag", "Giornata più lunga"), dayNames[rome.component(.weekday, from: l.day) - 1].firstUp + " " + dayMonth(l.day) + comma + hoursLabel(l.hours)).modifier(Late(0.9))
                }
                Spacer()
            }
        case .week:
            VStack(alignment: .leading, spacing: 20) {
                if let w = h.weekday {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("أكثر يوم عملت فيه", "Your busiest weekday", "Dein stärkster Wochentag", "Il giorno in cui lavori di più")).font(.title3).foregroundStyle(.white.opacity(0.9))
                        Text(dayNames[(w.index + 1) % 7].firstUp).font(.kufi(50, relativeTo: .largeTitle)).foregroundStyle(Ink.gilt)
                    }
                    WeekBars(hours: h.weekdays, best: w.index).frame(height: 190).modifier(Late(0.2))
                }
                if h.sundays > 0 {
                    line("sun.max.fill", tr("أيام الأحد التي عملتها", "Sundays you worked", "Sonntage im Dienst", "Domeniche lavorate"), loc("\(h.sundays)")).modifier(Late(0.8))
                }
                Spacer()
            }
        case .money:
            VStack(spacing: 16) {
                Spacer()
                Rosette().frame(width: 190, height: 190)
                Big(value: h.slip.net, unit: tr("يورو في حسابك", "euros paid to you", "Euro auf deinem Konto", "euro sul tuo conto"), centered: true, tint: Ink.pale)
                if h.slip.hours > 0 { Text(tr("أي \(euros(h.slip.net / h.slip.hours)) يورو لكل ساعة", "That's \(euros(h.slip.net / h.slip.hours)) euros an hour", "Das sind \(euros(h.slip.net / h.slip.hours)) Euro pro Stunde", "Cioè \(euros(h.slip.net / h.slip.hours)) euro all'ora")).font(.title3).foregroundStyle(.white.opacity(0.9)).modifier(Late(0.8)) }
                Spacer(); Spacer()
            }
        case .year:
            if let y = h.year {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(loc("\(rome.component(.year, from: h.date))")).font(.system(size: 60, weight: .bold, design: .rounded)).foregroundStyle(Ink.gilt)
                        Text(tr("من كشوف \(monthsText(y.slips))", "From \(y.slips) payslips", "Aus \(y.slips) Abrechnungen", "Da \(y.slips) buste paga")).font(.title3).foregroundStyle(.white.opacity(0.9))
                    }
                    ForEach(Array([(y.net, tr("يورو", "euros", "Euro", "euro")), (y.hours, tr("ساعة", "hours", "Stunden", "ore")), (y.days, tr("يوم عمل", "days worked", "Arbeitstage", "giorni di lavoro"))].enumerated()), id: \.offset) { i, r in
                        Big(value: r.0, unit: r.1, size: 44, wait: 0.2 + Double(i) * 0.25).modifier(Late(0.15 + Double(i) * 0.25))
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .end:
            VStack(spacing: 18) {
                Spacer(minLength: 0)
                HarvestPoster(harvest: h).frame(width: 300, height: 375).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).shadow(color: .black.opacity(0.4), radius: 20, y: 12)
                Spacer(minLength: 0)
                Button { tap(); Poster.share(harvest: h) } label: { Label(tr("شارك الحصاد", "Share the recap", "Rückblick teilen", "Condividi il riepilogo"), systemImage: "square.and.arrow.up").font(.headline).foregroundStyle(Color(hex: 0x0A2A34)).frame(maxWidth: .infinity).frame(height: 52).background(Ink.gilt, in: Capsule()) }
                    .buttonStyle(Squeeze()).accessibilityIdentifier("share-harvest")
                Text(tr("الصورة بلا مبلغ الراتب", "The picture leaves out the pay", "Das Bild zeigt kein Gehalt", "L'immagine non mostra lo stipendio")).font(.footnote).foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    private func monthsText(_ n: Int) -> String { n == 2 ? "شهرين" : loc("\(n)") + (n <= 10 ? " أشهر" : " شهرًا") }
    private func line(_ icon: String, _ t: String, _ v: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(Ink.gilt).frame(width: 44, height: 44).background(.white.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 1) { Text(t).font(.subheadline).foregroundStyle(.white.opacity(0.85)); Text(v).font(.headline) }
        }
    }
}

// MARK: قطع الحصاد

/// يدخل بعد لحظة
private struct Late: ViewModifier {
    let wait: Double
    init(_ w: Double) { wait = w }
    @State private var on = false
    func body(content: Content) -> some View {
        content.opacity(on ? 1 : 0).offset(y: on ? 0 : 16).onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.1).delay(wait)) { on = true } }
    }
}

/// عدد يصعد إلى قيمته
struct Rolling: View, Animatable {
    var value: Double
    var digits = 0
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }
    var body: some View { Text(digits == 0 ? loc("\(Int(value.rounded()))") : hoursText(value)).monospacedDigit() }
}

private struct Big: View {
    let value: Double
    let unit: String
    var digits = 0
    var centered = false
    var size: CGFloat = 86
    var wait = 0.1
    var tint = Ink.gilt
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shown = 0.0
    var body: some View {
        VStack(alignment: centered ? .center : .leading, spacing: -4) {
            Rolling(value: shown, digits: digits).font(.system(size: size, weight: .bold, design: .rounded)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.5)
            Text(unit).font(size > 60 ? .title2.weight(.semibold) : .title3.weight(.medium))
        }
        .onAppear { if calm || Demo.still { shown = value } else { withAnimation(.easeOut(duration: 1.25).delay(wait)) { shown = value } } }
        .accessibilityElement(children: .ignore).accessibilityLabel(loc("\(Int(value.rounded()))") + " " + unit)
    }
}

/// الشهر يمتلئ يومًا بعد يوم
private struct DotMonth: View {
    let harvest: Harvest
    @State private var on = false
    var body: some View {
        let lead = (rome.component(.weekday, from: harvest.date) + 5) % 7
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
            ForEach(0..<(lead + harvest.count), id: \.self) { i in
                if i < lead { Color.clear.frame(height: 40) } else {
                    let d = i - lead, h = harvest.slip.daily.indices.contains(d) ? harvest.slip.daily[d] : 0, work = h > 0
                    ZStack {
                        Circle().fill(work ? AnyShapeStyle(Ink.gilt.opacity(0.45 + 0.55 * min(1, h / 9))) : AnyShapeStyle(.white.opacity(0.13)))
                        Text(loc("\(d + 1)")).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(work ? Color(hex: 0x0A2A34) : .white.opacity(0.7))
                    }
                    .frame(height: 40).scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0)
                    .animation(.spring(duration: 0.4, bounce: 0.35).delay(0.3 + Double(d) * 0.026), value: on)
                }
            }
        }
        .onAppear { on = true }
        .accessibilityHidden(true)
    }
}

private struct HourBars: View {
    let daily: [Double]
    @State private var t = 0.0
    var body: some View {
        let top = max(1, daily.max() ?? 1), best = daily.firstIndex(of: daily.max() ?? 0), long = Wave.whole(daily.count)
        Grow(t: t) { part in
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(daily.enumerated()), id: \.offset) { i, h in
                    Capsule().fill(i == best ? Ink.gilt : .white.opacity(h > 0 ? 0.55 : 0.18)).frame(height: max(4, 126 * CGFloat(h / top) * part(i)))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear { withAnimation(.linear(duration: long).delay(0.35)) { t = long } }
        .accessibilityHidden(true)
    }
}

private struct WeekBars: View {
    let hours: [Double]
    let best: Int
    @State private var t = 0.0
    var body: some View {
        let top = max(1, hours.max() ?? 1), long = Wave.whole(7, 0.07)
        Grow(t: t, step: 0.07) { part in
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 7) {
                        Text(hoursText(hours[i])).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(i == best ? Ink.gilt : .white.opacity(0.8)).opacity(part(i))
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(i == best ? AnyShapeStyle(LinearGradient(colors: [Ink.pale, Ink.gilt], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.24)))
                            .frame(height: max(6, 136 * CGFloat(hours[i] / top) * part(i)))
                        Text(shortDayNames[(i + 1) % 7]).font(.system(size: 12, weight: i == best ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear { withAnimation(.linear(duration: long).delay(0.3)) { t = long } }
        .accessibilityHidden(true)
    }
}

/// وردة أوراق النقد، تدور ببطء
private struct Rosette: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var turn = false
    var body: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { k in
                Canvas { c, s in
                    let m = CGPoint(x: s.width / 2, y: s.height / 2), r = Double(min(s.width, s.height)) / 2 - 2, waves = k == 0 ? 18.0 : 12
                    for j in 0..<14 {
                        let shift = Double(j) / 14 * 2 * .pi
                        var p = Path()
                        for i in 0...520 {
                            let t = Double(i) / 520 * 2 * .pi, q = r * (k == 0 ? 0.86 + 0.13 * sin(waves * t + shift) : 0.60 + 0.12 * sin(waves * t + shift))
                            let at = CGPoint(x: m.x + CGFloat(q * cos(t)), y: m.y + CGFloat(q * sin(t)))
                            if i == 0 { p.move(to: at) } else { p.addLine(to: at) }
                        }
                        c.stroke(p, with: .color(Ink.gilt.opacity(0.8)), lineWidth: 0.7)
                    }
                }
                .rotationEffect(.degrees(turn ? (k == 0 ? 360 : -360) : 0))
                .animation(calm || Demo.still ? nil : .linear(duration: k == 0 ? 60 : 42).repeatForever(autoreverses: false), value: turn)
            }
            Image(systemName: "eurosign").font(.system(size: 58, weight: .bold)).foregroundStyle(Ink.pale)
        }
        .onAppear { turn = true }
        .accessibilityHidden(true)
    }
}

/// الشعار وعقرباه على وقتك الآن. عند الظهور يدوران إليه
struct LiveCrest: View {
    let side: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    var body: some View {
        let now = dayHour(Demo.now, in: Demo.now), r = side * 0.1731 * 2
        ZStack {
            Image("CrestBare").resizable().frame(width: side, height: side)
            Group {
                Image("HandHour").resizable().rotationEffect(.degrees(on || calm ? now / 12 * 360 : now / 12 * 360 - 120))
                Image("HandMinute").resizable().rotationEffect(.degrees(on || calm ? now.truncatingRemainder(dividingBy: 1) * 360 : now.truncatingRemainder(dividingBy: 1) * 360 - 540))
            }
            .frame(width: r, height: r).offset(x: side * (0.5011 - 0.5), y: side * (0.4741 - 0.5))
        }
        .environment(\.layoutDirection, .leftToRight)
        .onAppear { withAnimation(.timingCurve(0.3, 0, 0.1, 1, duration: 1.3)) { on = true } }
        .accessibilityHidden(true)
    }
}
