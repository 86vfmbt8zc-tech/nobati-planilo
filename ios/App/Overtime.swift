import SwiftUI
import UserNotifications
import WidgetKit

// وقتك الحقيقي. الجدول يقول 12:30 وأنت عملت حتى 1:00، فتُحسب نصف الساعة في كل مكان.
// ثلاث طرق: زر «ما زلت أعمل» في الجزيرة، وسؤال واحد إذا خرجت متأخرًا، وشريط القياس تصحّح به أي يوم

/// خرجت من الفندق بعد وقتك: هل كنت تعمل؟
struct Overstay: Codable, Hashable {
    var start: Date          // بداية النوبة في الجدول
    var due: Date            // نهايتها في الجدول
    var left: Date
    /// ضغطت «ما زلت أعمل» وبلغ الحساب حده ولم نعرف أين كنت: الوقت تقوله أنت
    var lost: Bool?

    /// الوقت الذي يُحسب إن قلت نعم
    var end: Date { Overtime.five(left, .down) }
    /// كم يبقى السؤال في الجزيرة. وفي التطبيق يبقى حتى تجيب
    var until: Date { left.addingTimeInterval(40 * 60) }
    var title: String {
        if lost == true { return tr("متى انتهيت؟", "When did you finish?", "Wann warst du fertig?", "A che ora hai finito?") }
        let t = ltr(clockText(end))
        return tr("هل عملت حتى \(t)؟", "Did you work until \(t)?", "Bis \(t) gearbeitet?", "Hai lavorato fino alle \(t)?")
    }
    var line: String {
        let a = ltr(clockText(left)), b = ltr(clockText(due))
        if lost == true { return tr("لم تقل متى انتهيت. الجدول حتى \(b)", "You didn't say when you finished. Plan: \(b)", "Ende nicht gemeldet. Im Plan steht \(b)", "Non hai detto quando hai finito. Orario: \(b)") }
        return tr("خرجت \(a)، والجدول حتى \(b)", "You left at \(a), the plan says \(b)", "Gegangen um \(a), im Plan steht \(b)", "Sei uscito alle \(a), l'orario dice \(b)")
    }
}

@MainActor
final class Overtime: ObservableObject {
    static let shared = Overtime()

    /// سؤال ينتظر جوابك
    @Published private(set) var late: Overstay?
    /// انتهى وقتها قبل قليل وما زلت في الفندق
    @Published private(set) var still: Interval?

    /// أقل من هذا تبديل ملابس لا عمل
    static let least: TimeInterval = 10 * 60
    /// أطول ما يُحسب وحده بعد النهاية
    static let most: TimeInterval = 5 * 3600
    /// كم يبقى زر «ما زلت أعمل» بعد النهاية
    static let offer: TimeInterval = 90 * 60

    private let ud = UserDefaults.standard
    private var saves: Bool {
        #if DEBUG
        return !Store.sample && Store.doneDemo == nil
        #else
        return true
        #endif
    }

    init() {
        late = ud.data(forKey: "late").flatMap { try? JSONDecoder().decode(Overstay.self, from: $0) }
    }

    // MARK: النوبات

    private var shifts: [Interval] { Store.shared.days.flatMap(\.intervals).sorted { $0.start < $1.start } }
    func shift(_ start: Date) -> Interval? { shifts.first { abs($0.start.timeIntervalSince(start)) < 3600 } }

    /// تجاوزت وقتها وما زالت تُحسب
    var running: Interval? { shifts.first(where: \.open) }

    /// النوبة التي بعد هذه
    func next(after s: Interval) -> Date? { shifts.first { $0.start > s.start }?.start }

    /// لا جواب عنها بعد، ولم نسجّل خروجك
    func mayStay(_ iv: Interval) -> Bool {
        Ends.of(iv.start) == nil && !said(iv.start) && Stays.shared.stay(for: iv)?.left == nil
    }

