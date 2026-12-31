import SwiftUI

// الصفحة الأولى: يومك حيًّا في الأعلى، ثم أبواب الصفحات، ثم أيامك القادمة بطاقات فوق بعضها.
// المس بطاقة فترتفع وتتجمع البقية في الأسفل. اسحبها إلى تحت فترجع إلى مكانها

/// صفحة تفتح فوق الأولى
enum Page: Identifiable, Equatable {
    case team(Date?), month, pay, road, looks(DayKind), settings, harvest(String)
    var id: String {
        switch self {
        case .team(let d): return "team" + (d.map(dayKey) ?? "")
        case .month: return "month"
        case .pay: return "pay"
        case .road: return "road"
        case .looks: return "looks"
        case .settings: return "settings"
        case .harvest(let m): return "harvest" + m
        }
    }
    /// الباب الذي تكبر منه وترجع إليه
    var door: String? {
        switch self {
        case .team(nil): return "team"
        case .month: return "month"
        case .pay: return "pay"
        case .road: return "road"
        case .looks, .settings: return "more"
        default: return nil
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
    @ObservedObject private var looks = Looks.shared
    @ObservedObject private var notes = Notes.shared
    @ObservedObject private var changes = Changes.shared
    @ObservedObject private var stays = Stays.shared
    @ObservedObject private var gate = Gate.shared
    @AppStorage("harvestSeen") private var harvestSeen = ""
    @AppStorage("lang") private var lang = Lang.ar.rawValue

    /// البطاقة المفتوحة، ومعها يومها: لو سقط من الجدول وهي مفتوحة تبقى حتى تغلقها
    private struct Shown { var plan: DayPlan; var from: CGRect; var token = UUID(); var day: Date { plan.date } }
    /// أماكن الكومتين وبطاقة اليوم في الشاشة. لا تعيد الرسم عند كل حركة تمرير
    private final class Place { var hero = CGRect.zero, first = CGRect.zero, second = CGRect.zero }

    @State private var place = Place()
    @State private var risen = false
    @State private var stretch: CGFloat = 0
    @State private var shown: Shown?
    @State private var piled = false          // البقية متجمعة في الأسفل
    @State private var settled = false        // انتهت الحركة، والكومة الآن فوق الصفحة المفتوحة
    @State private var leaving = false
    @State private var page: Page?
    @State private var nights = 0             // كم مرّ من منتصف ليل والتطبيق مفتوح
    @Namespace private var doors

    private let strip = DayFace.strip

    private var today: DayPlan {
        store.days.first { rome.isDateInToday($0.date) } ?? DayPlan(raw: RemoteDay(date: "-", off: false, times: nil), date: rome.startOfDay(for: Date()), intervals: [])
    }
    private var coming: [DayPlan] { store.coming().filter { !rome.isDateInToday($0.date) } }

    var body: some View {
        let _ = nights
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color(.systemGroupedBackground).ignoresSafeArea()
                list(geo.size, geo.safeAreaInsets.bottom).id(lang)      // لغة أخرى: تُرسم الصفحة من جديد، وما فوقها يبقى مفتوحًا
                if let s = shown {
                    DayPage(plan: plan(s.day) ?? s.plan, from: s.from, size: geo.size, bottom: geo.safeAreaInsets.bottom, leaving: leaving, settled: settled, pile: settled ? pile(s.day) : [], close: hide) { page = $0 }
                        .id(s.token)
                        .transition(.identity)
                }
                // ما يمر تحت الساعة والبطارية يذوب، فلا يختلط بهما
                LinearGradient(stops: [.init(color: Color(.systemGroupedBackground), location: 0.35), .init(color: Color(.systemGroupedBackground).opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: geo.safeAreaInsets.top + 5).offset(y: -geo.safeAreaInsets.top)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            .coordinateSpace(name: "home")
        }
        .sheet(item: $page) { p in
            Group {
                switch p {
                case .team(let d): TeamPage(day: d)
                case .month: MonthPage()
                case .pay: PayPage()
                case .road: RoadPage()
                case .looks(let k): LooksPage(kind: k)
                case .settings: Portal()
                case .harvest(let m): HarvestPage(month: m)
                }
            }
            .modifier(Tongue())
            .grown(from: p.door, in: doors)
        }
        // الباب مكان شاشة الإقلاع تمامًا، ثم ينفتح حين تجهز الصفحة خلفه
        .onAppear {
            guard !Doors.opened else { risen = true; return }
            #if DEBUG
            if Demo.still { Doors.skip(); risen = true; return }
            #endif
            Doors.close()
            Task {
                try? await Task.sleep(for: .seconds(0.12))
                // فُتح في الخلفية: ينتظر حتى تراه
                while UIApplication.shared.applicationState != .active { try? await Task.sleep(for: .seconds(0.1)) }
                Doors.open { risen = true }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in nights += 1 }
        .onChange(of: gate.page, initial: true) { _, p in
            guard let p else { return }
            gate.page = nil
            page = p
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

    private func plan(_ d: Date) -> DayPlan? { rome.isDateInToday(d) ? today : store.days.first { rome.isDate($0.date, inSameDayAs: d) } }

    // MARK: القائمة

    private func list(_ size: CGSize, _ bottom: CGFloat) -> some View {
        let w = max(0, size.width - 32), all = coming, near = Array(all.prefix(6)), later = Array(all.dropFirst(6))
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    header
                    notices.padding(.horizontal, 16)
                }
                .opacity(piled ? 0 : 1).modifier(Rise(up: risen, turn: 0, from: 16))

                hero(w, size, bottom).padding(.horizontal, 16)

                Tiles(open: { page = $0 }, doors: doors)
                    .padding(.horizontal, 16).padding(.top, 14)
                    .opacity(piled ? 0 : 1).modifier(Rise(up: risen, turn: 2))

                WeekCard()
                    .padding(.horizontal, 16).padding(.top, 10)
                    .opacity(piled ? 0 : 1).modifier(Rise(up: risen, turn: 3))

                if !near.isEmpty {
                    title(tr("أيامك القادمة", "Coming days", "Kommende Tage", "Prossimi giorni"), restLine).opacity(piled ? 0 : 1).modifier(Rise(up: risen, turn: 4))
                    deck(near, w, size, bottom, total: all.count, base: 0) { place.first = $0 } at: { place.first }
                }
                if !later.isEmpty {
                    title(tr("بعدها", "After that", "Danach", "Più avanti"), nil).opacity(piled ? 0 : 1)
                    deck(later, w, size, bottom, total: all.count, base: near.count) { place.second = $0 } at: { place.second }
                }
                if store.shiftsState.isEmpty { foot.opacity(piled ? 0 : 1) }
            }
            .padding(.bottom, 26)
        }
        .modifier(Stretch(value: $stretch))
        .scrollDisabled(piled)
        .scrollIndicators(.hidden)
        .allowsHitTesting(shown == nil)
        .accessibilityHidden(shown != nil)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(appName).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            if store.loading { ProgressView().controlSize(.small).transition(.opacity) }
            Spacer()
            GlassGroup {
                HStack(spacing: 10) {
                    Button { tap(); Poster.shareWeek() } label: { Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .semibold)).frame(width: 24, height: 24) }
                        .accessibilityLabel(tr("شارك أسبوعك", "Share your week", "Woche teilen", "Condividi la settimana")).accessibilityIdentifier("share")
                    Menu {
                        Button(tr("شكل البطاقات", "Card style", "Kartenstil", "Stile delle schede"), systemImage: "paintbrush") { page = .looks(today.kind) }
                        if let m = store.slips.last?.month { Button(tr("حصادك", "Your recap", "Dein Rückblick", "Il tuo riepilogo"), systemImage: "sparkles") { page = .harvest(m) } }
                        Button(tr("الإعدادات", "Settings", "Einstellungen", "Impostazioni"), systemImage: "gearshape") { page = .settings }.accessibilityIdentifier("settings")
                    } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).frame(width: 24, height: 24) }
                        .source(of: "more", in: doors, round: 24)
                        .accessibilityLabel(tr("المزيد", "More", "Mehr", "Altro")).accessibilityIdentifier("more")
                }
            }
        }
        .glassy(.circle)
        .animation(.default, value: store.loading)
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
    }

    private func title(_ t: String, _ note: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(t).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let note { Label(note, systemImage: "leaf.fill").font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
        }
        .padding(.horizontal, 22).padding(.top, 24).padding(.bottom, 11)
    }
    private var restLine: String? {
        store.nextRest.map { d in
            let day = relativeDayName(d.date)
            return tr("راحتك \(day)", "Off \(day)", "\(day.firstUp) frei", "Riposo \(day)")
        }
    }

    private var foot: some View {
        Group {
            if let last = coming.last {
                Text(tr("الجدول منشور حتى \(dayNames[rome.component(.weekday, from: last.date) - 1]) \(dayMonth(last.date))", "The schedule is out until \(dayNames[rome.component(.weekday, from: last.date) - 1]), \(dayMonth(last.date))",
                        "Der Plan steht bis \(dayNames[rome.component(.weekday, from: last.date) - 1]), \(dayMonth(last.date))", "L'orario è pubblicato fino a \(dayNames[rome.component(.weekday, from: last.date) - 1]) \(dayMonth(last.date))"))
            } else if !store.loading {
                Text(tr("لا جدول منشورًا للأيام القادمة", "No schedule published for the coming days", "Noch kein Plan für die nächsten Tage", "Nessun orario pubblicato per i prossimi giorni"))
            }
        }
        .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 22).padding(.top, 16)
    }

    // MARK: ما ينتظر منك شيئًا

    @ViewBuilder private var notices: some View {
        VStack(spacing: 10) {
            if !store.shiftsState.isEmpty {
                TeamKeyCard(bad: store.shiftsState == "badkey", title: tr("أدخل مفتاح الفريق لعرض نوباتك", "Enter the team key to see your shifts", "Team-Schlüssel eingeben, um deine Schichten zu sehen", "Inserisci la chiave del team per vedere i tuoi turni"))
            }
            if let a = store.alert {
                NoticeBar(icon: "exclamationmark.triangle.fill", title: a, line: tr("المس لفتح صفحة كلمة السر", "Tap to open the password page", "Tippen, um die Passwortseite zu öffnen", "Tocca per aprire la pagina della password"), hue: .wine) {
                    if let u = URL(string: Store.secretsPage) { UIApplication.shared.open(u) }
                }
            }
            if let c = changes.fresh.last {
                NoticeBar(icon: "arrow.triangle.2.circlepath", title: tr("تغيّر جدول ", "Schedule changed: ", "Plan geändert: ", "Orario cambiato: ") + relativeDayName(c.day), line: ChangeLine.text(c), hue: .navy) {
                    let d = c.day
                    if rome.isDateInToday(d) { show(d, place.hero) } else { jump(d) }
                    Task { try? await Task.sleep(for: .seconds(0.6)); changes.read() }
                }
                .accessibilityIdentifier("change-bar")
            }
            if let m = store.slips.last, m.month != harvestSeen, let d = m.date {
                NoticeBar(icon: "sparkles", title: tr("حصاد \(monthNames[rome.component(.month, from: d) - 1]) جاهز", "Your \(monthNames[rome.component(.month, from: d) - 1]) recap is ready", "Dein Rückblick auf \(monthNames[rome.component(.month, from: d) - 1])", "Il riepilogo di \(monthNames[rome.component(.month, from: d) - 1]) è pronto"),
                          line: tr("شاهد شهرك في نصف دقيقة", "Your month in half a minute", "Dein Monat in einer halben Minute", "Il tuo mese in mezzo minuto"), hue: .green) { page = .harvest(m.month) }
                    .accessibilityIdentifier("harvest-bar")
            }
        }
        .padding(.bottom, hasNotice ? 14 : 0)
    }
    private var hasNotice: Bool { !store.shiftsState.isEmpty || store.alert != nil || !changes.fresh.isEmpty || (store.slips.last.map { $0.month != harvestSeen } ?? false) }

    // MARK: البطاقات

    private func hero(_ w: CGFloat, _ size: CGSize, _ bottom: CGFloat) -> some View {
        let p = today, out = shown.map { rome.isDate($0.day, inSameDayAs: p.date) } ?? false
        return Button { show(p.date, place.hero) } label: {
            TodayCard(plan: p, width: w)
        }
        .buttonStyle(Squeeze(by: 0.985))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
        .accessibilityIdentifier("today")
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("home")) } action: { if !piled { place.hero = $0 } }
        .opacity(out ? 0 : piled ? 0 : 1)
        .offset(y: piled && !out ? 120 : 0)
        .modifier(Rise(up: risen, turn: 1))
    }

    private func deck(_ l: [DayPlan], _ w: CGFloat, _ size: CGSize, _ bottom: CGFloat, total: Int, base: Int, put: @escaping (CGRect) -> Void, at: @escaping () -> CGRect) -> some View {
        let tall = DayFace.tall(w)
        return ZStack(alignment: .top) {
            ForEach(Array(l.enumerated()), id: \.element.date) { i, p in
                let out = shown.map { rome.isDate($0.day, inSameDayAs: p.date) } ?? false
                let depth = depthOf(base + i, total)
                DayButton(info: CardInfo(p, guise: looks[p.kind]), width: w) { show(p.date, at().offsetBy(dx: 0, dy: slot(i))) }
                    .scaleEffect(piled && !out ? 1 - CGFloat(min(depth, 2)) * 0.045 : 1, anchor: .top)
                    .offset(y: piled && !out ? Self.pileTop(size.height, bottom, depth) - at().minY : slot(i))
                    .modifier(Rise(up: risen, turn: i + 5))
                    .opacity(out || (piled && depth > 2) ? 0 : 1)
                    .zIndex(Double(i))
                    .accessibilityIdentifier("card-\(base + i)")
            }
        }
        .frame(maxWidth: .infinity, minHeight: tall + CGFloat(max(0, l.count - 1)) * strip, alignment: .top)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("home")) } action: { if !piled { put($0) } }
        .padding(.horizontal, 16)
        .zIndex(piled ? 5 : 0)
    }
    private func slot(_ i: Int) -> CGFloat { CGFloat(i) * (strip + min(stretch, 180) * 0.12) }
    /// ترتيب البطاقة في الكومة: الأمامية صفر، بلا المفتوحة
    private func depthOf(_ i: Int, _ total: Int) -> Int {
        let open = shown.flatMap { s in coming.firstIndex { rome.isDate($0.date, inSameDayAs: s.day) } }
        return total - 1 - i - (open.map { $0 > i ? 1 : 0 } ?? 0)
    }
    static func pileTop(_ height: CGFloat, _ bottom: CGFloat, _ depth: Int) -> CGFloat { height + bottom - 74 - CGFloat(min(depth, 2)) * 10 }

    /// ثلاث بطاقات تنتظر أسفل الشاشة، من الخلف إلى الأمام
    private func pile(_ day: Date) -> [CardInfo] { coming.filter { !rome.isDate($0.date, inSameDayAs: day) }.suffix(3).map { CardInfo($0, guise: looks[$0.kind]) } }

    // MARK: الفتح والإغلاق

    private func show(_ d: Date, _ from: CGRect) {
        guard shown == nil, from.width > 0, let p = plan(d) else { return }
        tap()
        leaving = false
        settled = false
        let s = Shown(plan: p, from: from)
        shown = s
        withAnimation(.spring(duration: 0.45, bounce: 0.10).speed(1 / Demo.pace)) { piled = true }
        Task {
            try? await Task.sleep(for: .seconds(0.55 * Demo.pace))
            if shown?.token == s.token, !leaving { settled = true }
        }
    }
    /// البطاقة ترجع إلى مكانها أولًا، ثم تُرفع النسخة التي كانت فوق القائمة
    private func hide() {
        guard let token = shown?.token, !leaving else { return }
        tap(.soft)
        settled = false
        leaving = true
        withAnimation(.spring(duration: 0.42, bounce: 0.06).speed(1 / Demo.pace)) { piled = false }
        Task {
            try? await Task.sleep(for: .seconds(0.46 * Demo.pace))
            if shown?.token == token { shown = nil; leaving = false }
        }
    }
    private func jump(_ d: Date) {
        guard let i = coming.firstIndex(where: { rome.isDate($0.date, inSameDayAs: d) }) else { return }
        let first = i < 6
        show(d, (first ? place.first : place.second).offsetBy(dx: 0, dy: slot(first ? i : i - 6)))
    }

    #if DEBUG
    /// التصوير يفتح الصفحة المطلوبة من سطر التشغيل: ‎-open month
    private func tour() async {
        guard let n = UserDefaults.standard.string(forKey: "open") else { return }
        try? await Task.sleep(for: .seconds(3.2))
        switch n {
        case "team": page = .team(nil)
        case "month": page = .month
        case "pay": page = .pay
        case "road": page = .road
        case "looks": page = .looks(.whole)
        case "settings": page = .settings
        case "harvest": page = .harvest(store.slips.last?.month ?? "")
        case "today": show(today.date, place.hero)
        case "posters":
            let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            var l: [UIImage?] = [Poster.image(WeekPoster(days: store.coming(7))), coming.dropFirst().first.map { Poster.image(DayPoster(plan: $0)) } ?? nil, store.nextRest.map { Poster.image(DayPoster(plan: $0)) } ?? nil]
            if let s = store.slips.last, let h = Harvest(s, store.slips) { l.append(Poster.image(HarvestPoster(harvest: h))) }
            for (i, im) in l.enumerated() { try? im?.pngData()?.write(to: dir.appendingPathComponent("isl-poster-\(i).png")) }
        default: if let i = Int(n), coming.indices.contains(i) { jump(coming[i].date) }
        }
    }
    #endif
}

