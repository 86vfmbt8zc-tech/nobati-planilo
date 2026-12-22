import SwiftUI

let dayNames = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
private let monthNames = ["يناير", "فبراير", "مارس", "أبريل", "ماي", "جوان", "جويلية", "أوت", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]

// MARK: زجاج سائل مع بديل للإصدارات الأقدم
extension View {
    @ViewBuilder
    func glass(_ radius: CGFloat = 24, tint: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint), in: shape)
            } else {
                self.glassEffect(.regular, in: shape)
            }
        } else {
            self.background(.regularMaterial, in: shape)
        }
        #else
        self.background(.regularMaterial, in: shape)
        #endif
    }
}

struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 12) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

// خلفية النظام: أبيض في النهار وأسود في الليل
struct Backdrop: View {
    var body: some View {
        Color(.systemGroupedBackground).ignoresSafeArea()
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            TodayView().tabItem { Label("اليوم", systemImage: "house.fill") }
            TeamView().tabItem { Label("الفريق", systemImage: "person.3.fill") }
            SettingsView().tabItem { Label("الإعدادات", systemImage: "gearshape.fill") }
        }
        .tint(.green)
        .onAppear { LiquidTransition.shared.install() }
    }
}

#if DEBUG
// نسخة تجربة فقط (المحاكي): نفس تركيب تبويبات «ختم» (Tab API الجديد)، باش نجربو الانتقال عليها
@available(iOS 18.0, *)
struct LabRootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("lab.tabCustomization") private var customization = TabViewCustomization()
    var body: some View {
        VStack(spacing: 0) {
            TabView {
                Tab("اليوم", systemImage: "house.fill") { TodayView() }
                Tab("الفريق", systemImage: "person.3.fill") { TeamView() }
                Tab("الإعدادات", systemImage: "gearshape.fill") { SettingsView() }
                Tab("إضافي", systemImage: "star") { Text("إضافي") }
                    .customizationID("tab.extra")
                    .defaultVisibility(.hidden, for: .tabBar)
                    .customizationBehavior(.reorderable, for: .tabBar, .sidebar)
                    .hidden(horizontalSizeClass == .compact)
                TabSection("قسم") {
                    Tab("الكل", systemImage: "globe.desk") {
                        NavigationStack { Text("الكل") }
                    }
                }
                .defaultVisibility(.hidden, for: .tabBar)
                .hidden(horizontalSizeClass == .compact)
            }
            .tabViewStyle(.sidebarAdaptable)
            .tabViewCustomization($customization)
        }
        .tint(.green)
        .onAppear { LiquidTransition.shared.install() }
    }
}
#endif

private func dayTitle(_ d: Date) -> String {
    let wd = rome.component(.weekday, from: d) - 1
    return "\(dayNames[wd]) \(loc(String(rome.component(.day, from: d))))"
}

// MARK: اليوم
struct TodayView: View {
    @EnvironmentObject var store: Store

    var week: [DayPlan] { store.weekDays() }
    var todayPlan: DayPlan? { week.first }
    var weekTotal: Int { week.reduce(0) { $0 + store.earn($1.intervals.reduce(0) { $0 + $1.hours }) } }
    var weekHours: Double { week.reduce(0) { $0 + $1.intervals.reduce(0) { $0 + $1.hours } } }
    var workDays: Int { week.filter { !$0.intervals.isEmpty }.count }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                GlassGroup {
                    VStack(spacing: 12) {
                        header
                        if let a = store.alert { alertCard(a) }
                        hero
                        leaveCard
                        stats
                        miniWeeks
                        balance
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
    }

    var header: some View {
        let now = Date()
        let wd = rome.component(.weekday, from: now) - 1
        let day = rome.component(.day, from: now)
        let mo = rome.component(.month, from: now) - 1
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ميقات").font(.largeTitle.weight(.bold))
                Text("\(dayNames[wd]) \(loc(String(day))) \(monthNames[mo])")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if store.loading { ProgressView() }
        }
        .padding(.top, 8)
    }

