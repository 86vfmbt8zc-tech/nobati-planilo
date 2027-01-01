import SwiftUI

// هيكل التطبيق: أربع صفحات على حزام الخصر، وما عداها يصعد فوقها ويرجع

/// صفحة تُطلب من أي مكان
enum Page: Identifiable, Equatable {
    case day(Date), team(Date?), month, pay, road, tailor(DayKind), settings, key, harvest(String), end(Interval)
    var id: String {
        switch self {
        case .day(let d): return "day" + dayKey(d)
        case .team(let d): return "team" + (d.map(dayKey) ?? "")
        case .month: return "month"
        case .pay: return "pay"
        case .road: return "road"
        case .tailor: return "tailor"
        case .settings: return "settings"
        case .key: return "key"
        case .harvest(let m): return "harvest" + m
        case .end(let s): return "end\(Int(s.start.timeIntervalSince1970))"
        }
    }
}

/// من أين طُلبت الصفحة: ضغطة طويلة على الأيقونة، أو لمس الأداة
@MainActor
final class Gate: ObservableObject {
    static let shared = Gate()
    @Published var page: Page?
    func open(_ name: String) {
        switch name {
        case "team": page = .team(nil)
        case "month": page = .month
        case "pay": page = .pay
        default: break
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var commute = Commute.shared
    @ObservedObject private var changes = Changes.shared
    @ObservedObject private var gate = Gate.shared
    @ObservedObject private var overtime = Overtime.shared
    @AppStorage("harvestSeen") private var harvestSeen = ""
    @AppStorage("lang") private var lang = Lang.ar.rawValue
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase

    @State private var tab = Tab.today
    @State private var seen: Set<Tab> = [.today]
    @State private var day: Date?            // اليوم الظاهر على القميص
    @State private var teamDay: Date?
    @State private var asked = 0             // يزيد مع كل طلب ليوم بعينه من الفريق، ولو كان اليوم نفسه
    @State private var page: Page?
    @State private var nights = 0            // كم مرّ من منتصف ليل والتطبيق مفتوح
    @State private var grow: Grown?

    /// بدلة تكبر من مكانها في الخزانة حتى تملأ الشاشة
    struct Grown: Equatable { var attire: Attire?; var from: CGRect; var date: Date }

    init() {
        Gallery.shared.first(Attires.shared.of(Store.shared.days.first { rome.isDateInToday($0.date) } ?? DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: Date(), intervals: [])))
    }

    private var today: DayPlan {
        store.days.first { rome.isDateInToday($0.date) } ?? DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: rome.startOfDay(for: Date()), intervals: [])
    }
    private var days: [DayPlan] { [today] + store.coming(28).filter { !rome.isDateInToday($0.date) } }