    private func said(_ start: Date) -> Bool { (ud.array(forKey: "endsSaid") as? [Double] ?? []).contains(start.timeIntervalSince1970) }
    private func say(_ start: Date) {
        guard !said(start), saves else { return }
        ud.set(Array(((ud.array(forKey: "endsSaid") as? [Double] ?? []) + [start.timeIntervalSince1970]).suffix(60)), forKey: "endsSaid")
    }
    /// كم مرة متتالية قلت لا: بعد ثلاث يبقى السؤال في التطبيق ولا يفتح الجزيرة
    private var refused: Int {
        get { ud.integer(forKey: "endsRefused") }
        set { if saves { ud.set(newValue, forKey: "endsRefused") } }
    }

    // MARK: ما تفعله أنت

    func answer(_ what: EndIntent.What, _ start: Date) async {
        Store.shared.ensureDays()
        switch what {
        case .stay: await stay(start)
        case .done: if let r = Ends.all.first(where: \.open) { await close(r.start, Demo.now) }
        case .yes:
            guard let l = late, abs(l.start.timeIntervalSince(start)) < 3600 else { return }
            await keep(l.start, l.end)
        case .no:
            guard let l = late, abs(l.start.timeIntervalSince(start)) < 3600 else { return }
            await no()
        }
    }

    /// ما زلت أعمل: يُحسب من نهاية الجدول حتى تخرج من الفندق
    func stay(_ start: Date) async {
        let now = Demo.now
        guard let iv = shift(start), !iv.open, now.timeIntervalSince(iv.planned) < Self.most else { return }
        for r in Ends.all where r.open { Ends.drop(r.start) }
        Ends.put(RealEnd(start: iv.start, end: max(now, iv.planned), open: true, seen: Commute.shared.atWork ? now : nil))
        setLate(nil)
        await changed()
        Commute.shared.followShift()
    }

