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
    @Environment(\.accessibilityVoiceOverEnabled) private var spoken
    @State private var at = 0
    @State private var fill = 0.0            // كم مضى من الصفحة
    @GestureState private var held = false   // يرجع وحده إذا قُطعت اللمسة
    @State private var ready = 0             // آخر منظر رُسم تحت الحالي

    private enum Part: CaseIterable { case cover, days, hours, week, money, year, end }
    private let long = 4.5

    var body: some View {
        if let s = store.slips.first(where: { $0.month == month }) ?? store.slips.last, let h = Harvest(s, store.slips) {
            story(h).task { if month == store.slips.last?.month { seen = month } }
        } else {
            if store.loading { Empty(title: waitWord).presentationBackground { Lining() } } else { Empty(title: tr("لا حصاد بعد", "No recap yet", "Noch kein Rückblick", "Ancora nessun riepilogo"), line: tr("يظهر مع أول كشف راتب.", "It appears with your first payslip.", "Er erscheint mit der ersten Abrechnung.", "Appare con la prima busta paga.")).presentationBackground { Lining() } }
        }
    }

    private func parts(_ h: Harvest) -> [Part] { Part.allCases.filter { ($0 != .week || h.weekday != nil) && ($0 != .year || h.year != nil) } }

    private func story(_ h: Harvest) -> some View {
        let list = parts(h), i = min(at, list.count - 1), part = list[i]
        return ZStack(alignment: .top) {
            grounds(list, i)
            page(part, h)
                .foregroundStyle(part == .cover ? Ink.ink : Ink.chalk)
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
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.22).sequenced(before: DragGesture(minimumDistance: 0)).updating($held) { v, on, _ in if case .second(true, _) = v { on = true } })
            .accessibilityHidden(true)
            .zIndex(2)
            VStack(spacing: 14) {
                HStack(spacing: 5) {
                    ForEach(0..<list.count, id: \.self) { k in
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.26))
                                Capsule().fill(.white).frame(width: g.size.width * (k < i ? 1 : k == i ? fill : 0))
                            }
                        }
                        .frame(height: 3.5)
                    }
                }
                HStack {
                    Text(tr("حصاد \(name(h))", "\(name(h)) recap", "Rückblick \(name(h))", "Riepilogo \(name(h))")).font(.suit(20, .semi)).foregroundStyle(.white.opacity(0.92))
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
        .presentationBackground(Ink.coal)
        .task(id: "\(i)-\(held)") { await run(list.count) }
        .task(id: i) {
            try? await Task.sleep(for: .seconds(1.8))        // بعد أن تهدأ حركة الصفحة
            if !Task.isCancelled { ready = i + 1 }
        }
        .accessibilityAction(named: tr("التالي", "Next", "Weiter", "Avanti")) { step(1, list.count) }
        .accessibilityAction(named: tr("السابق", "Previous", "Zurück", "Indietro")) { step(-1, list.count) }
    }

    private func run(_ n: Int) async {
        guard !held, !spoken, !Demo.still else { return }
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
        case .cover: Dressing()
        case .week, .year: LinearGradient(colors: [Color(hex: 0x1E1E22), Color(hex: 0x0B0B0D)], startPoint: .top, endPoint: .bottom)
        default: Lining()
        }
    }

    // MARK: الصفحات

    @ViewBuilder private func page(_ p: Part, _ h: Harvest) -> some View {
        switch p {
        case .cover:
            GeometryReader { g in
                VStack(spacing: -4) {
                    Text(tr("حصاد", "Your", "Dein", "Il tuo")).font(.suit(30)).foregroundStyle(Ink.soft)
                    Text(name(h).firstUp).font(.suit(74, .semi, relativeTo: .largeTitle)).lineLimit(1).minimumScaleFactor(0.4).modifier(Late(0.3))
                    Text(tr("هذا ما فعلته في \(loc("\(h.count)")) يومًا", "What you did in \(h.count) days", "Das hast du in \(h.count) Tagen geschafft", "Cosa hai fatto in \(h.count) giorni")).font(.suit(22, .semi)).foregroundStyle(Ink.wine).lineLimit(3).modifier(Late(0.45))
                }
                .multilineTextAlignment(.center)
                .frame(width: g.size.width * 0.56).frame(maxWidth: .infinity)
                // آخر سطر فوق طيّات القميص، سطرًا كان الكلام أو سطرين
                .frame(height: max(150, (g.size.height + 104) * 0.36 - 86), alignment: .bottom)
            }
        case .days:
            VStack(alignment: .leading, spacing: 0) {
                Big(value: Double(h.worked), unit: tr("يوم عمل", "days worked", "Arbeitstage", "giorni di lavoro"))
                Spacer(minLength: 12)
                if !h.slip.daily.isEmpty { StudMonth(harvest: h).modifier(Late(0.2)) }
                Spacer(minLength: 12)
                Text(h.rest > 0 ? tr("وارتحت \(daysText(h.rest))", "And \(daysText(h.rest)) off", "Und \(daysText(h.rest)) frei", "E \(daysText(h.rest)) di riposo") : "").font(.suit(30, .semi)).modifier(Late(1.0))
                Spacer(minLength: 12)
            }
        case .hours:
            VStack(alignment: .leading, spacing: 0) {
                Big(value: h.slip.hours, unit: tr("ساعة حسبها الفندق", "hours counted by the hotel", "vom Hotel gezählte Stunden", "ore contate dall'hotel"), digits: 1)
                Text(tr("أي \(hoursText(h.slip.hours / 24)) أيام كاملة، ليلًا ونهارًا", "That's \(hoursText(h.slip.hours / 24)) full days, day and night", "Das sind \(hoursText(h.slip.hours / 24)) volle Tage, rund um die Uhr", "Sono \(hoursText(h.slip.hours / 24)) giorni interi, giorno e notte")).font(.suit(24)).foregroundStyle(Ink.ash).modifier(Late(0.5)).padding(.top, 10)
                Spacer(minLength: 16)
                if !h.slip.daily.isEmpty { Stitches(daily: h.slip.daily).frame(maxHeight: 270).modifier(Late(0.25)) }
                Spacer(minLength: 16)
                if let l = h.longest {
                    line("crown.fill", tr("أطول يوم", "Longest day", "Längster Tag", "Giornata più lunga"), dayNames[rome.component(.weekday, from: l.day) - 1].firstUp + " " + dayMonth(l.day) + comma + hoursLabel(l.hours)).modifier(Late(0.9))
                }
                Spacer(minLength: 16)
            }
        case .week:
            VStack(alignment: .leading, spacing: 0) {
                if let w = h.weekday {
                    VStack(alignment: .leading, spacing: -8) {
                        Text(tr("أكثر يوم عملت فيه", "Your busiest weekday", "Dein stärkster Wochentag", "Il giorno in cui lavori di più")).font(.suit(25)).foregroundStyle(Ink.ash)
                        Text(dayNames[(w.index + 1) % 7].firstUp).font(.suit(66, .semi, relativeTo: .largeTitle)).lineLimit(1).minimumScaleFactor(0.5)
                    }
                    Spacer(minLength: 14)
                    WeekRail(hours: h.weekdays, best: w.index).modifier(Late(0.2)).padding(.horizontal, -26)
                    Spacer(minLength: 14)
                }
                if h.sundays > 0 {
                    line("sun.max.fill", tr("أيام الأحد التي عملتها", "Sundays you worked", "Sonntage im Dienst", "Domeniche lavorate"), loc("\(h.sundays)")).modifier(Late(0.8))
                }
                Spacer(minLength: 14)
            }
        case .money:
            VStack(spacing: 8) {
                Spacer()
                Bloom()
                Big(value: h.slip.net, unit: tr("يورو في حسابك", "euros paid to you", "Euro auf deinem Konto", "euro sul tuo conto"), centered: true)
                if h.slip.hours > 0 { Text(tr("أي \(euros(h.slip.net / h.slip.hours)) يورو لكل ساعة", "That's \(euros(h.slip.net / h.slip.hours)) euros an hour", "Das sind \(euros(h.slip.net / h.slip.hours)) Euro pro Stunde", "Cioè \(euros(h.slip.net / h.slip.hours)) euro all'ora")).font(.suit(24)).foregroundStyle(Ink.ash).modifier(Late(0.8)) }
                Spacer(); Spacer()
            }
        case .year:
            if let y = h.year {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: -8) {
                        Text(loc("\(rome.component(.year, from: h.date))")).font(.clock(92))
                        Text(tr("من كشوف \(monthsText(y.slips))", "From \(y.slips) payslips", "Aus \(y.slips) Abrechnungen", "Da \(y.slips) buste paga")).font(.suit(24)).foregroundStyle(Ink.ash)
                    }
                    Spacer(minLength: 10)
                    // أرقام السنة بجانب بدلتها
                    ZStack(alignment: .topLeading) {
                        Rod().frame(height: 11).shadow(color: .black.opacity(0.55), radius: 7, y: 8).padding(.top, 23).padding(.horizontal, -26)
                        HStack(alignment: .top, spacing: 0) {
                            VStack(alignment: .leading, spacing: 22) {
                                ForEach(Array([(y.net, tr("يورو", "euros", "Euro", "euro")), (y.hours, tr("ساعة", "hours", "Stunden", "ore")), (y.days, tr("يوم عمل", "days worked", "Arbeitstage", "giorni di lavoro"))].enumerated()), id: \.offset) { i, r in
                                    Big(value: r.0, unit: r.1, size: 60, wait: 0.2 + Double(i) * 0.25).modifier(Late(0.15 + Double(i) * 0.25))
                                }
                            }
                            .padding(.top, 62)
                            Spacer(minLength: 6)
                            Hanging(attire: Attire(cloth: .black, flower: .red), width: 190, big: true).modifier(Swing(degrees: 5)).padding(.horizontal, -10)
                        }
                    }
                    Spacer(minLength: 10); Spacer(minLength: 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .end:
            VStack(spacing: 18) {
                Spacer(minLength: 0)
                HarvestPoster(harvest: h).frame(width: 300, height: 375).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous)).shadow(color: .black.opacity(0.5), radius: 20, y: 12)
                Spacer(minLength: 0)
                Button { tap(); Poster.share(harvest: h) } label: { Pill(text: tr("شارك الحصاد", "Share the recap", "Rückblick teilen", "Condividi il riepilogo"), icon: "square.and.arrow.up") }
                    .buttonStyle(Squeeze()).accessibilityIdentifier("share-harvest")
                Text(tr("الصورة بلا مبلغ الراتب", "The picture leaves out the pay", "Das Bild zeigt kein Gehalt", "L'immagine non mostra lo stipendio")).font(.suit(18)).foregroundStyle(Ink.ash)
            }
        }
    }

    private func monthsText(_ n: Int) -> String { n == 2 ? "شهرين" : loc("\(n)") + (n <= 10 ? " أشهر" : " شهرًا") }
    private func line(_ icon: String, _ t: String, _ v: String) -> some View {
        HStack(spacing: 13) {
            Badge(icon: icon, side: 44)
            VStack(alignment: .leading, spacing: -3) { Text(t).font(.suit(20)).foregroundStyle(Ink.ash); Text(v).font(.suit(24, .semi)) }
        }
        .accessibilityElement(children: .combine)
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
    var body: some View { Text(digits == 0 ? loc("\(Int(value.rounded()))") : hoursText(value)) }
}