    func alertCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.headline).foregroundStyle(.white)
            if let url = URL(string: Store.secretsPage) {
                Link(destination: url) {
                    Label("افتح GitHub وحدّث كلمة السر", systemImage: "arrow.up.forward.app")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(.white.opacity(0.25)))
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(24, tint: Color.orange.opacity(0.8))
    }

    @ViewBuilder var hero: some View {
        let today = todayPlan
        let hasToday = !(today?.intervals.isEmpty ?? true)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(hasToday ? "نوبتك اليوم" : "اليوم", systemImage: hasToday ? "briefcase.fill" : "moon.zzz.fill")
                    .font(.subheadline.weight(.medium))
                Spacer()
                if let p = today, let l = store.label(p) {
                    Label(l, systemImage: l == "المساء" ? "moon.fill" : "sun.max.fill")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.25)))
                }
            }
            if hasToday, let p = today {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(p.intervals.enumerated()), id: \.offset) { _, iv in
                        Text(ltr(iv.text))
                            .font(.system(size: p.intervals.count > 1 ? 34 : 44, weight: .bold))
                            .minimumScaleFactor(0.6)
                    }
                }
                Divider().overlay(.white.opacity(0.35))
                TimelineView(.periodic(from: .now, by: 30)) { _ in HStack {
                    Label {
                        if let cur = p.intervals.first(where: { $0.start <= Date() && $0.end > Date() }) {
                            Text("تنتهي بعد ") + Text(timerInterval: Date()...cur.end, countsDown: true, showsHours: true).monospacedDigit()
                        } else if let nxt = p.intervals.first(where: { $0.start > Date() }) {
                            Text(timerInterval: Date()...nxt.start, countsDown: true, showsHours: true)
                                .monospacedDigit()
                        } else {
                            Text("انتهت نوبتك")
                        }
                    } icon: { Image(systemName: p.intervals.allSatisfy { $0.end <= Date() } ? "checkmark.circle.fill" : "timer") }
                        .font(.subheadline)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    let total = loc("\(store.earn(p.intervals.reduce(0) { $0 + $1.hours }))")
                    let started = p.intervals.contains { $0.start <= Date() }
                    let soFar = p.intervals.reduce(0.0) { $0 + earnedSoFar(total: store.earn($1.hours), start: $1.start, end: $1.end) }
                    Label((started ? "ربحت " + euros(soFar) + " من " : "") + total + " يورو", systemImage: "eurosign.circle.fill")
                        .font(started ? .subheadline.weight(.bold) : .headline)
                        .lineLimit(1).minimumScaleFactor(0.7)
                } }
            } else {
                Text("راحة").font(.system(size: 44, weight: .bold))
                if let n = store.nextShift {
                    Divider().overlay(.white.opacity(0.35))
                    HStack {
                        Text("نوبتك الجاية").font(.subheadline)
                        Spacer()
                        Text(ltr(n.text)).font(.headline)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(28, tint: Color.green.opacity(0.85))
    }

    @ViewBuilder var leaveCard: some View {
        if let l = Commute.shared.leaveAt, l > Date() {
            Card {
                HStack {
                    Label("اخرج من البيت" + (rome.isDateInToday(l) ? "" : " " + (rome.isDateInTomorrow(l) ? "غدوة" : dayNames[rome.component(.weekday, from: l) - 1])), systemImage: "figure.walk").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(ltr(Self.hm(l))).font(.title3.weight(.bold)).foregroundStyle(.green)
                    Text("· مشي " + loc("\(Commute.shared.walkMinutes)") + " د").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    static func hm(_ d: Date) -> String {
        let h = rome.component(.hour, from: d), m = rome.component(.minute, from: d)
        return twelveHour(String(format: "%02d:%02d", h, m))
    }

    var stats: some View {
        HStack(spacing: 12) {
            statTile("مجموع الأسبوع", loc("\(weekTotal)") + " يورو", "eurosign.circle.fill", .green)
            statTile("ساعات الأسبوع", loc(String(format: "%.1f", weekHours)), "clock.fill", .blue)
            statTile("أيام الشغل", loc("\(workDays)"), "calendar.badge.checkmark", .orange)
        }
    }

    func statTile(_ title: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
            Text(value).font(.title3.weight(.bold)).minimumScaleFactor(0.6).lineLimit(1)
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    static func parse(_ s: String) -> Date? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = rome.timeZone
        return f.date(from: s)
    }

    func total(_ w: [DayPlan]) -> Int { w.reduce(0) { $0 + store.earn($1.intervals.reduce(0) { $0 + $1.hours }) } }
    func hours(_ w: [DayPlan]) -> Double { w.reduce(0) { $0 + $1.intervals.reduce(0) { $0 + $1.hours } } }

    // جدولي مصغّر: هذا الأسبوع والأسابيع اللي فيها بيانات
    @ViewBuilder var miniWeeks: some View {
        let weeks = (0..<5).map { store.weekDays($0) }.enumerated()
            .filter { $0.offset == 0 || $0.element.contains { !$0.intervals.isEmpty } }
        ForEach(Array(weeks.prefix(3).enumerated()), id: \.offset) { _, item in
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.offset == 0 ? "هذا الأسبوع" : item.offset == 1 ? "الأسبوع الجاي" : "بعد " + loc("\(item.offset)") + " أسابيع")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.bottom, 4)
                    ForEach(Array(item.element.enumerated()), id: \.offset) { i, d in
                        let isToday = rome.isDateInToday(d.date)
                        HStack(spacing: 8) {
                            Text(dayTitle(d.date)).font(.footnote.weight(.semibold))
                                .foregroundStyle(isToday ? Color.green : Color.primary)
                                .frame(width: 84, alignment: .leading)
                            if d.isRest {
                                Label("راحة", systemImage: "moon.zzz.fill").font(.caption).foregroundStyle(.secondary)
                            } else {
                                Text(d.intervals.map { ltr($0.text) }.joined(separator: "  ")).font(.footnote)
                            }
                            Spacer()
                            let m = store.earn(d.intervals.reduce(0) { $0 + $1.hours })
                            if m > 0 { Text(loc("\(m)") + "€").font(.caption).foregroundStyle(.secondary) }
                        }
                        .padding(.vertical, 5)
                        if i < item.element.count - 1 { Divider() }
                    }
                    HStack {
                        Label("بعد الضرائب", systemImage: "eurosign.circle.fill").font(.footnote).foregroundStyle(.green)
                        Spacer()
                        Text(loc("\(total(item.element))") + " يورو").font(.subheadline.weight(.bold))
                        Text("· " + loc(String(format: "%.1f", hours(item.element))) + " ساعة").font(.caption).foregroundStyle(.secondary)
                    }.padding(.top, 8)
                }
            }
        }
    }

    var balance: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.title3.weight(.semibold)).foregroundStyle(.green)
                    .frame(width: 40, height: 40)
                    .background(Color.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("رصيد الساعات").font(.headline)
                    Text("الزايد يتحط هنا ويتعوّض في الأشهر القليلة")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(loc(String(format: "%.2f", store.hoursBalance)))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(store.hoursBalance < 0 ? Color.red : Color.green)
                    Text("ساعة · نحو " + loc("\(Int(abs(store.hoursBalance) * 9.64))") + " يورو")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: الفريق
struct TeamView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if store.teamState == "nokey" || store.teamState == "badkey" {
                        TeamKeyCard(bad: store.teamState == "badkey")
                    } else if store.team.isEmpty {
                        Text("ما فما بيانات للفريق بعد").foregroundStyle(.secondary).padding(.top, 40)
                    } else {
                        ForEach(Array(store.team.prefix(3).enumerated()), id: \.offset) { _, td in
                            if let date = TodayView.parse(td.date) {
                                TeamDayCard(day: td, date: date, mine: store.weekDays().first(where: { rome.isDate($0.date, inSameDayAs: date) }))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("الفريق")
        }
    }
}

// MARK: الإعدادات
struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var done = false

    var body: some View {
        NavigationStack {
            Form {
                Section("التذكيرات") {
                    Toggle("تفعيل التذكيرات", isOn: $store.remindersOn)
                    Picker("تذكير بسيط قبل النوبة", selection: $store.simpleMinutes) {
                        Text("ساعتين").tag(120)
                        Text("ساعة").tag(60)
                        Text(loc("45") + " دقيقة").tag(45)
                    }
                    Picker("تنبيه قوي قبل النوبة", selection: $store.strongMinutes) {
                        Text("ساعة").tag(60)
                        Text("نصف ساعة").tag(30)
                        Text(loc("15") + " دقيقة").tag(15)
                    }
                    Button { Task { await store.testNow(); done = true } } label: {
                        Label("جرّب الآن", systemImage: "bell.badge")
                    }
                }
                CommuteSettings()
                Section("رصيد الساعات") {
                    Stepper(value: $store.hoursBalance, in: -100...100, step: 0.25) {
                        HStack { Text("الرصيد"); Spacer(); Text(loc(String(format: "%.2f", store.hoursBalance))) }
                    }
                }
                Section("زملاء الشغل") {
                    SecureField("مفتاح الفريق", text: $store.teamKey)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("الجزيرة") {
                    Button(role: .destructive) { store.stopActivity() } label: {
                        Label("أوقف الجزيرة", systemImage: "stop.circle")
                    }
                }
                Section("التحديث") {
                    Label("يتحدّث الجدول لوحدو كل يوم، وكل مرة تفتح التطبيق", systemImage: "arrow.triangle.2.circlepath")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !store.updated.isEmpty {
                        Text("آخر تحديث للبوت: " + loc(String(store.updated.prefix(16)).replacingOccurrences(of: "T", with: " ")))
                            .font(.footnote)
                    }
                    Text("الإصدار " + loc(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("الإعدادات")
            .alert("تمام", isPresented: $done) {
                Button("حسنا", role: .cancel) {}
            } message: {
                Text("بعد " + loc("5") + " ثواني يجيك إشعار، وبعد " + loc("20") + " ثانية تنبيه قوي، والجزيرة تبان توّا.")
            }
        }
    }
}


struct TeamKeyCard: View {
    @EnvironmentObject var store: Store
    @State private var text = ""
    let bad: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(bad ? "المفتاح غلط، جرّب مرة ثانية" : "باش تشوف زملاءك لازم المفتاح", systemImage: "key.fill")
                .font(.headline)
            TextField("الصق المفتاح هنا", text: $text)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .padding(12)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Button {
                store.teamKey = text
                Task { await store.loadTeam() }
            } label: {
                Text("حفظ").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent).tint(.green)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct TeamDayCard: View {
    let day: TeamDay
    let date: Date
    let mine: DayPlan?

    private func startHour(_ t: [String]) -> Int { Int(t.first?.prefix(2) ?? "0") ?? 0 }
    private func line(_ p: TeamPerson, morning: Bool) -> some View {
        let ts = p.times.filter { (startHour($0) < 14) == morning }
        return HStack(alignment: .firstTextBaseline) {
            Text(teamLabel(p.name)).font(.callout)
            Spacer()
            Text(ts.map { ltr(twelveHour($0[0]) + " - " + twelveHour($0[1])) }.joined(separator: "  ")).font(.footnote).foregroundStyle(.secondary)
        }
    }

    var body: some View {
        let others = day.people.filter { !($0.mine ?? false) }
        let morning = others.filter { $0.times.contains { startHour($0) < 14 } }
        let evening = others.filter { $0.times.contains { startHour($0) >= 14 } }
        let myText = (mine?.intervals.isEmpty ?? true) ? "راحة" : mine!.intervals.map { ltr($0.text) }.joined(separator: "  ")
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(dayTitle(date)).font(.headline)
                Spacer()
                Label(myText, systemImage: (mine?.intervals.isEmpty ?? true) ? "moon.zzz.fill" : "person.fill.checkmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle((mine?.intervals.isEmpty ?? true) ? Color.secondary : Color.green)
            }
            if !morning.isEmpty {
                Label("الصباح", systemImage: "sun.max.fill").font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                ForEach(Array(morning.enumerated()), id: \.offset) { _, p in line(p, morning: true) }
            }
            if !evening.isEmpty {
                Label("المساء", systemImage: "moon.fill").font(.subheadline.weight(.semibold)).foregroundStyle(.indigo).padding(.top, 4)
                ForEach(Array(evening.enumerated()), id: \.offset) { _, p in line(p, morning: false) }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}


// الاسم الأول + إيموجي ولد أو بنت (تخمين من الاسم)
func teamLabel(_ full: String) -> String {
    let first = full.split(separator: " ").first.map(String.init) ?? full
    let l = first.lowercased()
    let maleA: Set<String> = ["luca", "nicola", "mustafa", "andrea", "elia", "mattia", "joshua", "hamza", "talha", "zakaria", "osama", "moussa", "mosa", "ibrahima", "jonah", "seba", "saba"]
    var female = false
    if maleA.contains(l) { female = false }
    else if l.hasSuffix("a") || l.hasSuffix("e") || l.hasSuffix("ie") || l.hasSuffix("ah") || l.hasSuffix("een") { female = true }
    return (female ? "👩 " : "👨 ") + arabicName(first)
}

/// يكتب الاسم اللاتيني بحروف عربية (قاموس للأسماء الشائعة، وإلا تحويل حرف بحرف)
func arabicName(_ name: String) -> String {
    let known: [String: String] = [
        "luca": "لوكا", "nicola": "نيكولا", "mustafa": "مصطفى", "andrea": "أندريا", "elia": "إيليا",
        "mattia": "ماتيا", "joshua": "جوشوا", "hamza": "حمزة", "talha": "طلحة", "zakaria": "زكريا",
        "osama": "أسامة", "moussa": "موسى", "mosa": "موسى", "ibrahima": "إبراهيما", "jonah": "يونا",
        "seba": "سيبا", "saba": "سابا", "marco": "ماركو", "paolo": "باولو", "giulia": "جوليا",
        "sara": "سارة", "sarah": "سارة", "anna": "آنا", "maria": "ماريا", "martina": "مارتينا",
        "alessia": "أليسيا", "elena": "إيلينا", "laura": "لورا", "julia": "جوليا", "lisa": "ليزا",
        "mohamed": "محمد", "mohammed": "محمد", "ahmed": "أحمد", "ali": "علي", "omar": "عمر",
        "amine": "أمين", "yassine": "ياسين", "karim": "كريم", "youssef": "يوسف", "samir": "سمير"
    ]
    let l = name.lowercased()
    if let k = known[l] { return k }
    let digraphs: [(String, String)] = [("sch", "سك"), ("ch", "ك"), ("sh", "ش"), ("th", "ث"), ("gh", "غ"), ("kh", "خ"), ("ph", "ف"), ("ou", "و"), ("oo", "و"), ("ee", "ي"), ("ie", "ي"), ("ck", "ك"), ("ll", "ل"), ("ss", "س"), ("tt", "ت"), ("nn", "ن"), ("mm", "م"), ("rr", "ر")]
    let single: [Character: String] = ["a": "ا", "b": "ب", "c": "ك", "d": "د", "e": "ي", "f": "ف", "g": "ج", "h": "ه", "i": "ي", "j": "ج", "k": "ك", "l": "ل", "m": "م", "n": "ن", "o": "و", "p": "ب", "q": "ق", "r": "ر", "s": "س", "t": "ت", "u": "و", "v": "ف", "w": "و", "x": "كس", "y": "ي", "z": "ز"]
    var out = ""
    var i = l.startIndex
    outer: while i < l.endIndex {
        for (d, a) in digraphs where l[i...].hasPrefix(d) {
            out += a
            i = l.index(i, offsetBy: d.count)
            continue outer
        }
        let ch = l[i]
        if let a = single[ch] {
            // حرف علّة داخل الاسم لا نكرره
            if (ch == "a" || ch == "e" || ch == "i" || ch == "o" || ch == "u" || ch == "y"), out.last.map({ "اويى".contains($0) }) == true, i != l.startIndex, a == String(out.last!) { } else { out += a }
        } else if ch.isLetter { out += String(ch) }
        i = l.index(after: i)
    }
    return out.isEmpty ? name : out
}


// 8.2 أو ٨٫٢ حسب إعداد الهاتف
func euros(_ v: Double) -> String {
    let t = loc(String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), v))
    return phoneArabicDigits() ? t.replacingOccurrences(of: ".", with: "٫") : t
}

struct CommuteSettings: View {
    @ObservedObject var c = Commute.shared
    var body: some View {
        Section("الطريق للشغل") {
            Button { c.setHere(home: true) } label: {
                Label(c.homeSet ? "بيتي محفوظ ✓ (حدّثه من هنا)" : "هذا بيتي (اضغط وأنت في البيت)", systemImage: "house.fill")
            }
            Button { c.setHere(home: false) } label: {
                Label(c.workSet ? "شغلي محفوظ ✓ (حدّثه من هنا)" : "هذا شغلي (اضغط وأنت في الشغل)", systemImage: "briefcase.fill")
            }
            Picker("دائرة البيت", selection: $c.zoneRadius) {
                Text(loc("50") + " متر").tag(50.0)
                Text(loc("100") + " متر").tag(100.0)
                Text(loc("150") + " متر").tag(150.0)
            }
            Toggle(isOn: $c.liveEarnings) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("الأرباح مباشرة أثناء النوبة")
                        Text("يبقى الموقع شغّالا من بداية النوبة إلى نهايتها ليتجدّد المبلغ في الجزيرة. يستهلك القليل من البطارية.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: { Image(systemName: "eurosign.circle.fill") }
            }
            if c.auth != .authorizedAlways {
                Button { c.requestAlways() } label: {
                    Label("اسمح بالموقع «دائمًا»", systemImage: "location.fill").foregroundStyle(.orange)
                }
            }
        }
    }
}
