import SwiftUI

// قطع تتكرر في أكثر من صفحة

// MARK: نصوص

/// اليوم، الثلاثاء 22 ديسمبر
func fullDateLine(_ d: Date) -> String {
    let wd = dayNames[rome.component(.weekday, from: d) - 1], rel = relativeDayName(d)
    return ((rel == wd ? wd : rel + comma + wd) + tr(" ", " ", ", ", " ") + dayMonth(d)).firstUp
}

/// 5 زملاء
func matesText(_ n: Int) -> String {
    guard Lang.now == .ar else { return "\(n)" }
    return n == 1 ? "زميل" : n == 2 ? "زميلان" : loc("\(n)") + (n <= 10 ? " زملاء" : " زميلًا")
}

/// 8 أيام
func daysText(_ n: Int) -> String {
    guard Lang.now == .ar else { return "\(n)" + tr("", n == 1 ? " day" : " days", n == 1 ? " Tag" : " Tage", n == 1 ? " giorno" : " giorni") }
    switch n {
    case 1: return "يوم"
    case 2: return "يومان"
    case 3...10: return loc("\(n)") + " أيام"
    default: return loc("\(n)") + " يومًا"
    }
}

// MARK: شريط الأيام

/// الأيام في سطر واحد، والمختار تحته نقطة حمراء كما على الحزام
struct DayStrip: View {
    let days: [DayPlan]
    let selected: Date
    let pick: (Date) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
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
        let on = rome.isDate(d.date, inSameDayAs: selected), wd = rome.component(.weekday, from: d.date) - 1
        return Button { UISelectionFeedbackGenerator().selectionChanged(); pick(d.date) } label: {
            VStack(spacing: -1) {
                Text(shortDayNames[wd].firstUp).font(.suit(17)).foregroundStyle(on ? Ink.chalk : Ink.ash)
                Text(loc("\(rome.component(.day, from: d.date))")).font(.suit(29, .semi)).foregroundStyle(d.isRest ? Ink.dim : on ? .white : Ink.ash)
                Circle().fill(Ink.thread).frame(width: 6, height: 6).opacity(on ? 1 : 0).padding(.top, 2)
            }
            .frame(width: 50, height: 74)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayNames[wd] + " " + loc("\(rome.component(.day, from: d.date))") + (d.isRest ? comma + restWord : ""))
        .accessibilityAddTraits(on ? .isSelected : [])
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

/// في الواجهة العربية يكتب الاسم اللاتيني بحروف عربية (قاموس للأسماء الشائعة، وإلا تحويل حرف بحرف)
func arabicName(_ name: String) -> String {
    guard Lang.now == .ar else { return name }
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

// MARK: جمل الطريق والرصيد

func arriveText(_ d: Date) -> String {
    let at = ltr(clockText(d))
    return tr("تصل \(at)", "arrive \(at)", "Ankunft \(at)", "arrivi \(at)")
}
func earlyText(_ minutes: Int) -> String {
    let m = minutesText(minutes)
    return tr("تصل قبل النوبة بـ \(m)", "you'll be \(m) early", "du bist \(m) vor Beginn da", "arrivi \(m) prima del turno")
}
func lateText(_ minutes: Int) -> String {
    let m = minutesText(minutes)
    return tr("ستتأخر \(m)", "you'll be \(m) late", "du kommst \(m) zu spät", "farai \(m) di ritardo")
}
var balanceTitle: String { tr("رصيد الساعات", "Hours balance", "Stundenkonto", "Banca ore") }