private struct Big: View {
    let value: Double
    let unit: String
    var digits = 0
    var centered = false
    var size: CGFloat = 122
    var wait = 0.1
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shown = 0.0
    var body: some View {
        VStack(alignment: centered ? .center : .leading, spacing: 0) {
            Rolling(value: shown, digits: digits).font(.clock(size)).lineLimit(1).minimumScaleFactor(0.5).tight(size * 0.80)
            Text(unit).font(.suit(size > 80 ? 30 : 23, .semi)).foregroundStyle(Ink.ash)
        }
        .onAppear { if calm || Demo.still { shown = value } else { withAnimation(.easeOut(duration: 1.25).delay(wait)) { shown = value } } }
        .accessibilityElement(children: .ignore).accessibilityLabel(loc("\(Int(value.rounded()))") + " " + unit)
    }
}

/// البدلة تُلبس في أول الحصاد: البابيون يُعقد أمامك
private struct Dressing: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var t = 0.0
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .top) {
                Shirt()
                Jacket(cloth: .black)
                Rose(open: t, size: 76 * g.size.width / 393).position(x: g.size.width / 2 + 157 * g.size.width / 393, y: g.size.height * 0.315)
                Bow(t: t, width: g.size.width, island: 26 * g.size.width / 393)
            }
            .frame(width: g.size.width, height: g.size.height).clipped()
        }
        .environment(\.layoutDirection, .leftToRight)
        .task {
            guard !calm, !Demo.still else { t = 1; return }
            await Knots.shared.load()
            withAnimation(.timingCurve(0.40, 0, 0.18, 1, duration: 1.25 * Demo.pace).delay(0.2)) { t = 1 }
            try? await Task.sleep(for: .seconds(1.4 * Demo.pace))
            Knots.shared.rest()
        }
        .accessibilityHidden(true)
    }
}

