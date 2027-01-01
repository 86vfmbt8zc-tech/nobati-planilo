import SwiftUI
import UIKit

// اليوم: بدلتك وأنت فيها. البابيون معقود على الجزيرة، وأزرار القميص محطات يومك من فوق إلى تحت،
// والخيط الأحمر وصل إلى حيث الوقت، والوردة تتفتح مع نوبتك. اسحب يمينًا ويسارًا فترى بقية أيامك

/// أين أنت من يومك الآن
enum Moment {
    case working(Interval), over(Interval), waiting(Interval, first: Bool), finished, rest
    static func of(_ p: DayPlan, _ now: Date) -> Moment {
        let l = p.shifts
        guard !l.isEmpty else { return .rest }
        if let o = l.first(where: \.open) { return .over(o) }
        if let c = l.first(where: { $0.start <= now && $0.end > now }) { return .working(c) }
        if let n = l.first(where: { $0.start > now }) { return .waiting(n, first: n.start == l[0].start) }
        return .finished
    }
}

extension DayPlan {
    /// لا جدول لهذا اليوم، لا راحة
    var unknown: Bool { raw.date == "-" && intervals.isEmpty }
    /// كم مضى من ساعات عمل اليوم
    func part(_ now: Date) -> Double {
        guard hours > 0 else { return 0 }
        return min(1, intervals.reduce(0) { $0 + max(0, min(now, $1.end).timeIntervalSince($1.start)) } / 3600 / hours)
    }
}

/// ما بين يومين أثناء السحب: 2.4 يعني أن اليوم الرابع ظهر أربعة أعشاره
@MainActor
final class Fold: ObservableObject {
    @Published private(set) var p = 0.0
    private var order: [Date] = []
    private var seen: [Date: CGFloat] = [:]
    private var width: CGFloat = 1

    /// منتصف الليل يزيل أمس فيتقدم كل يوم مكانًا، والصفحة نفسها لم تتحرك
    func lay(_ days: [Date]) {
        guard days != order else { return }
        order = days
        settle()
    }
    func report(_ d: Date, _ x: CGFloat, _ w: CGFloat) {
        guard w > 0 else { return }
        width = w
        // يوم في المنتصف تمامًا: لا يظهر معه غيره. وعند القفز من الخزانة لا يخبر اليوم السابق أنه ذهب
        if abs(x) < 0.5 { seen = [d: x] } else { seen[d] = x }
        settle()
    }
    func gone(_ d: Date) {
        seen[d] = nil
        settle()
    }
    private func settle() {
        // الأقرب إلى الوسط، وجاره الظاهر معه. بلا حساب للاتجاه، فيصح في اللغتين
        let l = order.enumerated().compactMap { i, d in seen[d].map { (i: i, x: abs($0)) } }.sorted { $0.x < $1.x }
        guard let near = l.first, near.x < width else { return }
        let other = l.dropFirst().first { $0.x < width - 0.5 }
        let f = Double(near.x / width), q = Double(near.i) + (other.map { $0.i > near.i ? f : -f } ?? 0)
        if abs(q - p) > 0.0004 { p = q }
    }
    /// قيمة بين اليومين الظاهرين
    func between(_ n: Int, _ v: (Int) -> Double) -> Double {
        guard n > 0 else { return 0 }
        let a = max(0, min(n - 1, Int(p.rounded(.down)))), b = min(n - 1, a + 1), f = p - Double(a)
        return v(a) + (v(b) - v(a)) * max(0, min(1, f))
    }
}

/// ما يلبسه كل يوم
struct Dress: Equatable {
    var attire: Attire?
    var bloom = 0.10
    var tied: Double { attire == nil ? 0 : 1 }
    var cloth: Cloth { attire?.cloth ?? .black }
}

struct TodayPage: View {
    let days: [DayPlan]
    let size: CGSize                 // الشاشة كلها
    let island: CGFloat
    let active: Bool
    @Binding var day: Date?
    let notice: Notice?
    let open: (Page) -> Void