    /// يحفظ وقتك الحقيقي. وإذا كان مثل الجدول لا يبقى شيء محفوظ
    func keep(_ start: Date, _ wanted: Date) async {
        guard let iv = shift(start), wanted > iv.start else { return }
        // «انتهيت» تعني الآن: التقريب إلى خمس دقائق قد يضعها بعد قليل، فتعود النوبة جارية
        let now = Demo.now, soon = iv.open && wanted.timeIntervalSince(now) > -60 && wanted.timeIntervalSince(now) < 300
        let end = soon ? Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60) : wanted
        let same = abs(end.timeIntervalSince(iv.planned)) < 150, had = Ends.of(iv.start) != nil, asked = late?.start == iv.start
        if same { Ends.drop(iv.start) } else { Ends.put(RealEnd(start: iv.start, end: end)) }
        // أجبت، أو أرجعتها أنت إلى الجدول بعد نهايتها: لا نسأل عنها ثانية. وفتح الشريط بلا تغيير ليس جوابًا
        if asked || (same && had && now >= iv.planned) { say(iv.start) }
        if asked { setLate(nil); refused = 0 }
        guard !same || had || asked else { return }
        await changed()
    }
    /// يُغلق ما هو مفتوح. والخروج قبل نهاية مدّدها الفندق لا ينقص من الجدول
    private func close(_ start: Date, _ end: Date) async {
        guard let iv = shift(start) else { Ends.drop(start); return await changed() }
        await keep(start, max(iv.planned, end))
    }

    /// لم أكن أعمل: لا نسأل عنها ثانية
    func no() async {
        guard let l = late else { return }
        refused += 1
        say(l.start)
        setLate(nil)
        await Store.shared.showNow()
    }

    // MARK: ما يلاحظه التطبيق

    /// خرجت من الفندق بعد نهاية وقتك
    func left(_ at: Date, _ s: Interval) async {
        if Ends.of(s.start)?.open == true {
            await close(s.start, Self.five(at, .down))
            if let iv = shift(s.start) { await Store.shared.announce(Self.counted(iv), kind: 6) }
        } else if let l = question(s, at) {
            setLate(l)
            still = nil
            await Store.shared.askLate(l, aloud: refused < 3)
        } else {
            await beat()
            await Store.shared.showNow()          // خرجت: زر «ما زلت أعمل» لم يعد له معنى
        }
    }

    private func question(_ s: Interval, _ at: Date) -> Overstay? {
        guard let iv = shift(s.start), Ends.of(iv.start) == nil, !said(iv.start) else { return nil }
        let over = at.timeIntervalSince(iv.planned)
        guard over >= Self.least, over <= Self.most else { return nil }
        return Overstay(start: iv.start, due: iv.planned, left: at)
    }

    /// عند فتح التطبيق: خرجت متأخرًا ولم تُسأل؟
    func review() {
        let now = Date()
        if let l = late, now.timeIntervalSince(l.left) > 3 * 86400 || Ends.of(l.start) != nil { setLate(nil) }
        guard late == nil, running == nil else { return }
        let recent = shifts.filter { $0.planned < now && now.timeIntervalSince($0.planned) < 2 * 86400 }.reversed()
        for iv in recent {
            guard let at = Stays.shared.stay(for: iv)?.left, let l = question(iv, at) else { continue }
            return setLate(l)
        }
    }

    /// أنت في الفندق الآن
    func here() {
        guard var r = Ends.all.first(where: \.open) else { return }
        r.seen = Date()
        Ends.put(r)
    }
    /// توقف التطبيق ورجع وأنت خارج الفندق: آخر لحظة كنت فيها هناك
    func lastSeen(_ s: Interval) -> Date? {
        guard let r = Ends.of(s.start), r.open, let t = r.seen, Date().timeIntervalSince(t) > 900 else { return nil }
        return t
    }

    /// والتطبيق مستيقظ: النهاية تتقدم معك كل دقيقة، ولا تُنسى مفتوحة
    func beat() async {
        let now = Demo.now
        // الفندق أزال هذه النوبة أو نقلها: لا شيء يُحسب بعدها
        if let r = Ends.all.first(where: \.open), !Store.shared.days.isEmpty, shift(r.start) == nil { Ends.drop(r.start); save() }
        if var r = Ends.all.first(where: \.open), let due = shift(r.start)?.planned {
            let limit = min(due.addingTimeInterval(Self.most), shifts.map(\.start).filter { $0 > due }.min() ?? .distantFuture)
            if now >= limit {
                if let seen = r.seen {
                    // غبت عن الفندق قبل الحد بأكثر من ربع ساعة: آخر لحظة كنت فيها هناك
                    await close(r.start, Self.five(seen.addingTimeInterval(900) < limit ? seen : limit, .down))
                    if let iv = shift(r.start) { await Store.shared.announce(Self.counted(iv), kind: 6) }
                } else {
                    // لا موقع ولا ويفي يقول أين كنت: لا يُحسب شيء قبل أن تقول أنت متى انتهيت
                    Ends.drop(r.start)
                    setLate(Overstay(start: r.start, due: due, left: limit, lost: true))
                    await changed()
                    await Store.shared.announce(tr("متى انتهيت؟ افتح ميقات وحدّد الوقت", "When did you finish? Open Miqat and set the time", "Wann warst du fertig? Öffne Miqat und stell die Zeit ein", "A che ora hai finito? Apri Miqat e imposta l'ora"))
                }
            } else if now.timeIntervalSince(r.end) >= 60 {
                r.end = now
                Ends.put(r)
                save()
                Store.shared.rebuild()
                // الأداة مرة كل ربع ساعة تكفيها
                if now.timeIntervalSince(sharedAt) > 900 { share(); WidgetCenter.shared.reloadAllTimelines() }
            }
        }
        let s = running == nil && late == nil && Commute.shared.atWork
            ? shifts.last { $0.planned <= now && now.timeIntervalSince($0.planned) < Self.offer && mayStay($0) } : nil
        if s != still { still = s }
    }

    // MARK: الحفظ

    private func setLate(_ l: Overstay?) {
        late = l
        guard saves else { return }
        ud.set(l.flatMap { try? JSONEncoder().encode($0) }, forKey: "late")
    }
    private func save() {
        guard saves else { return }
        ud.set(try? JSONEncoder().encode(Ends.all), forKey: Ends.key)
    }
    private var sharedAt = Date.distantPast
    /// الأداة تحتاج الأيام القريبة وحدها
    private func share() {
        sharedAt = Date()
        guard saves else { return }
        let old = Date().addingTimeInterval(-3 * 86400)
        KeyBox.save((try? JSONEncoder().encode(Ends.all.filter { $0.start > old })).flatMap { String(data: $0, encoding: .utf8) } ?? "", .ends)
    }
    /// الجزيرة أولًا، ثم الأداة والروزنامة
    private func changed() async {
        save()
        Store.shared.rebuild()
        await beat()
        await Store.shared.showNow()
        share()
        WidgetCenter.shared.reloadAllTimelines()
        await PhoneCalendar.sync(Store.shared.days)
    }

    // MARK: نصوص

    /// أقرب خمس دقائق، كدرجات الشريط
    nonisolated static func five(_ d: Date, _ r: FloatingPointRoundingRule) -> Date {
        Date(timeIntervalSinceReferenceDate: (d.timeIntervalSinceReferenceDate / 300).rounded(r) * 300)
    }
    static func counted(_ iv: Interval) -> String {
        let t = ltr(clockText(iv.end))
        return tr("حُسب وقتك حتى \(t)", "Counted until \(t)", "Gezählt bis \(t)", "Contato fino alle \(t)")
    }

    #if DEBUG
    private var staged = false
    /// للتصوير: ‎-over يعمل بعد وقته، و‎-late خرج متأخرًا. وأمس انتهى بعد وقته بنصف ساعة
    func demo() {
        guard !staged else { return }
        staged = true
        let args = ProcessInfo.processInfo.arguments, today = rome.startOfDay(for: Date())
        guard let start = DayPlan.time("07:40", on: today), let due = DayPlan.time("12:10", on: today) else { return }
        if args.contains("-over") { Ends.put(RealEnd(start: start, end: max(due, Demo.now), open: true, seen: nil)) }
        if args.contains("-late") { late = Overstay(start: start, due: due, left: due.addingTimeInterval(33 * 60)) }
        if let y = rome.date(byAdding: .day, value: -1, to: start) { Ends.put(RealEnd(start: y, end: y.addingTimeInterval(5 * 3600))) }
    }
    func load(_ l: Overstay?) { late = l }
    #endif
}