/// بطاقة تُضغط. هي وظلها صورة واحدة، فلا يُعاد حسابهما عند كل حركة
private struct DayButton: View {
    let info: CardInfo
    let width: CGFloat
    let action: () -> Void
    var body: some View {
        Button(action: action) { Shaded(face: DayFace(info: info, width: width)).equatable() }.buttonStyle(Press())
    }
    /// ظلها على ما خلفها فقط، لا على جانبي الكومة
    private struct Shaded: View, Equatable {
        let face: DayFace
        var body: some View { face.shadow(color: .black.opacity(0.24), radius: 6, y: -1).padding(.vertical, 14).drawingGroup().padding(.vertical, -14) }
    }
    private struct Press: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View {
            c.label.offset(y: c.isPressed ? -5 : 0).animation(.easeOut(duration: 0.14), value: c.isPressed)
        }
    }
}

/// شريط واحد لكل ما ينتظر منك شيئًا
struct NoticeBar: View {
    let icon: String, title: String, line: String
    let hue: Hue
    let action: () -> Void
    var body: some View {
        Button { tap(); action() } label: {
            HStack(spacing: 13) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(Ink.gilt).frame(width: 42, height: 42).background(.white.opacity(0.13), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).lineLimit(2).minimumScaleFactor(0.85)
                    Text(line).font(.subheadline).opacity(0.9).lineLimit(1).minimumScaleFactor(0.75)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).opacity(0.75)
            }
            .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 12)
            .slab(hue.tone.top.color, hue.tone.body.mix(hue.tone.top, 0.4).color)
            .contentShape(Rectangle())
        }
        .buttonStyle(Squeeze())
    }
}

