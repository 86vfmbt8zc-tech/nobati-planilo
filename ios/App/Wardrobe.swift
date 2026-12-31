import SwiftUI

// خزانة الأيام: كل يوم بدلة على علّاقته، والعلّاقة الفارغة يوم راحة. المس بدلة فتلبسها

struct WardrobePage: View {
    let days: [DayPlan]
    let size: CGSize
    let top: CGFloat
    let active: Bool
    let open: (Page) -> Void
    let pick: (DayPlan, CGRect) -> Void

    @EnvironmentObject private var store: Store
    @ObservedObject private var attires = Attires.shared
    @ObservedObject private var notes = Notes.shared
    @ObservedObject private var changes = Changes.shared
    @State private var sway = 0              // كل زيادة هزّة

    private var k: CGFloat { size.width / 393 }
    private var rails: [[DayPlan]] { stride(from: 0, to: days.count, by: 4).map { Array(days[$0..<min(days.count, $0 + 4)]) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                head.padding(.horizontal, 20).padding(.top, top + 14)
                WeekLine().padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 22 * k)
                ForEach(Array(rails.enumerated()), id: \.offset) { r, l in rail(l, r * 4) }
                foot.padding(.top, 6)
            }
            .padding(.bottom, Sash.tall(size.height) + 24)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh() }
        .frame(width: size.width, height: size.height)
        .background { LinearGradient(colors: [Color(hex: 0x1A1A1E), Color(hex: 0x0B0B0D)], startPoint: .top, endPoint: .bottom) }
        .overlay(alignment: .top) { Veil(height: top) }
        .onChange(of: active, initial: true) { _, on in if on { sway += 1 } }
    }

    private var head: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(tr("خزانة الأيام", "Your wardrobe", "Deine Garderobe", "Il tuo guardaroba")).font(.suit(39, .semi, relativeTo: .largeTitle)).foregroundStyle(Ink.chalk).lineLimit(1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
            if store.loading { ProgressView().controlSize(.small).transition(.opacity) }
            Spacer(minLength: 4)
            Button { tap(); open(.month) } label: {
                HStack(spacing: 7) { Stud(size: 17); Text(tr("الشهر", "Month", "Monat", "Mese")).font(.suit(21, .semi)).foregroundStyle(Ink.chalk) }
                    .padding(.horizontal, 15).frame(height: 44).background { Satin(shape: Capsule()) }.contentShape(Capsule())
            }
            .buttonStyle(Squeeze(by: 0.94)).accessibilityIdentifier("month")
            Menu {
                Button(tr("شارك أسبوعك", "Share your week", "Woche teilen", "Condividi la settimana"), systemImage: "square.and.arrow.up") { Poster.shareWeek() }.accessibilityIdentifier("share")
                Button(tr("الخيّاط", "The tailor", "Der Schneider", "Il sarto"), systemImage: "scissors") { open(.tailor((days.first { !$0.isRest } ?? days[0]).kind)) }.accessibilityIdentifier("tailor")
                if let m = store.slips.last?.month { Button(tr("حصادك", "Your recap", "Dein Rückblick", "Il tuo riepilogo"), systemImage: "sparkles") { open(.harvest(m)) } }
            } label: { Cuff(icon: "ellipsis") }
                .accessibilityLabel(tr("المزيد", "More", "Mehr", "Altro")).accessibilityIdentifier("more")
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .animation(.default, value: store.loading)
    }

    @ViewBuilder private var foot: some View {
        if let last = days.last, days.count > 1 {
            let wd = dayNames[rome.component(.weekday, from: last.date) - 1], d = dayMonth(last.date)
            Text(tr("الجدول منشور حتى \(wd) \(d)", "The schedule is out until \(wd), \(d)", "Der Plan steht bis \(wd), \(d)", "L'orario è pubblicato fino a \(wd) \(d)")).font(.suit(18)).foregroundStyle(Ink.dim)
        } else if !store.loading {
            Text(tr("لا جدول منشورًا للأيام القادمة", "No schedule published for the coming days", "Noch kein Plan für die nächsten Tage", "Nessun orario pubblicato per i prossimi giorni")).font(.suit(20)).foregroundStyle(Ink.ash)
        }
    }

    // MARK: القضيب

    private func rail(_ l: [DayPlan], _ base: Int) -> some View {
        let step = 91.5 * k, wide = 110 * k
        return ZStack(alignment: .top) {
            // ضوء رفيع من فوق كل قضيب
            LinearGradient(colors: [.white.opacity(0.11), .white.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 150 * k).padding(.top, 8 * k)
            Rectangle().fill(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: Color(hex: 0xB9BCC3), location: 0.30), .init(color: Color(hex: 0x565960), location: 0.62), .init(color: Color(hex: 0x8F9299), location: 1)], startPoint: .top, endPoint: .bottom))
                .frame(height: 8 * k).shadow(color: .black.opacity(0.55), radius: 6, y: 8).padding(.top, 15 * k)
            HStack(alignment: .top, spacing: step - wide) {
                ForEach(Array(l.enumerated()), id: \.element.date) { i, p in
                    Piece(plan: p, attire: attires.of(p), width: wide, sway: sway, turn: i, far: base + i >= 7, note: !notes[p.date].isEmpty, changed: changes.fresh.contains { rome.isDate($0.day, inSameDayAs: p.date) }) { pick(p, $0) }
                        .zIndex(Double(9 - i))
                        .accessibilityIdentifier("suit-\(base + i)")
                }
                if l.count < 4 { Spacer(minLength: 0) }
            }
            .frame(width: step * 3 + wide)
        }
        .frame(width: size.width)
        .padding(.bottom, 4 * k)
    }
}