extension Interval: Identifiable { var id: Date { start } }

/// زيادة 30 دقيقة، نحو 4 يورو
func extraText(_ iv: Interval, money: Bool = true) -> String {
    let more = iv.extra > 0, t = spanText(abs(iv.extra)), e = approx(euros(abs(iv.extra) / 3600 * Pay.netPerHour) + euroMark)
    return tr(more ? "زيادة \(t)" : "أقل بـ \(t)", more ? "\(t) more" : "\(t) less", more ? "\(t) länger" : "\(t) kürzer", more ? "\(t) in più" : "\(t) in meno") + (money ? comma + e : "")
}

// MARK: شريط القياس

/// شريط الخيّاط: اسحبه تحت الدبوس حتى يقف على الوقت الذي انتهيت فيه. كل درجة خمس دقائق
struct TapePage: View {
    let shift: Interval
    @ObservedObject private var overtime = Overtime.shared
    @StateObject private var roll = Roll()
    @Environment(\.dismiss) private var dismiss
    @State private var saving = false

    /// أول درجة بعد البداية بخمس دقائق، وآخرها قبل النوبة التالية
    private var first: Date { Overtime.five(shift.start, .down).addingTimeInterval(300) }
    private var steps: Int {
        let last = min(shift.planned.addingTimeInterval(Overtime.most), overtime.next(after: shift) ?? .distantFuture)
        return max(1, Int(last.timeIntervalSince(first) / 300))
    }
    private var late: Overstay? { overtime.late.flatMap { $0.start == shift.start ? $0 : nil } }
    /// سؤال عن وقت رأيناك تخرج فيه
    private var seen: Overstay? { late?.lost == true ? nil : late }
    private var at: Date { first.addingTimeInterval(Double(roll.step) * 300) }
    private func step(_ d: Date) -> Int { max(0, min(steps, Int((d.timeIntervalSince(first) / 300).rounded()))) }
    /// على أي وقت يقف الشريط حين تفتحه
    private var goal: Int { step(seen?.end ?? (shift.open ? Demo.now : shift.end)) }
    private var picked: Interval { Interval(start: shift.start, end: abs(at.timeIntervalSince(shift.planned)) < 150 ? shift.planned : at, text: "", due: shift.planned) }