    var body: some View {
        let _ = nights
        GeometryReader { geo in
            let size = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            ZStack(alignment: .top) {
                Ink.coal
                ZStack {
                    TodayPage(days: days, size: size, island: Self.island(geo.safeAreaInsets.top), active: tab == .today, day: $day, notice: notice, open: go)
                        .modifier(Shown(on: tab == .today, from: 1.04, calm: calm))
                    if seen.contains(.days) {
                        WardrobePage(days: days, size: size, top: geo.safeAreaInsets.top, active: tab == .days, open: go, pick: wear)
                            .modifier(Shown(on: tab == .days, drop: 24, calm: calm))
                    }
                    if seen.contains(.team) {
                        TeamPage(day: teamDay, asked: asked, size: size, top: geo.safeAreaInsets.top).modifier(Shown(on: tab == .team, drop: 24, calm: calm))
                    }
                    if seen.contains(.pay) {
                        PayPage(size: size, top: geo.safeAreaInsets.top) { go($0) }.modifier(Shown(on: tab == .pay, drop: 24, calm: calm))
                    }
                }
                .id(lang)            // لغة أخرى: تُرسم الصفحات من جديد، وما فوقها يبقى مفتوحًا
                // بلا رقم تنزل البدلة تحت الصفحات وهي تخفت، فتختفي دفعة واحدة
                if let g = grow { Growing(piece: g, size: size).zIndex(1) }
                VStack { Spacer(minLength: 0); Sash(size: size, tab: Binding(get: { tab }, set: { turn($0) })) }.zIndex(2)
            }
            .frame(width: size.width, height: size.height)
            .offset(y: -geo.safeAreaInsets.top)
        }
        .background { Ink.coal.ignoresSafeArea() }
        .ignoresSafeArea(.keyboard)
        .preferredColorScheme(.dark)
        .sheet(item: $page) { p in
            Group {
                switch p {
                case .day(let d): DayPage(plan: plan(d), away: go)
                case .month: MonthPage()
                case .road: RoadPage()
                case .tailor(let k): TailorPage(kind: k)
                case .settings: Portal()
                case .key: KeyPage()
                case .harvest(let m): HarvestPage(month: m)
                case .end(let s): TapePage(shift: s)
                case .team, .pay: EmptyView()
                }
            }
            .modifier(Tongue())
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in nights += 1 }
        .onChange(of: gate.page, initial: true) { _, p in
            guard let p else { return }
            gate.page = nil
            go(p)
        }
        .onChange(of: phase, initial: true) { _, p in
            if p == .background { finish { await Gallery.shared.close() } } else { Gallery.shared.wake() }
        }
        // المكان يتجدّد كل دقيقة ما دامت الصفحة أمامك
        .task {
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active { commute.locateNow() }
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            }
        }
        #if DEBUG
        .task { await tour() }
        #endif
    }

    /// منتصف الجزيرة من أعلى الشاشة. بلا جزيرة ينزل البابيون قليلًا تحت الكاميرا
    private static func island(_ top: CGFloat) -> CGFloat { top > 51 ? top - 29.5 : top > 30 ? 42 : 34 }

    private func plan(_ d: Date) -> DayPlan {
        rome.isDateInToday(d) ? today : store.days.first { rome.isDate($0.date, inSameDayAs: d) } ?? DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: d, intervals: [])
    }

    // MARK: التنقّل

    private func turn(_ t: Tab) {
        seen.insert(t)
        if t == .today, tab == .today { return }
        withAnimation(.easeOut(duration: 0.26)) { tab = t }
    }

    /// صفحات الحزام تتبدّل في مكانها، والبقية تصعد. وإذا كانت صفحة مفتوحة تنزل أولًا
    private func go(_ p: Page) {
        switch p {
        case .team(let d): page = nil; if let d { teamDay = d; asked += 1 }; turn(.team)
        case .pay: page = nil; turn(.pay)
        default:
            guard page != nil else { page = p; return }
            page = nil
            Task { try? await Task.sleep(for: .seconds(0.45)); page = p }
        }
    }

    /// بدلة من الخزانة: تكبر حتى تصير هي الشاشة
    private func wear(_ p: DayPlan, _ from: CGRect) {
        guard grow == nil else { return }
        tap()
        day = p.date
        guard !calm, !Demo.still else { return turn(.today) }
        grow = Grown(attire: Attires.shared.of(p), from: from, date: p.date)
        Task {
            try? await Task.sleep(for: .seconds(0.25 * Demo.pace))
            tab = .today                    // القميص الكبير يُرسم تحتها
            try? await Task.sleep(for: .seconds(0.06 * Demo.pace))
            withAnimation(.easeOut(duration: 0.22 * Demo.pace)) { grow = nil }
        }
    }

    // MARK: ما ينتظر منك شيئًا

    /// الأهم وحده يظهر على البطاقة في الحزام
    private var notice: Notice? {
        if !store.shiftsState.isEmpty {
            return Notice(id: "key", icon: "key.fill", title: store.shiftsState == "badkey" ? tr("المفتاح غير صحيح", "Wrong key", "Falscher Schlüssel", "Chiave errata") : tr("أدخل مفتاح الفريق", "Enter the team key", "Team-Schlüssel eingeben", "Inserisci la chiave del team"),
                          line: tr("به تظهر نوباتك وزملاؤك", "It opens your shifts and your team", "Er zeigt deine Schichten und dein Team", "Mostra i tuoi turni e il team")) { go(.key) }
        }
        if let a = store.alert {
            return Notice(id: "alert", icon: "exclamationmark.triangle.fill", title: a, line: tr("المس لفتح صفحة كلمة السر", "Tap to open the password page", "Tippen, um die Passwortseite zu öffnen", "Tocca per aprire la pagina della password")) {
                if let u = URL(string: Store.secretsPage) { UIApplication.shared.open(u) }
            }
        }
        if let l = overtime.late, let s = overtime.shift(l.start) {
            return Notice(id: "late", icon: "ruler", title: l.title, line: l.line) { go(.end(s)) }
        }
        if let s = overtime.running {
            return Notice(id: "stop", icon: "ruler", title: tr("وقتك الإضافي يُحسب", "Counting your extra time", "Überstunden laufen", "Straordinario in corso"), line: tr("المسها حين تنتهي", "Tap when you're done", "Tippen, wenn du fertig bist", "Tocca quando hai finito")) { go(.end(s)) }
        }
        if let s = overtime.still {
            return Notice(id: "stay", icon: "ruler", title: tr("ما زلت تعمل؟", "Still working?", "Arbeitest du noch?", "Lavori ancora?"), line: tr("وقتك انتهى \(ltr(clockText(s.planned))). المسها فيكمل الحساب", "Your shift ended at \(clockText(s.planned)). Tap to keep counting", "Schichtende war \(clockText(s.planned)). Tippen, dann zählt es weiter", "Il turno è finito alle \(clockText(s.planned)). Tocca per continuare")) {
                haptic(.success)
                finish { await Overtime.shared.stay(s.start) }
            }
        }
        if let c = changes.fresh.last {
            return Notice(id: "change", icon: "arrow.triangle.2.circlepath", title: tr("الفندق غيّر ", "Changed: ", "Geändert: ", "Cambiato: ") + relativeDayName(c.day), line: ChangeLine.text(c)) {
                day = days.first { rome.isDate($0.date, inSameDayAs: c.day) }?.date ?? day
                go(.day(c.day))
                Task { try? await Task.sleep(for: .seconds(0.8)); changes.read() }
            }
        }
        if let m = store.slips.last, m.month != harvestSeen, let d = m.date {
            let name = monthNames[rome.component(.month, from: d) - 1]
            return Notice(id: "harvest", icon: "sparkles", title: tr("حصاد \(name) جاهز", "Your \(name) recap is ready", "Dein Rückblick auf \(name)", "Il riepilogo di \(name) è pronto"),
                          line: tr("شهرك في نصف دقيقة", "Your month in half a minute", "Dein Monat in einer halben Minute", "Il tuo mese in mezzo minuto")) { go(.harvest(m.month)) }
        }
        return nil
    }

    #if DEBUG
    /// التصوير يفتح الصفحة المطلوبة من سطر التشغيل: ‎-open month
    private func tour() async {
        guard let n = UserDefaults.standard.string(forKey: "open") else { return }
        try? await Task.sleep(for: .seconds(3.2))
        switch n {
        case "days": turn(.days)
        case "team": go(.team(nil))
        case "month": page = .month
        case "pay": go(.pay)
        case "road": page = .road
        case "tailor": page = .tailor(.whole)
        case "settings": page = .settings
        case "harvest": page = .harvest(store.slips.last?.month ?? "")
        case "today": page = .day(today.date)
        case "end": if let s = today.shifts.first { page = .end(s) }
        case "posters":
            let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            var l: [UIImage?] = [Poster.image(WeekPoster(days: store.coming(7))), days.dropFirst(2).first.map { Poster.image(DayPoster(plan: $0)) } ?? nil, store.nextRest.map { Poster.image(DayPoster(plan: $0)) } ?? nil]
            if let s = store.slips.last, let h = Harvest(s, store.slips) { l.append(Poster.image(HarvestPoster(harvest: h))) }
            for (i, im) in l.enumerated() { try? im?.pngData()?.write(to: dir.appendingPathComponent("isl-poster-\(i).png")) }
        default: if let i = Int(n), days.indices.contains(i) { day = days[i].date }
        }
    }
    #endif
}

