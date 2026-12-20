import SwiftUI

private let dayNames = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
private let monthNames = ["يناير", "فبراير", "مارس", "أبريل", "ماي", "جوان", "جويلية", "أوت", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]

struct Backdrop: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.81, green: 0.93, blue: 0.85),
                                Color(red: 0.91, green: 0.97, blue: 0.93),
                                Color(red: 0.97, green: 0.99, blue: 0.98)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white.opacity(0.92)))
            .shadow(color: MiqatColor.deep.opacity(0.10), radius: 12, y: 6)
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

    var todayPlan: DayPlan? {
        store.days.first { rome.isDateInToday($0.date) }
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    hero
                    guests
                    balance
                    if !store.status.isEmpty {
                        Text(store.status).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .refreshable { await store.refresh() }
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

    @ViewBuilder var hero: some View {
        let iv = todayPlan?.intervals.first ?? store.nextShift
        let isToday = todayPlan?.intervals.first != nil
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isToday ? "نوبتك اليوم" : "نوبتك الجاية")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(MiqatColor.mint)
                Spacer()
                if let p = todayPlan, let l = store.label(p) {
                    Label(l, systemImage: l == "المساء" ? "moon.fill" : "sun.max.fill")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.2)))
                        .foregroundStyle(.white)
                }
            }
            if let p = todayPlan, p.isOff {
                Text("راحة اليوم").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(.white)
            } else if let iv {
                Text(todayPlan?.intervals.map { $0.text }.joined(separator: " , ") ?? iv.text)
                    .font(.system(size: 42, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(.white)
                Divider().overlay(.white.opacity(0.25))
                HStack {
                    Label {
                        if iv.start > Date() {
                            Text(timerInterval: Date()...iv.start, countsDown: true, showsHours: true)
                                .monospacedDigit()
                        } else {
                            Text("أنت في النوبة")
                        }
                    } icon: { Image(systemName: "clock") }
                        .font(.system(size: 14))
                        .foregroundStyle(MiqatColor.mint)
                    Spacer()
                    Text("تكسب \(store.earn((todayPlan?.intervals ?? [iv]).reduce(0) { $0 + $1.hours })) يورو")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(.white)
                }
            } else {
                Text("ما فيش نوبة جاية").font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [MiqatColor.green, MiqatColor.deep], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .shadow(color: MiqatColor.deep.opacity(0.3), radius: 16, y: 10)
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
                                if i < week.count - 1 { Divider() }
                            }
                        }
                    }
                    HStack {
                        VStack(alignment: .leading) {
                            Text("مجموع الأسبوع").font(.system(size: 15, weight: .medium)).foregroundStyle(MiqatColor.mint)
                            Text("بعد الضرائب").font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        Text("\(total) يورو")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .padding(20)
                    .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(MiqatColor.ink))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .refreshable { await store.refresh() }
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
            if d.isOff {
                Label("راحة", systemImage: "arrow.right")
                    .font(.system(size: 14))
                    .padding(.horizontal, 12).padding(.vertical, 3)
                    .background(Capsule().fill(MiqatColor.mint.opacity(0.6)))
                    .foregroundStyle(.secondary)
            } else if d.intervals.isEmpty {
                Text("ما فيش معلومات").font(.system(size: 13)).foregroundStyle(.secondary)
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
                    Button("حدّث الجدول الآن") { Task { await store.refresh() } }
                }
                Section("الفلوس") {
                    Stepper(value: $store.netPerHour, in: 5...15, step: 0.5) {
                        HStack { Text("صافي الساعة بعد الضرائب"); Spacer(); Text(String(format: "%.1f يورو", store.netPerHour)) }
                    }
                    Stepper(value: $store.hoursBalance, in: -100...100, step: 0.25) {
                        HStack { Text("رصيد الساعات"); Spacer(); Text(String(format: "%.2f", store.hoursBalance)) }
                    }
                }
                Section("الجزيرة") {
                    Button("أوقف الجزيرة") { store.stopActivity() }
                }
                if !store.updated.isEmpty {
                    Section("آخر تحديث للبوت") { Text(store.updated).font(.footnote) }
                }
            }
            .navigationTitle("الإعدادات")
            .alert("تمام", isPresented: $done) {
                Button("حسنا", role: .cancel) {}
            } message: {
                Text("بعد 5 ثواني يجيك إشعار، وبعد 20 ثانية تنبيه قوي، والجزيرة تبان توّا.")
            }
        }
    }
}