    var body: some View {
        let p = picked, same = p.extra == 0
        VStack(spacing: 0) {
            head
            Text(ltr(clockText(p.end))).font(.clock(104)).tight(84).foregroundStyle(Ink.chalk)
                .contentTransition(.numericText()).animation(.snappy(duration: 0.18), value: roll.step)
                .padding(.top, 6).accessibilityHidden(true)
            Text(same ? tr("كما في الجدول", "As scheduled", "Wie im Plan", "Come da orario") : extraText(p)).font(.suit(23, .semi)).foregroundStyle(same ? Ink.ash : Ink.rose)
                .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 20)
            Tape(roll: roll, first: first, steps: steps, due: shift.planned, start: step(shift.planned), goal: goal)
                .frame(height: 124).padding(.top, 10)
                .accessibilityElement().accessibilityIdentifier("tape")
                .accessibilityLabel(tr("وقت النهاية", "End time", "Ende", "Ora di fine"))
                .accessibilityValue(clockText(p.end) + comma + (same ? tr("كما في الجدول", "as scheduled", "wie im Plan", "come da orario") : extraText(p)))
                .accessibilityAdjustableAction { d in roll.go(max(0, min(steps, roll.step + (d == .increment ? 1 : -1))), animated: false) }
            buttons(p).padding(.horizontal, 20).padding(.top, 16)
            Spacer(minLength: 0)
        }
        .padding(.top, 26)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .presentationDetents([.height(478)])
        .presentationDragIndicator(.visible)
        .presentationBackground { Lining() }
        .presentationCornerRadius(30)
        .environment(\.colorScheme, .dark)
    }

    private var head: some View {
        VStack(spacing: -4) {
            Text(seen == nil ? tr("متى انتهيت؟", "When did you finish?", "Wann warst du fertig?", "A che ora hai finito?") : tr("هل كنت تعمل؟", "Were you working?", "Hast du gearbeitet?", "Stavi lavorando?"))
                .font(.suit(28, .semi)).foregroundStyle(Ink.chalk).accessibilityAddTraits(.isHeader)
            Text(late?.line ?? relativeDayName(shift.start).firstUp + comma + tr("الجدول حتى \(ltr(clockText(shift.planned)))", "scheduled until \(clockText(shift.planned))", "laut Plan bis \(clockText(shift.planned))", "in orario fino alle \(clockText(shift.planned))"))
                .font(.suit(20)).foregroundStyle(Ink.ash)
        }
        .lineLimit(1).minimumScaleFactor(0.65).padding(.horizontal, 20)
    }

    private func buttons(_ p: Interval) -> some View {
        let t = ltr(clockText(p.end))
        let word = seen != nil ? tr("احسبها حتى \(t)", "Count until \(t)", "Bis \(t) zählen", "Conta fino alle \(t)")
            : shift.open ? tr("انتهيت \(t)", "Finished at \(t)", "Fertig um \(t)", "Finito alle \(t)")
            : tr("احفظ", "Save", "Speichern", "Salva")
        return VStack(spacing: 4) {
            Button { done { await overtime.keep(shift.start, p.end) } } label: { Pill(text: word) }
                .buttonStyle(Squeeze()).accessibilityIdentifier("tape-save")
            Button {
                if late != nil { done { await overtime.no() } }
                else if shift.due != nil { done { await overtime.keep(shift.start, shift.planned) } }
                else { tap(); dismiss() }
            } label: {
                Text(seen != nil ? tr("لا، لم أكن أعمل", "No, I wasn't working", "Nein, nicht gearbeitet", "No, non stavo lavorando")
                     : shift.due != nil || late != nil ? tr("أرجعها كما في الجدول", "Back to the schedule", "Zurück zum Plan", "Torna all'orario")
                     : tr("إلغاء", "Cancel", "Abbrechen", "Annulla"))
                    .font(.suit(21)).foregroundStyle(Ink.ash).frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
            }
            .buttonStyle(Squeeze()).accessibilityIdentifier("tape-no")
        }
    }

    private func done(_ work: @escaping @MainActor () async -> Void) {
        guard !saving else { return }
        saving = true
        haptic(.success)
        finish(work)
        dismiss()
    }
}

