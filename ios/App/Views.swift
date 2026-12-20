import SwiftUI

private let dayNames = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
private let monthNames = ["يناير", "فبراير", "مارس", "أبريل", "ماي", "جوان", "جويلية", "أوت", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]

// MARK: زجاج سائل (Liquid Glass) مع بديل للإصدارات الأقدم
extension View {
    @ViewBuilder
    func glass(_ radius: CGFloat = 28, tint: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint), in: shape)
            } else {
                self.glassEffect(.regular, in: shape)
            }
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
        #else
        self.background(.ultraThinMaterial, in: shape)
        #endif
    }
}

struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 14) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

// خلفية ملونة ليظهر الزجاج فوقها
struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.74, green: 0.91, blue: 0.82),
                                    Color(red: 0.86, green: 0.96, blue: 0.91),
                                    Color(red: 0.96, green: 0.99, blue: 0.97)],
                           startPoint: .top, endPoint: .bottom)
            Circle().fill(Color(red: 0.13, green: 0.64, blue: 0.36).opacity(0.55))
                .frame(width: 320).blur(radius: 70).offset(x: -120, y: -250)
            Circle().fill(Color(red: 0.20, green: 0.72, blue: 0.75).opacity(0.40))
                .frame(width: 280).blur(radius: 70).offset(x: 150, y: 40)
            Circle().fill(Color(red: 0.98, green: 0.80, blue: 0.35).opacity(0.35))
                .frame(width: 240).blur(radius: 70).offset(x: -140, y: 330)
        }
        .ignoresSafeArea()
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(26)
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            TodayView().tabItem { Label("اليوم", systemImage: "house.fill") }
            WeekView().tabItem { Label("الأسبوع", systemImage: "calendar") }
            SettingsView().tabItem { Label("الإعدادات", systemImage: "gearshape.fill") }
        }
        .tint(MiqatColor.deep)
    }
}

// MARK: اليوم
struct TodayView: View {
    @EnvironmentObject var store: Store