    @EnvironmentObject private var store: Store
    @ObservedObject private var attires = Attires.shared
    @StateObject private var fold = Fold()
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @State private var lit = false           // نزل الضوء على القميص
    @State private var knot = 0.0            // كم عُقد البابيون عند الفتح
    @State private var dressed = false       // تزرّر القميص
    @State private var sky: Air?
    @State private var beat = 0              // الوردة تتفتح والتطبيق مفتوح

    private var k: CGFloat { size.width / 393 }

    var body: some View {
        let _ = beat
        let dress = days.map { Dress(attire: attires.of($0), bloom: rome.isDateInToday($0.date) ? 0.10 + 0.90 * $0.part(Demo.now) : 0.10) }
        ZStack(alignment: .top) {
            Shirt().frame(width: size.width, height: size.height)
            pages
            Group {
                Jackets(fold: fold, dress: dress).frame(width: size.width, height: size.height)
                if let f = sky?.falling, f != .none, active { Falling(kind: f).allowsHitTesting(false) }
                Blossom(fold: fold, dress: dress, on: dressed).frame(width: 76 * k, height: 76 * k)
                    .position(x: size.width / 2 + 157 * k, y: size.height * 0.302 + 5 * k)
                Neck(fold: fold, dress: dress, knot: knot, width: size.width, island: island)
            }
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            corners
            dark
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .task { await wake() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(45))
                beat += 1
            }
        }
        .task(id: "\(phase)\(dayKey(Date()))\(store.updated)") { sky = Weather.air(at: Demo.now) }
        .task(id: Set(dress.map(\.cloth))) { await Gallery.shared.ahead(Set(dress.map(\.cloth))) }
        .onChange(of: days.map(\.date), initial: true) { _, l in fold.lay(l) }
        .onChange(of: phase) { _, now in leave(now) }
    }

    // MARK: القميص يومًا بعد يوم

    private var pages: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element.date) { i, p in
                    ShirtPage(plan: p, size: size, cloth: attires.of(p)?.cloth ?? .black, dressed: dressed, live: active, taken: notice == nil ? 46 : 72) { open(.day(p.date)) }
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("shirt")).minX } action: { fold.report(p.date, $0, size.width) }
                        .onDisappear { fold.gone(p.date) }
                        .accessibilityIdentifier(i == 0 ? "today" : "shirt-\(i)")
                }
            }
            .scrollTargetLayout()
        }
        .coordinateSpace(name: "shirt")
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $day)
        .frame(width: size.width, height: size.height)
    }

    // MARK: عند أسفل السترة

    private var corners: some View {
        let y = size.height - Sash.tall(size.height), shown = days.first { $0.date == day } ?? days.first
        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom) {
                    Button { tap(); open(.settings) } label: { Cuff(icon: "gearshape") }
                        .buttonStyle(Squeeze(by: 0.9)).accessibilityLabel(tr("الإعدادات", "Settings", "Einstellungen", "Impostazioni")).accessibilityIdentifier("settings")
                    Spacer()
                    Button { tap(); open(.road) } label: { Cuff(icon: Commute.shared.chosen.icon) }
                        .buttonStyle(Squeeze(by: 0.9)).accessibilityLabel(tr("الطريق إلى العمل", "Way to work", "Arbeitsweg", "Strada per il lavoro")).accessibilityIdentifier("road")
                }
                .padding(.horizontal, 10).padding(.bottom, 16)
                Tucked(notice: notice, day: shown, room: size.width - 128) { if let n = notice { n.go() } else if let d = shown { open(.day(d.date)) } }
            }
            .frame(height: 90, alignment: .bottom)
        }
        .frame(height: y)
        .opacity(dressed ? 1 : 0)
        .animation(.easeOut(duration: 0.4), value: dressed)
    }

    // MARK: لبس البدلة

    /// سواد شاشة الإقلاع ينزاح إلى أسفل كضوء يُفتح في الخزانة
    @ViewBuilder private var dark: some View {
        let edge = size.height * 0.45
        VStack(spacing: 0) {
            LinearGradient(colors: [Ink.coal.opacity(0), Ink.coal], startPoint: .top, endPoint: .bottom).frame(height: edge)
            Ink.coal.frame(height: size.height)
        }
        .offset(y: lit ? size.height : -edge)
        .frame(width: size.width, height: size.height, alignment: .top)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func wake() async {
        guard !dressed else { return }
        if Demo.still || calm {
            (lit, knot, dressed) = (true, 1, true)
            Knots.shared.rest()
            return
        }
        // الجدول يصل بعد لحظة أول مرة
        for _ in 0..<12 where store.days.isEmpty && store.shiftsState.isEmpty { try? await Task.sleep(for: .seconds(0.05)) }
        // فُتح في الخلفية: ينتظر حتى تراه
        while UIApplication.shared.applicationState != .active {
            try? await Task.sleep(for: .seconds(0.05))
            if Task.isCancelled { return }
        }
        let tie = store.days.contains { rome.isDateInToday($0.date) && !$0.isRest }
        if tie { await Knots.shared.load() }
        let pace = Demo.pace
        withAnimation(.easeOut(duration: 0.62 * pace)) { lit = true }
        withAnimation(.timingCurve(0.40, 0, 0.18, 1, duration: 1.15 * pace).delay(0.10 * pace)) { knot = 1 }
        try? await Task.sleep(for: .seconds((tie ? 0.62 : 0.2) * pace))
        dressed = true
        try? await Task.sleep(for: .seconds(0.38 * pace))
        if tie { tap(.rigid) }
        try? await Task.sleep(for: .seconds(0.6 * pace))
        Knots.shared.rest()
    }
}