/// أين وصل الشريط. السحب والقصور الذاتي من النظام، ويقف دائمًا على درجة
@MainActor
final class Roll: NSObject, ObservableObject, UIScrollViewDelegate {
    static let gap: CGFloat = 13
    @Published private(set) var x: CGFloat = 0
    fileprivate var steps = 1
    fileprivate var due = 0
    fileprivate weak var view: UIScrollView?
    var step: Int { max(0, min(steps, Int((x / Self.gap).rounded()))) }

    func go(_ s: Int, animated: Bool) {
        view?.setContentOffset(CGPoint(x: CGFloat(s) * Self.gap, y: 0), animated: animated)
        if !animated { x = CGFloat(s) * Self.gap }
    }
    func scrollViewDidScroll(_ v: UIScrollView) {
        let old = step
        x = v.contentOffset.x
        guard step != old, v.isTracking || v.isDecelerating else { return }
        if step == due { tap(.rigid) } else { UISelectionFeedbackGenerator().selectionChanged() }
    }
    func scrollViewWillEndDragging(_ v: UIScrollView, withVelocity: CGPoint, targetContentOffset t: UnsafeMutablePointer<CGPoint>) {
        t.pointee.x = max(0, min(CGFloat(steps), (t.pointee.x / Self.gap).rounded())) * Self.gap
    }
}

private struct Tape: View {
    @ObservedObject var roll: Roll
    let first: Date, steps: Int, due: Date
    /// يبدأ عند نهاية الجدول، ثم ينزلق إلى وقتك
    let start: Int, goal: Int
    private static let high: CGFloat = 84

    var body: some View {
        ZStack(alignment: .top) {
            Canvas { g, size in draw(&g, size) }
                .frame(height: Self.high + 22).shadow(color: .black.opacity(0.55), radius: 9, y: 6)
                .padding(.top, 18)
            pin
            Drag(roll: roll, steps: steps, start: start, goal: goal)
        }
        .environment(\.layoutDirection, .leftToRight)          // الساعات من اليسار إلى اليمين دائمًا
    }