/// علبة الشهر تمتلئ زرًا بعد زر
private struct StudMonth: View {
    let harvest: Harvest
    @State private var on = false
    var body: some View {
        let lead = (rome.component(.weekday, from: harvest.date) + 5) % 7
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
            ForEach(0..<(lead + harvest.count), id: \.self) { i in
                if i < lead { Color.clear.frame(height: 47) } else {
                    let d = i - lead, h = harvest.slip.daily.indices.contains(d) ? harvest.slip.daily[d] : 0
                    ZStack {
                        Hole(width: 13)
                        if h > 0 { Stud(size: 21 + 9 * min(1, h / 9)).scaleEffect(on ? 1 : 0.1).opacity(on ? 1 : 0).animation(.spring(duration: 0.4, bounce: 0.42).delay(0.35 + Double(d) * 0.03), value: on) }
                    }
                    .frame(height: 47)
                }
            }
        }
        .padding(10)
        .background { Picture("velvet") }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(8).background { Satin(shape: RoundedRectangle(cornerRadius: 19, style: .continuous)) }
        .onAppear { on = true }
        .accessibilityHidden(true)
    }
}

/// كل يوم غرزة بطول ساعاته، والأطول بالخيط الأحمر
private struct Stitches: View {
    let daily: [Double]
    @State private var t = 0.0
    var body: some View {
        let top = max(1, daily.max() ?? 1), best = daily.firstIndex(of: daily.max() ?? 0), long = Wave.whole(daily.count)
        GeometryReader { g in
            Grow(t: t) { part in
                HStack(alignment: .bottom, spacing: 3.5) {
                    ForEach(Array(daily.enumerated()), id: \.offset) { i, h in
                        Capsule().fill(i == best ? AnyShapeStyle(Ink.thread) : h > 0 ? AnyShapeStyle(LinearGradient(colors: [.white, Color(hex: 0xA5A8B1)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.16))).frame(height: max(4, g.size.height * CGFloat(h / top) * part(i)))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .onAppear { withAnimation(.linear(duration: long).delay(0.35)) { t = long } }
        .accessibilityHidden(true)
    }
}

/// أيام الأسبوع على قضيب واحد، وأكثرها عملًا يتقدم وعليه وردته
private struct WeekRail: View {
    let hours: [Double]
    let best: Int
    var body: some View {
        ZStack(alignment: .top) {
            Rod().frame(height: 7).shadow(color: .black.opacity(0.55), radius: 6, y: 7).padding(.top, 13)
            HStack(alignment: .top, spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 3) {
                        Hanging(attire: hours[i] > 0 ? Attire(cloth: .black, flower: i == best ? .red : .none) : nil, width: 98).modifier(Swing(degrees: i % 2 == 0 ? 4.5 : -4.5))
                            .frame(width: 50, height: 168, alignment: .top).brightness(i == best ? 0 : -0.10)
                        Text(shortDayNames[(i + 1) % 7].firstUp).font(.suit(18, i == best ? .bold : .medium)).foregroundStyle(i == best ? Ink.chalk : Ink.ash)
                        Text(hoursText(hours[i])).font(.suit(18, .semi)).foregroundStyle(i == best ? Ink.rose : Ink.ash)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity).zIndex(i == best ? 9 : Double(7 - i))
                }
            }
            .padding(.horizontal, 20)
        }
        .accessibilityHidden(true)
    }
}

/// بدلة تتأرجح على علّاقتها وتهدأ
private struct Swing: ViewModifier {
    let degrees: Double
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var angle = 0.0
    func body(content: Content) -> some View {
        content.rotationEffect(.degrees(angle), anchor: UnitPoint(x: 0.553, y: 0.10)).onAppear {
            guard !calm, !Demo.still else { return }
            angle = degrees
            withAnimation(.interpolatingSpring(mass: 1, stiffness: 26, damping: 2.1)) { angle = 0 }
        }
    }
}

/// الوردة الكبيرة تتفتح أمامك
private struct Bloom: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var open = 0.0
    var body: some View {
        Rose(open: open, size: 270, big: true).padding(.vertical, -24)
            .onAppear { if calm || Demo.still { open = 1 } else { withAnimation(.easeOut(duration: 1.9)) { open = 1 } } }
    }
}