/// بدلة يوم على القضيب، وتحتها اسمه وأوقاته
private struct Piece: View {
    let plan: DayPlan
    let attire: Attire?
    let width: CGFloat
    let sway: Int
    let turn: Int
    let far: Bool
    let note: Bool, changed: Bool
    let pick: (CGRect) -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var angle = 0.0
    @State private var place = Place()
    /// مكانها على الشاشة. لا يعيد الرسم عند كل حركة تمرير
    private final class Place { var frame = CGRect.zero }

    private var name: String {
        let n = relativeDayName(plan.date).firstUp
        return far ? n + " " + loc("\(rome.component(.day, from: plan.date))") : n
    }

    var body: some View {
        Button { pick(place.frame) } label: {
            VStack(spacing: 0) {
                Hanging(attire: attire, width: width)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place.frame = $0 }
                    .rotationEffect(.degrees(angle), anchor: UnitPoint(x: 0.553, y: 0.10))
                VStack(spacing: -3) {
                    HStack(spacing: 4) {
                        if changed { Circle().fill(Ink.thread).frame(width: 7, height: 7) }
                        Text(name).font(.suit(23, .semi)).foregroundStyle(Ink.chalk)
                        if note { Image(systemName: "note.text").font(.system(size: 10, weight: .semibold)).foregroundStyle(Ink.ash) }
                    }
                    if plan.isRest { Text(restWord).font(.suit(18)).foregroundStyle(Ink.ash) }
                    ForEach(plan.shifts, id: \.self) { iv in Text(ltr(iv.text)).font(.suit(18)).foregroundStyle(Ink.ash) }
                    if isHoliday(plan.date), !plan.isRest { Text(tr("عطلة", "Holiday", "Feiertag", "Festivo")).font(.suit(16)).foregroundStyle(Ink.rose) }
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(width: width * 0.83, height: 90, alignment: .top).padding(.top, 5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(Tug())
        .frame(width: width)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .onChange(of: sway, initial: true) { _, _ in swing() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fullDateLine(plan.date) + comma + (plan.isRest ? restWord : plan.shifts.map { $0.period.name + " " + ltr($0.text) }.joined(separator: andWord)) + (changed ? comma + tr("غيّره الفندق", "changed by the hotel", "vom Hotel geändert", "modificato dall'hotel") : ""))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { pick(place.frame) }
    }

    /// تتأرجح وتهدأ، كأن أحدًا دفع الخزانة
    private func swing() {
        guard !calm, !Demo.still else { return }
        angle = (turn % 2 == 0 ? 1 : -1) * (3.4 + Double(turn) * 0.5)
        withAnimation(.interpolatingSpring(mass: 1, stiffness: 26, damping: 2.1).speed(1 / Demo.pace)) { angle = 0 }
    }
    /// تنسحب قليلًا إلى الأسفل تحت إصبعك
    private struct Tug: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View { c.label.offset(y: c.isPressed ? 5 : 0).animation(.spring(duration: 0.25, bounce: 0.4), value: c.isPressed) }
    }
}

// MARK: الأسبوع

/// أسبوعك في سطر: ساعاته ومبلغه، وزر لكل يوم. المسه فينقلب إلى الأسبوع القادم
struct WeekLine: View {
    @EnvironmentObject private var store: Store
    @State private var next = false

    var body: some View {
        let now = Demo.now, this = store.weekDays(0), then = store.weekDays(1)
        let later = then.contains { !$0.isRest }, list = next && later ? then : this
        let hours = list.reduce(0) { $0 + $1.hours }, money = list.reduce(0) { $0 + store.earn($1.hours) }
        if later || this.contains(where: { !$0.isRest }) {
            Button { guard later else { return }; tap(); withAnimation(.snappy(duration: 0.35)) { next.toggle() } } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: -4) {
                        HStack(spacing: 6) {
                            Text(name).contentTransition(.opacity)
                            if later { Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Ink.dim) }
                        }
                        .font(.suit(18)).foregroundStyle(Ink.ash)
                        Text(hoursLabel(hours) + comma + euroText(money)).font(.suit(25, .semi)).foregroundStyle(Ink.chalk).contentTransition(.numericText(value: hours))
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    HStack(spacing: 5) {
                        ForEach(Array(list.enumerated()), id: \.offset) { _, p in
                            let done = p.part(now), today = rome.isDate(p.date, inSameDayAs: now)
                            VStack(spacing: 2) {
                                ZStack {
                                    if p.isRest { Hole(width: 10, dark: true) } else {
                                        Circle().strokeBorder(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 2])).frame(width: 16, height: 16)
                                        if done > 0 { Stud(cloth: Attires.shared.of(p)?.cloth ?? .black, size: 17).opacity(done < 1 ? 0.55 : 1) }
                                    }
                                }
                                .frame(width: 18, height: 18)
                                Circle().fill(Ink.thread).frame(width: 4, height: 4).opacity(today ? 1 : 0)
                            }
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name + comma + hoursLabel(hours) + comma + euroText(money))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("week")
        }
    }
    private var name: String { next ? tr("الأسبوع القادم", "Next week", "Nächste Woche", "Prossima settimana") : tr("هذا الأسبوع", "This week", "Diese Woche", "Questa settimana") }
}