enum ChangeLine {
    static func text(_ c: Change) -> String {
        func say(_ l: [String]) -> String { l.isEmpty ? restWord : l.map { ltr($0) }.joined(separator: andWord) }
        return tr("كان \(say(c.old))، وصار \(say(c.new))", "Was \(say(c.old)), now \(say(c.new))", "War \(say(c.old)), jetzt \(say(c.new))", "Era \(say(c.old)), ora \(say(c.new))")
    }
}

// MARK: أبواب الصفحات

private struct Tiles: View {
    let open: (Page) -> Void
    let doors: Namespace.ID
    @EnvironmentObject private var store: Store
    @ObservedObject private var commute = Commute.shared

    var body: some View {
        let far = commute.routes
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                tile("team", .petrol, tr("الفريق", "Team", "Team", "Team"), teamLine, .team(nil)) { Faces(names: names) }
                tile("month", .navy, tr("الشهر", "Month", "Monat", "Mese"), monthNames[rome.component(.month, from: Date()) - 1].firstUp, .month) { MiniMonth(days: store.days) }
                tile("pay", .green, tr("الراتب", "Pay", "Gehalt", "Stipendio"), payLine, .pay) { Coin() }
            }
            if let far {
                let r = far.list.first { $0.by == commute.chosen }
                Button { tap(); open(.road) } label: {
                    HStack(spacing: 13) {
                        Image(systemName: commute.chosen.icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(Ink.gilt).frame(width: 42, height: 42).background(.white.opacity(0.13), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("الطريق إلى العمل", "Way to work", "Arbeitsweg", "Strada per il lavoro")).font(.headline)
                            Text(tr("تبعد \(distanceText(far.meters))", "\(distanceText(far.meters)) away", "\(distanceText(far.meters)) entfernt", "a \(distanceText(far.meters))")).font(.subheadline).opacity(0.9)
                        }
                        Spacer(minLength: 6)
                        if let s = r?.seconds { Text(minutesText(max(1, Int((s / 60).rounded(.up))))).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Ink.gilt) }
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).opacity(0.75)
                    }
                    .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 12)
                    .slab(Hue.graphite.tone.top.color, Hue.graphite.tone.body.color)
                }
                .buttonStyle(Squeeze())
                .source(of: "road", in: doors, round: 26)
                .accessibilityIdentifier("door-road")
            }
        }
    }

    private var names: [String] {
        let p = store.days.first { rome.isDateInToday($0.date) }
        return store.crew(Date()).filter { p == nil || p!.isRest || $0.shared(p!.intervals) > 0 }.map(\.name)
    }
    private var teamLine: String {
        guard store.teamState.isEmpty else { return "" }
        let n = names.count, off = store.days.first { rome.isDateInToday($0.date) }?.isRest ?? true
        return n == 0 ? tr("اليوم", "Today", "Heute", "Oggi") : off ? tr("في العمل \(loc("\(n)"))", "\(n) at work", "\(n) im Dienst", "\(n) al lavoro") : tr("معك \(loc("\(n)"))", "\(n) with you", "\(n) mit dir", "\(n) con te")
    }
    private var payLine: String { store.slips.last?.date.map { monthNames[rome.component(.month, from: $0) - 1].firstUp } ?? tr("كشوفك", "Payslips", "Abrechnungen", "Buste paga") }

    private func tile(_ id: String, _ hue: Hue, _ title: String, _ line: String, _ page: Page, @ViewBuilder _ art: () -> some View) -> some View {
        Button { tap(); open(page) } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [hue.tone.top.mix(hue.tone.low, 0.16).color, hue.tone.body.mix(hue.tone.top, 0.35).color], startPoint: .top, endPoint: .bottom)
                art().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Text(line).font(.caption).foregroundStyle(.white.opacity(0.85))
                }
                .lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 12).padding(.bottom, 10)
            }
            .frame(height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.6) }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .buttonStyle(Squeeze(by: 0.95))
        .source(of: id, in: doors, round: 20)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("door-" + id)
    }
}

