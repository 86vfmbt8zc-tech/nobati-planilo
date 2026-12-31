import SwiftUI
import UIKit

// قطع البدلة: القميص والسترة والبابيون والأزرار والوردة. صور مرسومة بضوء حقيقي (من Design)،
// تُفك مرة واحدة خارج الشاشة، فلا تتوقف الحركة لتنتظر صورة

enum Art {
    private static let box: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 110 << 20
        return c
    }()

    static func image(_ name: String) -> UIImage? {
        if let i = box.object(forKey: name as NSString) { return i }
        guard let i = fresh(name) else { return nil }
        box.setObject(i, forKey: name as NSString, cost: Int(i.size.width * i.scale * i.size.height * i.scale) * 4)
        return i
    }
    /// بلا حفظ: للقطات البابيون، تعيش قدر الحركة
    static func fresh(_ name: String) -> UIImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "Art"), let raw = UIImage(contentsOfFile: url.path) else { return nil }
        return raw.preparingForDisplay() ?? raw
    }
    static func drop() { box.removeAllObjects() }
    /// قبل أول رسم: كلها معًا على أنوية المعالج
    static func warm(_ names: [String]) {
        DispatchQueue.concurrentPerform(iterations: names.count) { _ = image(names[$0]) }
    }
}

/// الصور تُترك والتطبيق في الخلفية: هو هناك ليحسب نوبتك، والهاتف يغلق أثقل التطبيقات أولًا
@MainActor
final class Gallery: ObservableObject {
    static let shared = Gallery()
    @Published private(set) var open = true
    private var base: [String] = []
    private var next: [String] = []

    /// ما تحتاجه أول شاشة، قبل أن تُرسم
    func first(_ a: Attire?) {
        guard base.isEmpty else { return }
        base = ["shirt", "sash", "untied", "tied", "jacket-" + (a?.cloth ?? .black).file]
        Art.warm(base)
        if a != nil, !Demo.still { Task { await Knots.shared.load() } }      // البابيون يُعقد بعد لحظة
    }
    /// ما قد تذهب إليه بعدها: سترات أيامك القادمة والبطانة. تُفك بعيدًا عن الشاشة
    func ahead(_ cloths: Set<Cloth>) async {
        next = cloths.map { "jacket-" + $0.file } + ["lining"]
        await stock()
    }
    private func stock() async {
        let l = next
        await Task.detached(priority: .utility) { Art.warm(l) }.value
    }
    /// بعد أن يلتقط النظام صورة الشاشة لقائمة التطبيقات
    func close() async {
        try? await Task.sleep(for: .seconds(2))
        guard UIApplication.shared.applicationState == .background else { return }
        open = false
        Art.drop()
        Knots.shared.drop()
    }
    func wake() {
        guard !open else { return }
        Art.warm(base)
        open = true
        Task { await stock() }
    }
}

struct Picture: View {
    let name: String
    @ObservedObject private var gallery = Gallery.shared
    init(_ n: String) { name = n }
    var body: some View {
        if gallery.open, let i = Art.image(name) { Image(uiImage: i).resizable().interpolation(.high).accessibilityHidden(true) } else { Color.clear }
    }
}

// MARK: القميص والسترة

/// كلاهما مرسوم بمقاس الشاشة كلها
struct Shirt: View { var body: some View { Picture("shirt") } }

struct Jacket: View {
    let cloth: Cloth
    var body: some View { Picture("jacket-" + cloth.file).allowsHitTesting(false) }
}

/// بطانة السترة: خلفية الصفحات الداكنة
struct Lining: View {
    var body: some View {
        Ink.coal.overlay { Picture("lining").scaledToFill() }.clipped().ignoresSafeArea().accessibilityHidden(true)
    }
}

// MARK: البابيون