extension TodayPage {
    /// ينفكّ البابيون وأنت تخرج، هكذا تراه في قائمة التطبيقات، ويُعقد كلما رجعت
    private func leave(_ now: ScenePhase) {
        guard dressed, !calm, !Demo.still, days.first?.isRest == false else { return }
        switch now {
        case .background: knot = 0
        case .inactive where knot == 0: Task { await Knots.shared.load() }         // والتطبيق يكبر من أيقونته
        case .active where knot == 0:
            Task {
                await Knots.shared.load()
                withAnimation(.timingCurve(0.40, 0, 0.18, 1, duration: 0.9 * Demo.pace)) { knot = 1 }
                try? await Task.sleep(for: .seconds(1.1 * Demo.pace))
                Knots.shared.rest()
            }
        default: break
        }
    }
}

// MARK: ما فوق القميص

/// السترة: قماش يومك، ويذوب في قماش اليوم التالي مع إصبعك
private struct Jackets: View {
    @ObservedObject var fold: Fold
    let dress: [Dress]
    var body: some View {
        let n = dress.count, a = max(0, min(n - 1, Int(fold.p.rounded(.down)))), b = min(n - 1, a + 1), f = max(0, min(1, fold.p - Double(a)))
        ZStack {
            if n > 0 {
                Jacket(cloth: dress[a].cloth)
                if f > 0.001, dress[b].cloth != dress[a].cloth { Jacket(cloth: dress[b].cloth).opacity(f) }
            }
        }
    }
}