    /// دبوس الخيّاط: يشير إلى الوقت المختار
    private var pin: some View {
        VStack(spacing: -1) {
            Circle().fill(RadialGradient(colors: [Color(hex: 0xFF7A80), Ink.thread, Color(hex: 0x7A0F16)], center: UnitPoint(x: 0.34, y: 0.28), startRadius: 0, endRadius: 11)).frame(width: 17, height: 17)
            Capsule().fill(LinearGradient(colors: [Color(hex: 0x6B6E76), Color(hex: 0xC9CCD3), Color(hex: 0x4A4C54)], startPoint: .leading, endPoint: .trailing)).frame(width: 2.6, height: Self.high + 4)
        }
        .shadow(color: .black.opacity(0.45), radius: 2, x: 2, y: 2)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func draw(_ g: inout GraphicsContext, _ size: CGSize) {
        let h = Self.high, gap = Roll.gap, mid = size.width / 2, x0 = mid - roll.x, x1 = x0 + CGFloat(steps) * gap
        // القماش: يبدأ بطرفه المعدني وينتهي حيث لا وقت بعده
        let from = max(-20, x0 - 34), to = min(size.width + 20, x1 + 30)
        let band = CGRect(x: from, y: 0, width: max(0, to - from), height: h)
        g.fill(Path(roundedRect: band, cornerRadius: 3), with: .linearGradient(Gradient(stops: [.init(color: Color(hex: 0xFDFDFC), location: 0), .init(color: Color(hex: 0xF1F1EF), location: 0.5), .init(color: Color(hex: 0xD6D7DA), location: 1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        for y in [4.5, h - 4.5] { g.stroke(Self.line(band.minX, y, band.maxX, y), with: .color(.black.opacity(0.22)), lineWidth: 0.7) }
        if x0 > -40 {
            let tip = CGRect(x: x0 - 36, y: -1.5, width: 24, height: h + 3)
            g.fill(Path(roundedRect: tip, cornerRadius: 2.5), with: .linearGradient(Gradient(colors: [Color(hex: 0xF4F5F7), Color(hex: 0x8D9098), Color(hex: 0xD5D7DC), Color(hex: 0x74777F)]), startPoint: CGPoint(x: tip.minX, y: 0), endPoint: CGPoint(x: tip.maxX, y: h)))
            for y in [h * 0.25, h * 0.75] { g.fill(Path(ellipseIn: CGRect(x: tip.midX - 2.5, y: y - 2.5, width: 5, height: 5)), with: .color(.black.opacity(0.45))) }
        }
        // ما زاد على الجدول أو نقص: خيط أحمر من نهاية الجدول إلى الدبوس
        let dx = x0 + CGFloat(due.timeIntervalSince(first) / 300) * gap
        if abs(dx - mid) > 2 {
            g.stroke(Self.line(dx, h * 0.80, mid, h * 0.80), with: .color(Ink.thread), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [7, 5.4]))
        }
        let a = max(0, Int((-20 - x0) / gap)), b = min(steps, Int((size.width + 20 - x0) / gap))
        if a <= b {
            for i in a...b {
                let x = x0 + CGFloat(i) * gap, d = first.addingTimeInterval(Double(i) * 300), m = rome.component(.minute, from: d)
                let tall: CGFloat = m == 0 ? 23 : m == 30 ? 18 : m % 15 == 0 ? 14 : 9
                let ink = GraphicsContext.Shading.color(Ink.ink.opacity(m % 30 == 0 ? 0.95 : 0.62)), w: CGFloat = m == 0 ? 1.9 : 1.2
                g.stroke(Self.line(x, 0, x, tall), with: ink, lineWidth: w)
                g.stroke(Self.line(x, h, x, h - tall * 0.55), with: ink, lineWidth: w)
                if m == 0 {
                    let hour = rome.component(.hour, from: d) % 12
                    g.draw(Text(loc("\(hour == 0 ? 12 : hour)")).font(.suit(40, .semi)).foregroundStyle(Ink.ink), at: CGPoint(x: x, y: h * 0.50))
                } else if m == 30 {
                    g.draw(Text(loc("30")).font(.suit(19)).foregroundStyle(Ink.soft), at: CGPoint(x: x, y: h * 0.42))
                }
            }
        }
        // نهاية الجدول
        g.stroke(Self.line(dx, -2, dx, h + 5), with: .color(Ink.thread), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))
        g.draw(Text(tr("الجدول", "Plan", "Plan", "Orario")).font(.suit(17, .semi)).foregroundStyle(Ink.rose), at: CGPoint(x: dx, y: h + 14))
    }
    private static func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x1, y: y1))
        p.addLine(to: CGPoint(x: x2, y: y2))
        return p
    }
}

/// لا يرسم شيئًا: يأخذ السحب فقط
private struct Drag: UIViewRepresentable {
    let roll: Roll
    let steps: Int, start: Int, goal: Int

    final class Strip: UIScrollView {
        var ready: (() -> Void)?
        var length: CGFloat = 0
        override func layoutSubviews() {
            super.layoutSubviews()
            let size = CGSize(width: length + bounds.width, height: bounds.height)
            guard bounds.width > 0, contentSize != size else { return }
            contentSize = size
            ready?()
            ready = nil
        }
    }
    func makeUIView(context: Context) -> Strip {
        let v = Strip()
        v.semanticContentAttribute = .forceLeftToRight
        v.showsHorizontalScrollIndicator = false
        v.alwaysBounceHorizontal = true
        v.decelerationRate = .fast
        v.length = CGFloat(steps) * Roll.gap
        v.isAccessibilityElement = false
        v.delegate = roll
        let roll = self.roll, start = self.start, goal = self.goal
        roll.view = v
        roll.steps = steps
        roll.due = start
        v.ready = { [weak v] in
            // بعد الرسم الأول، فلا تتغيّر الصفحة وهي تُرسم
            DispatchQueue.main.async {
                let still = UIAccessibility.isReduceMotionEnabled || Demo.still
                roll.go(still ? goal : start, animated: false)
                guard !still, goal != start else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { if v?.isTracking == false { roll.go(goal, animated: true) } }
            }
        }
        return v
    }
    func updateUIView(_ v: Strip, context: Context) {}
}