/// صفحة ظاهرة أو تنتظر دورها خلف الظاهرة، وتبقى حيث تركتها
private struct Shown: ViewModifier {
    let on: Bool
    var from: CGFloat = 1
    var drop: CGFloat = 0
    let calm: Bool
    func body(content: Content) -> some View {
        content
            .scaleEffect(on || calm ? 1 : from)
            .offset(y: on || calm ? 0 : drop)
            .opacity(on ? 1 : 0)
            .allowsHitTesting(on)
            .accessibilityHidden(!on)
            .zIndex(on ? 1 : 0)
    }
}

/// البدلة المختارة تكبر حول قميصها حتى يملأ الشاشة، ثم يظهر القميص الكبير مكانها
private struct Growing: View {
    let piece: HomeView.Grown
    let size: CGSize
    @State private var on = false
    var body: some View {
        let f = piece.from, big = size.width / max(1, f.width) * 2.9
        // منتصف القميص في صورة البدلة
        let at = UnitPoint(x: 0.5, y: 0.40)
        ZStack(alignment: .topLeading) {
            Ink.coal.opacity(on ? 1 : 0)
            Hanging(attire: piece.attire, width: f.width, big: true)
                .scaleEffect(on ? big : 1, anchor: at)
                .offset(x: on ? size.width / 2 - f.width * 0.5 : f.minX, y: on ? size.height * 0.46 - f.width * 1.68 * at.y : f.minY)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
        .clipped().allowsHitTesting(false).accessibilityHidden(true)
        .onAppear { withAnimation(.timingCurve(0.5, 0, 0.3, 1, duration: 0.34).speed(1 / Demo.pace)) { on = true } }
        .transition(.opacity)
    }
}

enum ChangeLine {
    static func text(_ c: Change) -> String {
        func say(_ l: [String]) -> String { l.isEmpty ? restWord : l.map { ltr($0) }.joined(separator: andWord) }
        return tr("كان \(say(c.old))، وصار \(say(c.new))", "Was \(say(c.old)), now \(say(c.new))", "War \(say(c.old)), jetzt \(say(c.new))", "Era \(say(c.old)), ora \(say(c.new))")
    }
}

/// شريط يدعوك إلى شيء: علامة منسوجة تُلمس
struct NoticeBar: View {
    let icon: String, title: String, line: String
    let action: () -> Void
    var body: some View {
        Button { tap(); action() } label: {
            HStack(spacing: 13) {
                Badge(icon: icon, side: 42)
                VStack(alignment: .leading, spacing: -2) {
                    Text(title).font(.suit(23, .semi)).foregroundStyle(Ink.chalk)
                    Text(line).font(.suit(18)).foregroundStyle(Ink.ash)
                }
                .lineLimit(1).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Ink.ash)
            }
            .padding(.horizontal, 17).padding(.vertical, 14).label(14).contentShape(Rectangle())
        }
        .buttonStyle(Squeeze())
        .accessibilityElement(children: .combine)
    }
}