/// البابيون: ينفكّ وأنت تسحب إلى يوم راحة، ويُعقد وأنت ترجع
private struct Neck: View {
    @ObservedObject var fold: Fold
    @ObservedObject private var knots = Knots.shared
    let dress: [Dress]
    let knot: Double
    let width: CGFloat
    let island: CGFloat
    @State private var before = 0.0
    init(fold: Fold, dress: [Dress], knot: Double, width: CGFloat, island: CGFloat) {
        self.fold = fold; self.dress = dress; self.knot = knot; self.width = width; self.island = island
    }
    var body: some View {
        let t = fold.between(dress.count) { dress[$0].tied }
        Bow(t: t * knot, width: width, island: island, before: before)
            // الياقة البيضاء تصعد خلف الساعة والبطارية: ظل من فوق يبقيهما ظاهرتين
            .overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: Ink.coal.opacity(0.94), location: 0), .init(color: Ink.coal.opacity(0.80), location: 0.45), .init(color: Ink.coal.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(width: width, height: island + 62).opacity(knot == 1 ? 1 - t : 0).allowsHitTesting(false)
            }
            .onChange(of: t * knot > 0.996 ? 1 : t < 0.004 ? 0 : before, initial: true) { _, now in before = now }
            .task(id: t > 0.004 && t < 0.996) { if t > 0.004, t < 0.996 { await knots.load() } else if knot == 1 { knots.rest() } }
    }
}

private struct Blossom: View {
    @ObservedObject var fold: Fold
    let dress: [Dress]
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        let open = fold.between(dress.count) { dress[$0].bloom }
        ZStack {
            ForEach([Flower.red, .white]) { f in
                let there = fold.between(dress.count) { dress[$0].attire?.flower == f ? 1 : 0 }
                if there > 0.001 { Rose(open: on || calm ? open : 0, flower: f, size: 76).scaleEffect(on ? 0.6 + 0.4 * there : 0.4).opacity(on ? min(1, there * 1.6) : 0) }
            }
        }
        .animation(.spring(duration: 1.1, bounce: 0.2).speed(1 / Demo.pace), value: on)
    }
}

// MARK: يوم على القميص

private struct ShirtPage: View {
    let plan: DayPlan
    let size: CGSize
    let cloth: Cloth
    let dressed: Bool
    let live: Bool
    /// ما تغطيه البطاقة المدسوسة في الحزام
    let taken: CGFloat
    let open: () -> Void

    @EnvironmentObject private var store: Store
    @ObservedObject private var commute = Commute.shared
    @State private var stops: [Stop] = []

    /// محطة على شريط الأزرار
    struct Stop: Identifiable, Equatable {
        let id: String
        let at: Date
        let title: String
        var off = false           // منبّه أسكته أنت
    }
    private var isToday: Bool { rome.isDateInToday(plan.date) }
    private var k: CGFloat { size.width / 393 }

    var body: some View {
        Group {
            if isToday {
                TimelineView(.periodic(from: .now, by: live ? 1 : 60)) { t in page(Demo.hour == nil ? t.date : Demo.now) }
            } else { page(Demo.now) }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { tap(); open() }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .contain)
        .accessibilityAction { open() }
        .task(id: "\(store.updated)\(commute.next?.leave.timeIntervalSince1970 ?? 0)\(Lang.now)\(store.wakeOn)\(store.wakeMinutes)\(store.hushed)\(plan.ends)") { await count() }
    }

    private func count() async {
        guard !plan.isRest else { return }
        let quiet = Quiet.on(plan.date)
        let l = await DayLine.build(plan).compactMap { s -> Stop? in
            let title: String
            switch s.kind {
            case .wake: title = tr("المنبّه", "Alarm", "Wecker", "Sveglia")
            case .leave: title = tr("اخرج", "Leave", "Losgehen", "Esci")
            case .arrive: guard s.real else { return nil }; title = tr("وصلت", "Arrived", "Da", "Arrivato")
            case .start: title = Self.starts
            case .end: title = Self.ends
            case .left, .pause: return nil
            }
            return Stop(id: s.kind.rawValue + "\(Int(s.at.timeIntervalSince1970))", at: s.at, title: title, off: s.kind == .wake && quiet)
        }
        guard !l.isEmpty, l != stops else { return }
        if stops.isEmpty { stops = l } else { withAnimation(.spring(duration: 0.45, bounce: 0.1)) { stops = l } }
    }
    private static var starts: String { tr("تبدأ", "Starts", "Beginn", "Inizio") }
    private static var ends: String { tr("تنتهي", "Ends", "Ende", "Fine") }
    /// قبل أن يُحسب الطريق: بداية كل نوبة ونهايتها
    private var bare: [Stop] {
        plan.shifts.flatMap { [Stop(id: "start\(Int($0.start.timeIntervalSince1970))", at: $0.start, title: Self.starts), Stop(id: "end\(Int($0.end.timeIntervalSince1970))", at: $0.open ? $0.planned : $0.end, title: Self.ends)] }
    }