/// لقطات العقد من المفكوك إلى المعقود. تُجهَّز قبل الحركة وتُترك بعدها، فلا تثقل الهاتف طول النوبة
@MainActor
final class Knots: ObservableObject {
    static let shared = Knots()
    struct Frame: @unchecked Sendable { let image: UIImage, box: CGRect }
    @Published private(set) var ready = false
    private var frames: [Frame] = []
    private var work: Task<[Frame], Never>?      // لا تُفك مرتين في وقت واحد
    private var asked = 0
    private static let boxes: [CGRect] = {
        guard let u = Bundle.main.url(forResource: "tie", withExtension: "json", subdirectory: "Art"), let d = try? Data(contentsOf: u),
              let l = try? JSONDecoder().decode([[CGFloat]].self, from: d) else { return [] }
        return l.map { CGRect(x: $0[0], y: $0[1], width: $0[2], height: $0[3]) }
    }()

    func load() async {
        asked += 1
        guard frames.isEmpty else { return }
        let boxes = Self.boxes
        let job = work ?? Task.detached(priority: .userInitiated) { () -> [Frame] in
            var out = [UIImage?](repeating: nil, count: boxes.count)
            out.withUnsafeMutableBufferPointer { b in
                nonisolated(unsafe) let b = b
                DispatchQueue.concurrentPerform(iterations: b.count) { b[$0] = Art.fresh(String(format: "knot-%02d", $0)) }
            }
            // لقطة ناقصة تفسد الحركة كلها: إما الكل أو لا شيء
            return out.contains { $0 == nil } ? [] : zip(out, boxes).compactMap { i, r in i.map { Frame(image: $0, box: r) } }
        }
        work = job
        let list = await job.value
        guard work == job else { return }            // وصلت مع طلب آخر، أو تُركت قبل أن تصل
        work = nil
        frames = list
        ready = !list.isEmpty
    }
    /// تُترك بعد أن تهدأ الحركة بلحظة، إلا إذا طُلبت من جديد. وتُترك ولو أُغلقت الصفحة التي طلبتها
    func rest() {
        let mine = asked
        Task {
            try? await Task.sleep(for: .seconds(3))
            if mine == asked { drop() }
        }
    }
    func drop() {
        work = nil
        frames = []
        if ready { ready = false }
    }
    /// اللقطتان حول هذه اللحظة، وكم تظهر الثانية
    func at(_ t: Double) -> (Frame, Frame, Double)? {
        guard frames.count > 1 else { return nil }
        let p = max(0, min(1, t)) * Double(frames.count - 1), i = min(frames.count - 2, Int(p))
        // إصبعك قد يقف في المنتصف: لقطة واحدة واضحة أكثر الوقت، لا صورتان فوق بعضهما
        return (frames[i], frames[i + 1], max(0, min(1, (p - Double(i) - 0.5) * 2.6 + 0.5)))
    }
}

/// البابيون فوق الجزيرة. t: صفر مفكوك حول الياقة، وواحد معقود
struct Bow: View, Animatable {
    var t: Double
    let width: CGFloat
    /// أين منتصف الجزيرة من أعلى الشاشة
    let island: CGFloat
    /// كيف كان قبل أن يتحرك: يبقى كذلك إن تأخرت اللقطات
    var before = 0.0
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }
    private var k: CGFloat { width / 393 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if t > 0.998 { still("tied") } else if t < 0.002 { still("untied") }
            else if let (a, b, f) = Knots.shared.at(t) { shot(a); shot(b).opacity(f) }
            else { still(before > 0.5 ? "tied" : "untied") }
        }
        .frame(width: 400 * k, height: 424 * k, alignment: .topLeading)
        .offset(y: island - 33.5 * k)          // في الصورة منتصف الجزيرة على بعد ٣٣٫٥ من أعلاها
        .frame(width: width, alignment: .center)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func still(_ n: String) -> some View { Picture(n).frame(width: 400 * k, height: 424 * k) }
    private func shot(_ f: Knots.Frame) -> some View {
        Image(uiImage: f.image).resizable().frame(width: f.box.width * k, height: f.box.height * k).offset(x: f.box.minX * k, y: f.box.minY * k)
    }
}