/// دوائر متداخلة بأوائل الأسماء
private struct Faces: View {
    let names: [String]
    var body: some View {
        HStack(spacing: -9) {
            ForEach(Array(names.prefix(3).enumerated()), id: \.offset) { i, n in
                Text(String(n.prefix(1))).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(Color(hex: 0x0A2A34))
                    .frame(width: 32, height: 32).background([Ink.gilt, Ink.pale, Color(hex: 0xC9D9C6)][i], in: Circle())
                    .overlay { Circle().strokeBorder(Hue.petrol.tone.top.color, lineWidth: 2) }
                    .zIndex(Double(3 - i))
            }
            if names.isEmpty { Image(systemName: "person.3.fill").font(.system(size: 22)).foregroundStyle(Ink.gilt) }
        }
        .padding(11)
    }
}

/// الشهر نقاط: الذهبي يوم عمل، والخافت راحة، واليوم بحلقة
private struct MiniMonth: View {
    let days: [DayPlan]
    var body: some View {
        Canvas { c, s in
            let now = Date(), first = rome.date(from: rome.dateComponents([.year, .month], from: now))!
            let n = rome.range(of: .day, in: .month, for: now)!.count, lead = (rome.component(.weekday, from: first) + 5) % 7
            let step = min(s.width / 7, s.height / 6), today = rome.component(.day, from: now) - 1
            for i in 0..<n {
                let d = rome.date(byAdding: .day, value: i, to: first)!, k = i + lead
                let p = CGPoint(x: (CGFloat(Lang.now.rtl ? 6 - k % 7 : k % 7) + 0.5) * step, y: (CGFloat(k / 7) + 0.5) * step), r = step * 0.29
                let work = days.first { rome.isDate($0.date, inSameDayAs: d) }.map { !$0.isRest }
                let dot = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
                c.fill(dot, with: .color(work == true ? Ink.gilt : .white.opacity(work == nil ? 0.16 : 0.30)))
                if i == today { c.stroke(Path(ellipseIn: CGRect(x: p.x - r * 1.75, y: p.y - r * 1.75, width: r * 3.5, height: r * 3.5)), with: .color(.white), lineWidth: 1.3) }
            }
        }
        .frame(width: 66, height: 52).padding(9)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// وردة من خطوط متشابكة كالتي على أوراق النقد، وفي وسطها اليورو
private struct Coin: View {
    var body: some View {
        ZStack {
            Canvas { c, s in
                let m = CGPoint(x: s.width / 2, y: s.height / 2), r = Double(min(s.width, s.height)) / 2 - 1
                for j in 0..<9 {
                    let shift = Double(j) / 9 * 2 * .pi
                    var p = Path()
                    for i in 0...220 {
                        let t = Double(i) / 220 * 2 * .pi, q = r * (0.80 + 0.19 * sin(11 * t + shift))
                        let at = CGPoint(x: m.x + CGFloat(q * cos(t)), y: m.y + CGFloat(q * sin(t)))
                        if i == 0 { p.move(to: at) } else { p.addLine(to: at) }
                    }
                    c.stroke(p, with: .color(Ink.gilt.opacity(0.75)), lineWidth: 0.7)
                }
            }
            Image(systemName: "eurosign").font(.system(size: 17, weight: .bold)).foregroundStyle(Ink.pale)
        }
        .frame(width: 50, height: 50).padding(8)
        .accessibilityHidden(true)
    }
}