    var todayPlan: DayPlan? { store.weekDays().first }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                GlassGroup {
                    VStack(spacing: 14) {
                        header
                        if let a = store.alert { alertCard(a) }
                        hero
                        guests
                        balance
                        if !store.status.isEmpty {
                            Text(store.status).font(.footnote).foregroundStyle(.secondary)
                        }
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
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("ميقات")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(MiqatColor.deep)
                Text("\(dayNames[wd]) \(day) \(monthNames[mo])")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(MiqatColor.ink.opacity(0.6))
            }
            Spacer()
            if store.loading { ProgressView() }
        }
        .padding(.top, 8)
    }

    func alertCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            if let url = URL(string: Store.secretsPage) {
                Link(destination: url) {
                    Text("افتح GitHub وحدّث كلمة السر")
                        .font(.system(size: 15, weight: .bold))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Capsule().fill(.white.opacity(0.25)))
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(26, tint: Color.orange.opacity(0.75))
    }

    @ViewBuilder var hero: some View {
        let today = todayPlan
        let hasToday = !(today?.intervals.isEmpty ?? true)
        let nextIv = store.nextShift
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(hasToday ? "نوبتك اليوم" : "اليوم")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                if let p = today, let l = store.label(p) {
                    Label(l, systemImage: l == "المساء" ? "moon.fill" : "sun.max.fill")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.22)))
                        .foregroundStyle(.white)
                }
            }
            if hasToday, let p = today {
                Text(p.intervals.map { $0.text }.joined(separator: " , "))
                    .font(.system(size: 42, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(.white)
                Divider().overlay(.white.opacity(0.3))
                HStack {
                    Label {
                        if let first = p.intervals.first, first.start > Date() {
                            Text(timerInterval: Date()...first.start, countsDown: true, showsHours: true)
                                .monospacedDigit()
                        } else {
                            Text("أنت في النوبة")
                        }
                    } icon: { Image(systemName: "clock") }
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text("تكسب \(store.earn(p.intervals.reduce(0) { $0 + $1.hours })) يورو")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(.white)
                }
            } else {
                Text("راحة")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                if let n = nextIv {
                    Divider().overlay(.white.opacity(0.3))
                    HStack {
                        Text("نوبتك الجاية").font(.system(size: 14)).foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Text(n.text).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(32, tint: MiqatColor.green.opacity(0.78))
    }

    @ViewBuilder var guests: some View {
        if let g = todayPlan?.raw, g.guestsMorning != nil || g.guestsEvening != nil {
            HStack(spacing: 12) {
                guestCard("ضيوف الصباح", g.guestsMorning, "sun.max.fill", .orange)
                guestCard("ضيوف المساء", g.guestsEvening, "moon.fill", Color(red: 0.29, green: 0.44, blue: 0.65))
            }
        }
    }

    func guestCard(_ title: String, _ n: Int?, _ icon: String, _ color: Color) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Label(title, systemImage: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(color)
                Text(n.map { "\($0)" } ?? "-")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(MiqatColor.ink)
            }
        }
    }

    var balance: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 20, weight: .bold))
                    .frame(width: 42, height: 42)
                    .background(RoundedRectangle(cornerRadius: 12).fill(MiqatColor.mint.opacity(0.7)))
                    .foregroundStyle(MiqatColor.deep)
                VStack(alignment: .leading, spacing: 2) {
                    Text("رصيد الساعات").font(.system(size: 16, weight: .bold))
                    Text("الزايد يتحط هنا ويتعوّض في الأشهر القليلة")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(String(format: "%.2f", store.hoursBalance))
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(store.hoursBalance < 0 ? Color(red: 0.71, green: 0.26, blue: 0.18) : MiqatColor.deep)
                    Text("ساعة · نحو \(Int(abs(store.hoursBalance) * 9.64)) يورو")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: الأسبوع
struct WeekView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let week = store.weekDays()
        let total = week.reduce(0) { $0 + store.earn($1.intervals.reduce(0) { $0 + $1.hours }) }
        ZStack {
            Backdrop()
            ScrollView {
                GlassGroup {
                    VStack(spacing: 14) {
                        HStack {
                            Text("الأسبوع")
                                .font(.system(size: 34, weight: .heavy, design: .rounded))
                                .foregroundStyle(MiqatColor.deep)
                            Spacer()
                        }
                        .padding(.top, 8)
                        Card {
                            VStack(spacing: 0) {
                                ForEach(Array(week.enumerated()), id: \.offset) { i, d in
                                    row(d)
                                    if i < week.count - 1 { Divider().opacity(0.5) }
                                }
                            }
                        }
                        HStack {
                            VStack(alignment: .leading) {
                                Text("مجموع الأسبوع").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.85))
                                Text("بعد الضرائب").font(.system(size: 12)).foregroundStyle(.white.opacity(0.65))
                            }
                            Spacer()
                            Text("\(total) يورو")
                                .font(.system(size: 30, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .padding(20)
                        .glass(28, tint: MiqatColor.ink.opacity(0.85))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
    }

    func row(_ d: DayPlan) -> some View {
        let wd = rome.component(.weekday, from: d.date) - 1
        let day = rome.component(.day, from: d.date)
        let money = store.earn(d.intervals.reduce(0) { $0 + $1.hours })
        return HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(dayNames[wd]) \(day)")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(rome.isDateInToday(d.date) ? MiqatColor.deep : MiqatColor.ink)
                if money > 0 {
                    Text("\(money) يورو").font(.system(size: 13)).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if d.isRest {
                Label("راحة", systemImage: "moon.zzz.fill")
                    .font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .background(Capsule().fill(MiqatColor.mint.opacity(0.6)))
                    .foregroundStyle(MiqatColor.deep)
            } else {
                HStack(spacing: 8) {
                    if let l = store.label(d) {
                        Text(l).font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .background(Capsule().fill(Color(red: 0.91, green: 0.94, blue: 0.97)))
                            .foregroundStyle(Color(red: 0.29, green: 0.44, blue: 0.65))
                    }
                    Text(d.intervals.map { $0.text }.joined(separator: " , "))
                        .font(.system(size: 15, weight: .medium))
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .padding(.vertical, 12)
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
                        Text("45 دقيقة").tag(45)
                    }
                    Picker("تنبيه قوي قبل النوبة", selection: $store.strongMinutes) {
                        Text("ساعة").tag(60)
                        Text("نصف ساعة").tag(30)
                        Text("15 دقيقة").tag(15)
                    }
                    Button("جرّب الآن (إشعار وجزيرة وتنبيه)") {
                        Task { await store.testNow(); done = true }
                    }
                }
                Section("رصيد الساعات") {
                    Stepper(value: $store.hoursBalance, in: -100...100, step: 0.25) {
                        HStack { Text("الرصيد"); Spacer(); Text(String(format: "%.2f", store.hoursBalance)) }
                    }
                }
                Section("الجزيرة") {
                    Button("أوقف الجزيرة") { store.stopActivity() }
                }
                Section("التحديث") {
                    Text("يتحدّث الجدول لوحدو كل يوم بعد ما يدخل البوت لـ Planilo، وكل مرة تفتح التطبيق.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !store.updated.isEmpty {
                        Text("آخر تحديث للبوت: " + store.updated).font(.footnote)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Backdrop())
            .navigationTitle("الإعدادات")
            .alert("تمام", isPresented: $done) {
                Button("حسنا", role: .cancel) {}
            } message: {
                Text("بعد 5 ثواني يجيك إشعار، وبعد 20 ثانية تنبيه قوي، والجزيرة تبان توّا.")
            }
        }
    }
}