// MARK: الأزرار والوردة

/// زر القميص بحجر من لون السترة. القياس قطر الزر نفسه، والظل حوله زيادة
struct Stud: View {
    var cloth = Cloth.black
    var size: CGFloat = 20
    var body: some View {
        Image("Stud/" + cloth.file).resizable().interpolation(.high).frame(width: size * 1.456, height: size * 1.456).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// عروة تنتظر زرها
struct Hole: View {
    var width: CGFloat = 15
    var dark = false
    var body: some View {
        Capsule().fill(dark ? Color.black.opacity(0.75) : Color(hex: 0x4A4C54)).frame(width: width, height: 1.6)
            .padding(1.2).background(Capsule().fill(dark ? Color.white.opacity(0.20) : Color(hex: 0xA5A8B1)))
            .accessibilityHidden(true)
    }
}

/// وردة العروة تتفتح مع يومك: صفر برعم، وواحد متفتحة كلها
struct Rose: View, Animatable {
    var open: Double
    var flower = Flower.red
    var size: CGFloat = 76
    var big = false              // صورها أكبر ومراحلها أقل، لصفحة الحصاد
    var animatableData: Double {
        get { open }
        set { open = newValue }
    }
    var body: some View {
        let steps = big ? 4 : 8, name = big ? "bloom" : "rose-" + flower.file
        let p = max(0, min(1, open)) * Double(steps), i = min(steps - 1, Int(p))
        ZStack {
            Picture("\(name)-\(i)")
            Picture("\(name)-\(i + 1)").opacity(p - Double(i))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// بدلة على علّاقتها، والعلّاقة وحدها يوم الراحة. big: للخيّاط
struct Hanging: View {
    let attire: Attire?
    let width: CGFloat
    var big = false
    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if big { Picture(attire.map { "mini-" + $0.cloth.file } ?? "hanger") } else { Image("Mini/" + (attire?.cloth.file ?? "hanger")).resizable().interpolation(.high) }
            }
            .frame(width: width, height: width * 252 / 150)
            if let f = attire?.flower, f != .none {
                Image("Mini/" + f.file).resizable().interpolation(.high).frame(width: width * 0.128, height: width * 0.128).offset(x: width * 0.606, y: width * 0.482)
            }
        }
        .frame(width: width, height: width * 252 / 150, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: ما يُلمس

/// زر مغلّف بالساتان
struct Cuff: View {
    let icon: String
    var side: CGFloat = 44
    var body: some View {
        Image(systemName: icon).font(.system(size: side * 0.39, weight: .medium)).foregroundStyle(Ink.chalk).frame(width: side, height: side).background { Satin(shape: Circle()) }.contentShape(Circle())
    }
}

/// ساتان أسود: لمعة من أعلى اليسار، وحافة رفيعة يمسكها الضوء
struct Satin<S: InsettableShape>: View {
    let shape: S
    var body: some View {
        shape.fill(LinearGradient(stops: [.init(color: Color(hex: 0x4A4C54), location: 0), .init(color: Color(hex: 0x232428), location: 0.38), .init(color: Color(hex: 0x0E0E10), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8) }
            .shadow(color: .black.opacity(0.5), radius: 5, y: 3)
    }
}

/// الزر الأساسي: قماش القميص على السواد، أو ساتان على البياض
struct Pill: View {
    let text: String
    var icon: String?
    var light = true
    var body: some View {
        HStack(spacing: 8) {
            if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
            Text(text).font(.suit(22, .semi)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(light ? Ink.ink : Ink.chalk)
        .frame(maxWidth: .infinity).frame(minHeight: 50).padding(.horizontal, 14)
        .background { if light { Capsule().fill(Ink.card) } else { Satin(shape: Capsule()) } }
        .contentShape(Capsule())
    }
}

/// مفتاح على شكل عروة وزر: إذا تزرّر فهو شغّال
struct Buttoned: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Button { tap(c.isOn ? .soft : .rigid); withAnimation(.spring(duration: 0.3, bounce: 0.25)) { c.isOn.toggle() } } label: {
            HStack(spacing: 10) {
                c.label
                Spacer(minLength: 6)
                ZStack(alignment: c.isOn ? .trailing : .leading) {
                    Capsule().fill(c.isOn ? AnyShapeStyle(LinearGradient(colors: [.white, Color(hex: 0xDADCE1)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white.opacity(0.09)))
                        .overlay { Capsule().inset(by: 3).stroke(c.isOn ? Color(hex: 0xA9ACB5) : .white.opacity(0.28), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2.4])) }
                    Stud(size: 24).padding(.horizontal, 4).saturation(c.isOn ? 1 : 0).opacity(c.isOn ? 1 : 0.75)
                }
                .frame(width: 58, height: 32)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

// MARK: الحزام

enum Tab: Int, CaseIterable, Identifiable {
    case today, days, team, pay
    var id: Int { rawValue }
    var name: String {
        switch self {
        case .today: return tr("اليوم", "Today", "Heute", "Oggi")
        case .days: return tr("الأيام", "Days", "Tage", "Giorni")
        case .team: return tr("الفريق", "Team", "Team", "Team")
        case .pay: return tr("الراتب", "Pay", "Gehalt", "Paga")
        }
    }
}

/// حزام الخصر أسفل الشاشة، وعليه أبواب التطبيق
struct Sash: View {
    let size: CGSize
    @Binding var tab: Tab
    /// ارتفاع الحزام الظاهر حتى أسفل الشاشة
    static func tall(_ h: CGFloat) -> CGFloat { (h * 0.112).rounded() }
    var body: some View {
        let h = Self.tall(size.height), full = h * 118 / 112          // فوق الحزام ظله
        ZStack(alignment: .top) {
            Picture("sash").frame(width: size.width, height: full)
            HStack(spacing: 0) {
                ForEach(Tab.allCases) { t in
                    let on = t == tab
                    Button { guard !on else { return }; UISelectionFeedbackGenerator().selectionChanged(); tab = t } label: {
                        VStack(spacing: 1) {
                            Text(t.name).font(.suit(21, on ? .semi : .medium)).foregroundStyle(on ? Color.white : Ink.ash)
                            Circle().fill(Ink.thread).frame(width: 6, height: 6).opacity(on ? 1 : 0).scaleEffect(on ? 1 : 0.3)
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.top, 5).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("tab-\(t)").accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .animation(.easeOut(duration: 0.16), value: tab)
            .padding(.horizontal, 12)
            .frame(height: h * 0.60).padding(.top, full * 0.05 + h * 0.165)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .frame(width: size.width, height: full, alignment: .top)
    }
}

/// ما يمر تحت الساعة والبطارية يذوب، فلا يختلط بهما
struct Veil: View {
    let height: CGFloat
    var body: some View {
        let c = Color(hex: 0x121215)
        LinearGradient(stops: [.init(color: c, location: 0.52), .init(color: c.opacity(0.66), location: 0.76), .init(color: c.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
            .frame(height: height + 16).allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// صفحة صاعدة على البطانة: ما يمر تحت عنوانها يذوب قبل أن يختلط به
struct Backing: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                GeometryReader { g in Veil(height: g.safeAreaInsets.top - 8).offset(y: -g.safeAreaInsets.top) }.allowsHitTesting(false)
            }
            .background { Lining() }
    }
}

/// قضيب الخزانة: معدن يلمع من فوقه
struct Rod: View {
    var body: some View {
        Rectangle().fill(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: Color(hex: 0xB9BCC3), location: 0.30), .init(color: Color(hex: 0x565960), location: 0.62), .init(color: Color(hex: 0x8F9299), location: 1)], startPoint: .top, endPoint: .bottom)).accessibilityHidden(true)
    }
}

// MARK: صفحات البطانة

extension View {
    /// سطح من القماش على البطانة: مجموعة صفوف أو بطاقة
    func panel(_ r: CGFloat = 20) -> some View {
        background {
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color(hex: 0x1D1D21).opacity(0.92))
                .overlay { RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.17), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8) }
        }
    }
    /// علامة منسوجة كالتي تُخاط داخل السترة
    func label(_ r: CGFloat = 9) -> some View {
        background {
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color(hex: 0x121215))
                .overlay { RoundedRectangle(cornerRadius: max(2, r - 4), style: .continuous).inset(by: 4.5).stroke(.white.opacity(0.30), style: StrokeStyle(lineWidth: 0.9, dash: [3.4, 2.8])) }
                .overlay { RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(.white.opacity(0.08), lineWidth: 0.7) }
        }
    }
}

/// بين الصفوف: درزة لا خط
struct SeamLine: View {
    var inset: CGFloat = 0
    var light = false
    var body: some View {
        Seam().stroke(light ? Ink.line : .white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 3.4])).frame(height: 1).padding(.leading, inset).accessibilityHidden(true)
    }
}

/// عنوان قسم
struct Heading: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text).font(.suit(26, .semi)).foregroundStyle(Ink.chalk).padding(.horizontal, 6).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// معلومة على علامة منسوجة
struct Fact: View {
    let title: String, value: String
    var note: String?
    var alarm = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.suit(18)).foregroundStyle(Ink.ash)
            Text(value).font(.suit(28, .semi)).foregroundStyle(alarm ? Ink.rose : Ink.chalk).contentTransition(.numericText())
            if let note { Text(note).font(.suit(16.5)).foregroundStyle(Ink.ash) }
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .padding(.horizontal, 17).padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .label(12)
        .accessibilityElement(children: .combine)
    }
}

/// أيقونة على زر صغير
struct Badge: View {
    let icon: String
    var light = false
    var side: CGFloat = 38
    var body: some View {
        Image(systemName: icon).font(.system(size: side * 0.43, weight: .medium)).foregroundStyle(light ? Ink.ink : Ink.chalk)
            .frame(width: side, height: side)
            .background(Circle().fill(light ? Color(hex: 0xEDEEF0) : Color.white.opacity(0.10)))
            .overlay { Circle().strokeBorder(light ? Color.black.opacity(0.10) : Color.white.opacity(0.14), lineWidth: 0.8) }
            .accessibilityHidden(true)
    }
}

/// صفحة تصعد فوق الصفحة، وزر «تم» يرجعك
struct Leaf<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            content
                .modifier(Backing())
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { DoneButton { dismiss() } } }
        }
        .modifier(Tongue())
        .presentationBackground { Lining() }
        .presentationCornerRadius(30)
    }
}

struct DoneButton: View {
    let go: () -> Void
    var body: some View {
        Button(action: go) { Text(tr("تم", "Done", "Fertig", "Fatto")).font(.suit(21, .semi)).foregroundStyle(Ink.chalk) }.accessibilityIdentifier("done")
    }
}

/// والبيانات في الطريق، أول مرة
var waitWord: String { tr("لحظة", "One moment", "Einen Moment", "Un attimo") }

/// لا شيء هنا بعد
struct Empty: View {
    let title: String
    var line: String?
    var body: some View {
        VStack(spacing: 4) {
            Hanging(attire: nil, width: 170).frame(height: 96, alignment: .top).clipped()
            Text(title).font(.suit(27, .semi)).foregroundStyle(Ink.chalk)
            if let line { Text(line).font(.suit(20)).foregroundStyle(Ink.ash) }
        }
        .multilineTextAlignment(.center).padding(30).frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
