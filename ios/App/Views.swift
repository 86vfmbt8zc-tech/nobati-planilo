import SwiftUI

// الأسلوب: «خطّ اليوم». كل شيء في التطبيق يُقرأ على محور وقت واحد، من الصباح (يسار) إلى الليل (يمين):
// قوس اليوم في الصفحة الأولى، وخطوط الزملاء في صفحة الفريق.
// الألوان لها معنى ثابت: البرتقالي للصباح، والنيلي للمساء، والأخضر لك أنت ولأرباحك.

let dayNames = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
let shortDayNames = ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"]
let monthNames = ["يناير", "فبراير", "مارس", "أبريل", "ماي", "جوان", "جويلية", "أوت", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]

// MARK: الجذر

struct RootView: View {
    var body: some View {
        TabView {
            TodayView().tabItem { Label("اليوم", systemImage: "house.fill") }
            TeamView().tabItem { Label("الفريق", systemImage: "person.3.fill") }
            SettingsView().tabItem { Label("الإعدادات", systemImage: "gearshape.fill") }
        }
        .tint(.green)
        // التنقل بين التبويبات عادي بلا انتقال «القطرة» (بطلب أمين). الكود باقٍ في LiquidTransition.swift للتجربة فقط
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-liquid") { LiquidTransition.shared.install() }
        }
        #endif
    }
}

#if DEBUG
// نسخة تجربة فقط (المحاكي): نفس تركيب تبويبات «ختم» (Tab API الجديد)، لتجربة الانتقال عليها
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

// MARK: الصباح والمساء

enum Period {
    case morning, evening

    var name: String { self == .morning ? "الصباح" : "المساء" }
    var icon: String { self == .morning ? "sun.max.fill" : "moon.fill" }
    var color: Color { self == .morning ? .orange : .indigo }

    init(startHour: Double) { self = startHour < 14 ? .morning : .evening }
}

extension Interval {
    var period: Period { Period(startHour: Double(rome.component(.hour, from: start))) }
}

extension DayPlan {
    var hours: Double { intervals.reduce(0) { $0 + $1.hours } }
    func has(_ p: Period) -> Bool { intervals.contains { $0.period == p } }
}

// MARK: نصوص

/// الساعة من بداية اليوم (تتعدى 24 إذا النوبة تكمل بعد منتصف الليل)
func dayHour(_ d: Date, in day: Date) -> Double {
    d.timeIntervalSince(rome.startOfDay(for: day)) / 3600
}

/// 14:30 -> 2:30
func clockText(_ d: Date) -> String {
    let h = rome.component(.hour, from: d), m = rome.component(.minute, from: d)
    return twelveHour(String(format: "%02d:%02d", h, m))
}

/// 6.5 أو 2 (والفاصلة العربية إذا الهاتف على الأرقام الشرقية)
func hoursText(_ h: Double) -> String {
    let r = (h * 10).rounded() / 10
    let s = r == r.rounded() ? String(Int(r)) : String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), r)
    let t = loc(s)
    return phoneArabicDigits() ? t.replacingOccurrences(of: ".", with: "٫") : t
}

// 8.2 أو ٨٫٢ حسب إعداد الهاتف
func euros(_ v: Double) -> String {
    let t = loc(String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), v))
    return phoneArabicDigits() ? t.replacingOccurrences(of: ".", with: "٫") : t
}

/// 6 س 40 د
func spanText(_ seconds: TimeInterval) -> String {
    let m = max(1, Int((seconds / 60).rounded(.up)))
    let h = m / 60, r = m % 60
    if h == 0 { return loc("\(r)") + " دقيقة" }
    if r == 0 { return loc("\(h)") + " س" }
    return loc("\(h)") + " س " + loc("\(r)") + " د"
}

/// 650 مترًا، 3.4 كم، 52 كم
func distanceText(_ meters: Double) -> String {
    if meters < 950 {
        let m = max(50, Int((meters / 50).rounded()) * 50)
        return loc("\(m)") + (m % 100 == 0 ? " متر" : " مترًا")
    }
    return meters < 9950 ? hoursText(meters / 1000) + " كم" : loc("\(Int((meters / 1000).rounded()))") + " كم"
}

/// 8 دقائق، 55 دقيقة، 1 س 10 د
func minutesText(_ m: Int) -> String {
    switch m {
    case ..<1: return "أقل من دقيقة"
    case 1: return "دقيقة"
    case 2: return "دقيقتين"
    case 3...10: return loc("\(m)") + " دقائق"
    default: return spanText(Double(m) * 60)
    }
}

func parseDay(_ s: String) -> Date? {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = rome.timeZone
    return f.date(from: s)
}

/// اليوم، غدًا، أو اسم اليوم
func relativeDayName(_ d: Date) -> String {
    if rome.isDateInToday(d) { return "اليوم" }
    if rome.isDateInTomorrow(d) { return "غدًا" }
    return dayNames[rome.component(.weekday, from: d) - 1]
}

/// اليوم، الثلاثاء 22 ديسمبر
func fullDateLine(_ d: Date) -> String {
    let wd = dayNames[rome.component(.weekday, from: d) - 1]
    let date = loc("\(rome.component(.day, from: d))") + " " + monthNames[rome.component(.month, from: d) - 1]
    let rel = relativeDayName(d)
    return (rel == wd ? wd : rel + "، " + wd) + " " + date
}

// MARK: قطع مشتركة

/// سطح واحد يجمع صفوفا مترابطة
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// شريط الأيام: يوم واحد مختار، ونقطتان تحت كل يوم (صباح، مساء)
struct DayStrip: View {
    let days: [DayPlan]
    let selected: Date
    let pick: (Date) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        chip(d)
                            .id(d.date)
                            .accessibilityIdentifier("day-\(i)")
                    }
                }
                .padding(.horizontal, 16)
            }
            .onChange(of: selected) { _, new in
                withAnimation(.snappy(duration: 0.25)) { proxy.scrollTo(new, anchor: .center) }
            }
        }
    }

    private func chip(_ d: DayPlan) -> some View {
        let on = rome.isDate(d.date, inSameDayAs: selected)
        let today = rome.isDateInToday(d.date)
        let wd = rome.component(.weekday, from: d.date) - 1
        return Button { pick(d.date) } label: {
            VStack(spacing: 5) {
                Text(shortDayNames[wd])
                    .font(.caption.weight(.medium))
                    .foregroundStyle(on ? Color.white.opacity(0.9) : Color.secondary)
                Text(loc("\(rome.component(.day, from: d.date))"))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(on ? Color.white : (today ? Color.green : Color.primary))
                // الصباح يسارًا والمساء يمينًا، مثل محور الوقت في بقية التطبيق
                HStack(spacing: 4) {
                    dot(d.has(.morning), Period.morning.color, on)
                    dot(d.has(.evening), Period.evening.color, on)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
            .frame(width: 50, height: 78)
            .background(on ? Color.green : Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayNames[wd] + " " + loc("\(rome.component(.day, from: d.date))") + (d.isRest ? "، راحة" : ""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func dot(_ filled: Bool, _ color: Color, _ on: Bool) -> some View {
        Circle()
            .fill(filled ? (on ? Color.white : color) : (on ? Color.white.opacity(0.3) : Color(.systemGray4)))
            .frame(width: 6, height: 6)
    }
}

// MARK: أسماء الزملاء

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