    private func page(_ now: Date) -> some View {
        ZStack(alignment: .top) {
            block(now).padding(.top, size.height * (plan.isRest ? 0.472 : 0.134))
            if !plan.isRest { placket(now).padding(.top, size.height * 0.365) }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    // MARK: الجواب

    private func block(_ now: Date) -> some View {
        let w = said(now)
        return VStack(spacing: 0) {
            Text(line(now)).font(.suit(19 * k)).foregroundStyle(Ink.soft).frame(maxWidth: 146 * k)
            if let t = w.title { Text(t).font(.suit(24 * k)).frame(maxWidth: 164 * k).padding(.top, -1 * k) }
            Text(w.big).font(w.word ? .suit(82 * k, .semi) : .clock(104 * k)).contentTransition(.numericText(countsDown: !w.up))
                .frame(maxWidth: (w.word ? 190 : 170) * k).tight((w.word ? 78 : 87) * k)
                .environment(\.layoutDirection, w.word ? (Lang.now.rtl ? .rightToLeft : .leftToRight) : .leftToRight)
            if let r = w.red { Text(r).font(.suit(21 * k, .semi)).foregroundStyle(Ink.wine).frame(maxWidth: 208 * k) }
            if let f = w.foot { Text(f).font(.suit(18 * k)).foregroundStyle(Ink.soft).frame(maxWidth: 210 * k) }
        }
        .lineLimit(1).minimumScaleFactor(0.55)
        .foregroundStyle(Ink.ink)
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
    private func line(_ now: Date) -> String {
        let wd = rome.component(.weekday, from: plan.date) - 1
        if relativeDayName(plan.date) == tomorrowWord { return tomorrowWord.firstUp + comma + dayMonth(plan.date) }
        return (Lang.now == .ar ? dayNames[wd] : shortDayNames[wd].firstUp) + " " + dayMonth(plan.date)
    }

    private struct Said { var title: String?; var big: String; var word = false; var up = false; var red: String?; var foot: String? }
    private func said(_ now: Date) -> Said {
        let total = store.earn(plan.hours)
        guard isToday else {
            guard let first = plan.shifts.first else { return Said(big: restWord, word: true, red: tr("يوم لك", "A day for you", "Ein Tag für dich", "Un giorno per te")) }
            return Said(title: tr("تبدأ الساعة", "Starts at", "Beginn um", "Inizio alle"), big: loc(clockText(first.start)), red: hoursLabel(plan.hours) + comma + euroText(total))
        }
        switch Moment.of(plan, now) {
        case .working(let iv):
            let got = euros(Double(total) * plan.part(now)) + euroMark
            return Said(title: iv.period.shift.firstUp, big: left(iv.end, now), red: tr("حتى النهاية، وربحت \(got)", "to go, earned \(got)", "bis Ende, verdient \(got)", "alla fine, guadagnati \(got)"))
        case .over(let iv):
            // وقتك انتهى وما زلت تعمل: يعدّ صاعدًا
            let got = euros(Double(total) * plan.part(now)) + euroMark
            return Said(title: tr("وقت إضافي", "Extra time", "Überstunden", "Straordinario"), big: up(iv.planned, now), up: true, red: tr("ربحت \(got) حتى الآن", "\(got) earned so far", "bisher \(got) verdient", "\(got) finora"))
        case .waiting(let iv, let first):
            return Said(title: iv.period.shift.firstUp, big: left(iv.start, now), red: first ? tr("حتى تبدأ", "until it starts", "bis Beginn", "all'inizio") : tr("راحة حتى تبدأ", "break until it starts", "Pause bis Beginn", "pausa fino all'inizio"))
        case .finished:
            return Said(title: tr("انتهى يومك", "Done for today", "Feierabend", "Per oggi basta"), big: loc("\(total)"), red: tr("يورو ربحتها اليوم", "euros earned today", "Euro heute verdient", "euro guadagnati oggi"), foot: after(now))
        case .rest:
            if plan.unknown { return Said(big: tr("لا جدول", "No plan", "Kein Plan", "Nessun orario"), word: true, foot: after(now)) }
            return Said(big: restWord, word: true, red: tr("يوم لك", "A day for you", "Ein Tag für dich", "Un giorno per te"), foot: after(now))
        }
    }
    /// ساعات ودقائق، وفي الساعة الأخيرة دقائق وثوانٍ
    private func left(_ to: Date, _ now: Date) -> String {
        let s = Int(max(0, to.timeIntervalSince(now)).rounded(.up))
        return loc(s >= 3600 ? String(format: "%d:%02d", s / 3600, s / 60 % 60) : String(format: "%02d:%02d", s / 60, s % 60))
    }
    /// من نهاية وقتك حتى الآن
    private func up(_ from: Date, _ now: Date) -> String {
        let s = Int(max(0, now.timeIntervalSince(from)))
        return loc(s >= 3600 ? String(format: "%d:%02d", s / 3600, s / 60 % 60) : String(format: "%02d:%02d", s / 60, s % 60))
    }
    private func after(_ now: Date) -> String {
        guard let n = store.days.flatMap(\.intervals).filter({ $0.start > now }).min(by: { $0.start < $1.start }) else { return tr("لا نوبات قادمة", "No shifts coming up", "Keine Schichten geplant", "Nessun turno in programma") }
        return tr("نوبتك القادمة ", "Next shift ", "Nächste Schicht ", "Prossimo turno ") + relativeDayName(n.start, from: now) + " " + ltr(clockText(n.start))
    }

    // MARK: شريط الأزرار

    private func placket(_ now: Date) -> some View {
        let l = stops.isEmpty ? bare : stops
        // من أول الشريط حتى البطاقة المدسوسة في الحزام
        let room = size.height - Sash.tall(size.height) - taken - size.height * 0.365
        let gap = min(size.height * 0.074, room / CGFloat(max(1, l.count)))
        let side = 77 * k, reach = isToday ? sewn(l, gap, now) : 0
        return ZStack(alignment: .top) {
            Thread(height: dressed ? reach : 0).stroke(Ink.thread, style: StrokeStyle(lineWidth: 2 * k, lineCap: .round, dash: [6 * k, 4.4 * k]))
                .frame(width: 31 * k, height: gap * CGFloat(l.count))
                .overlay(alignment: .top) {
                    HStack { Circle().frame(width: 7 * k, height: 7 * k); Spacer(); Circle().frame(width: 7 * k, height: 7 * k) }
                        .foregroundStyle(Ink.thread).frame(width: 38 * k).offset(y: (dressed ? reach : 0) - 3.5 * k).opacity(reach > 0 ? 1 : 0)
                }
                .animation(.easeInOut(duration: 0.9).speed(1 / Demo.pace), value: dressed)
                .animation(.linear(duration: 1), value: reach)
            VStack(spacing: 0) {
                ForEach(Array(l.enumerated()), id: \.element.id) { i, s in
                    let past = isToday && s.at <= now
                    HStack(spacing: 0) {
                        Text(s.title).font(.suit(22 * k, past ? .regular : .medium)).frame(width: side, alignment: .trailing)
                        ZStack {
                            Hole(width: 14 * k)
                            Stud(cloth: cloth, size: 20 * k).scaleEffect(past && dressed ? 1 : 0.01).opacity(past && dressed ? 1 : 0)
                                .animation(.spring(duration: 0.42, bounce: 0.5).delay(Double(i) * 0.06).speed(1 / Demo.pace), value: past && dressed)
                        }
                        .frame(width: 62 * k)
                        Text(ltr(clockText(s.at))).font(.suit(28 * k, past ? .regular : .semi)).strikethrough(s.off).frame(width: side, alignment: .leading)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .foregroundStyle(past || s.off ? Ink.past : Ink.ink)
                    .frame(height: gap)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
    /// أين وصل الخيط: يمر بكل محطة في وقتها، وبينهما بقدر ما مضى
    private func sewn(_ l: [Stop], _ gap: CGFloat, _ now: Date) -> CGFloat {
        guard let i = l.lastIndex(where: { $0.at <= now }) else { return 0 }
        let y = gap * (CGFloat(i) + 0.5)
        guard i + 1 < l.count else { return y }
        return y + gap * CGFloat(min(1, max(0, now.timeIntervalSince(l[i].at) / max(1, l[i + 1].at.timeIntervalSince(l[i].at)))))
    }

    /// خيطان على جانبي الأزرار
    private struct Thread: Shape {
        var height: CGFloat
        var animatableData: CGFloat {
            get { height }
            set { height = newValue }
        }
        func path(in r: CGRect) -> Path {
            Path { p in
                guard height > 1 else { return }
                for x in [r.minX, r.maxX] { p.move(to: CGPoint(x: x, y: r.minY)); p.addLine(to: CGPoint(x: x, y: r.minY + height)) }
            }
        }
    }
}

// MARK: البطاقة في الحزام

/// شيء ينتظر منك نظرة
struct Notice: Identifiable {
    let id: String
    let icon: String, title: String, line: String
    let go: () -> Void
}

/// بطاقة بيضاء مدسوسة خلف الحزام: تفاصيل اليوم، أو ما ينتظر منك شيئًا. المسها أو اسحبها إلى فوق
private struct Tucked: View {
    let notice: Notice?
    let day: DayPlan?
    let room: CGFloat
    let open: () -> Void
    @State private var pull: CGFloat = 0

    private var name: String {
        guard let day else { return "" }
        if rome.isDateInToday(day.date) { return tr("بطاقة اليوم", "Today's card", "Karte von heute", "Scheda di oggi") }
        return tr("بطاقة ", "", "", "") + (rome.isDateInTomorrow(day.date) ? tr("الغد", "Tomorrow", "Morgen", "Domani") : dayNames[rome.component(.weekday, from: day.date) - 1].firstUp)
    }
    private var air: Air? {
        guard let day else { return nil }
        return Weather.air(at: rome.isDateInToday(day.date) ? Demo.now : day.date.addingTimeInterval(12 * 3600))
    }

    var body: some View {
        Button { tap(); open() } label: {
            Group {
                if let n = notice {
                    HStack(spacing: 11) {
                        Image(systemName: n.icon).font(.system(size: 19, weight: .semibold)).foregroundStyle(Ink.thread)
                        VStack(alignment: .leading, spacing: -3) {
                            Text(n.title).font(.suit(20.5, .semi)).lineLimit(1)
                            Text(n.line).font(.suit(17)).foregroundStyle(Ink.soft).lineLimit(2)
                        }
                        .multilineTextAlignment(.leading).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 15).padding(.top, 9).padding(.bottom, 12).frame(width: room).frame(minHeight: 62, alignment: .top)
                } else {
                    VStack(spacing: 2) {
                        Capsule().fill(.black.opacity(0.20)).frame(width: 32, height: 3.5)
                        HStack(spacing: 7) {
                            Text(name).font(.suit(20))
                            if let air { Image(systemName: air.icon).font(.system(size: 13)).foregroundStyle(Ink.soft); Text(air.heat).font(.suit(20)).foregroundStyle(Ink.soft) }
                        }
                        .lineLimit(1).fixedSize()
                    }
                    .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 9)
                }
            }
            .foregroundStyle(Ink.ink)
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous).fill(LinearGradient(colors: [.white, Color(hex: 0xE9EAED)], startPoint: .top, endPoint: .bottom))
                    .overlay { UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6, style: .continuous).inset(by: 3.5).stroke(.black.opacity(0.16), lineWidth: 0.7) }
                    .padding(.bottom, -60)
                    .shadow(color: .black.opacity(0.42), radius: 7, y: -1)
            }
            .offset(y: min(0, pull * 0.4))
            .contentShape(Rectangle())
        }
        .buttonStyle(Lift())
        .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { pull = min(0, $0.translation.height) }.onEnded { v in
            withAnimation(.spring(duration: 0.3)) { pull = 0 }
            if v.translation.height < -34 || v.predictedEndTranslation.height < -120 { tap(); open() }
        })
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(notice.map { "notice-" + $0.id } ?? "card")
    }
    private struct Lift: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View { c.label.offset(y: c.isPressed ? -5 : 0).animation(.easeOut(duration: 0.14), value: c.isPressed) }
    }
}

// MARK: ثلج ومطر

/// ينزل على السترة. يرسمه النظام، فلا يشغل التطبيق
struct Falling: UIViewRepresentable {
    let kind: Air.Falling
    func makeUIView(context: Context) -> Sheet { let v = Sheet(); v.kind = kind; return v }
    func updateUIView(_ v: Sheet, context: Context) { if v.kind != kind { v.kind = kind; v.build() } }

    final class Sheet: UIView {
        var kind = Air.Falling.snow
        override class var layerClass: AnyClass { CAEmitterLayer.self }
        private var made = CGSize.zero
        override func layoutSubviews() {
            super.layoutSubviews()
            clipsToBounds = true
            if made != bounds.size, bounds.width > 0 { made = bounds.size; build() }
        }
        func build() {
            guard let e = layer as? CAEmitterLayer, !UIAccessibility.isReduceMotionEnabled else { return }
            let snow = kind == .snow
            e.emitterShape = .line
            e.emitterPosition = CGPoint(x: bounds.midX, y: -12)
            e.emitterSize = CGSize(width: bounds.width * 1.3, height: 1)
            e.emitterCells = (snow ? [0.85, 0.5, 0.28] : [0.6, 0.35]).map { size in
                let c = CAEmitterCell()
                c.contents = Self.drop(snow).cgImage
                c.contentsScale = 3
                c.birthRate = Float(snow ? 2.0 / size : 18)
                c.lifetime = Float(snow ? 26 : 3.4)
                c.velocity = CGFloat(snow ? 34 * size + 16 : 330 * size + 150)
                c.velocityRange = snow ? 9 : 40
                c.emissionLongitude = .pi
                c.emissionRange = snow ? 0.5 : 0.02
                c.xAcceleration = snow ? 1.2 : -10
                c.scale = CGFloat(size)
                c.scaleRange = 0.12
                c.spin = snow ? 0.4 : 0
                c.alphaRange = 0.25
                c.color = UIColor.white.withAlphaComponent(snow ? 0.34 + size * 0.42 : 0.26).cgColor
                return c
            }
            e.beginTime = CACurrentMediaTime() - (snow ? 26 : 4)      // كأنه ينزل من قبل أن تفتح التطبيق
        }
        private static func drop(_ snow: Bool) -> UIImage {
            let s = snow ? CGSize(width: 7, height: 7) : CGSize(width: 1.4, height: 17)
            return UIGraphicsImageRenderer(size: s).image { c in
                if snow {
                    let g = CGGradient(colorsSpace: nil, colors: [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.85).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.45, 1])!
                    c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 3.5, y: 3.5), startRadius: 0, endCenter: CGPoint(x: 3.5, y: 3.5), endRadius: 3.5, options: [])
                } else {
                    UIColor.white.setFill()
                    UIBezierPath(roundedRect: CGRect(origin: .zero, size: s), cornerRadius: 0.7).fill()
                }
            }
        }
    }
}
