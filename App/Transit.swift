import SwiftUI

/// ما يخص بطاقة المواصلات وحدها: شبكتها ونوعها وشريحتها
struct Tram: Codable, Hashable {
    enum Plan: String, CaseIterable, Identifiable {
        case flex, family, year, month, u19, u26, senior
        var id: String { rawValue }
        var label: String {
            switch self {
            case .flex: return L("مرنة، تدفع بالرحلة")
            case .family: return L("مرنة للعائلة")
            case .year: return L("سنوية")
            case .month: return L("شهرية")
            case .u19: return L("حتى %@ سنة", digits(19))
            case .u26: return L("حتى %@ سنة", digits(26))
            case .senior: return L("من %@ سنة فما فوق", digits(65))
            }
        }
        /// تُقرَّب عند الصعود وعند النزول
        var twice: Bool { [.flex, .family, .year, .month].contains(self) }
        /// تدفع بقدر ما قطعت: نسيان النزول يكلّفك
        var metered: Bool { self == .flex || self == .family }
    }
    var tyrol = true            // شبكة جنوب تيرول. وإلا: شبكة أخرى
    var kind = Plan.flex.rawValue
    var chip: String?           // بصمة شريحتها
    var drawn: Bool?            // صفحتها رسمناها نحن من بياناتها، لا صورة منك

    var plan: Plan { get { Plan(rawValue: kind) ?? .flex } set { kind = newValue.rawValue } }
    var network: String { tyrol ? L("جنوب تيرول") : L("شبكة أخرى") }
    /// ما يُكتب على غلافها حين لا تاريخ لها
    var line: String { tyrol ? plan.label : L("بطاقة مواصلات") }

    /// صفحة تطبيق الشبكة الرسمي: فيه وحده تُؤكَّد الرحلة من الهاتف
    static let app = URL(string: "https://apps.apple.com/app/id883614138")!
    static let link = "khazna://transit"
    static let teal = Color(red: 0.078, green: 0.522, blue: 0.498), deep = Color(red: 0.051, green: 0.361, blue: 0.384)
}

extension Doc {
    var ride: Tram { get { pass ?? Tram() } set { pass = newValue } }
    /// «وثيقة» بلا نوع ألبستها أنت غلاف المواصلات: هي بطاقة مواصلات، فلها ما لها
    mutating func board() {
        guard kind == .other, guise == Guise.transit.rawValue else { return }
        kind = .transit
        guise = nil
        if title.trimmingCharacters(in: .whitespaces) == "وثيقة" || title == DocKind.other.name { title = ""; titled = nil }
    }
}

/// القطار على الغلاف: ينطلق، ويصل غيره ويقف. واقف في القائمة
struct TrainPass: View {
    @Environment(\.trainTurn) private var turn
    var body: some View {
        Image("Covers/transit-train").resizable().frame(width: 300, height: 44)
            .keyframeAnimator(initialValue: CGFloat(0), trigger: turn) { v, x in v.offset(x: x) } keyframes: { _ in
                CubicKeyframe(-372, duration: 0.42 * Demo.pace, startVelocity: 0, endVelocity: -1500)
                MoveKeyframe(388)
                CubicKeyframe(0, duration: 0.86 * Demo.pace, startVelocity: -1350, endVelocity: 0)
            }
            .position(x: 168, y: 181.2)
            .accessibilityHidden(true)
    }
}
private struct TrainTurn: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues { var trainTurn: Int { get { self[TrainTurn.self] } set { self[TrainTurn.self] = newValue } } }

/// ظهر البطاقة، نرسمه من بياناتها حين لا تصوّرها
struct TransitBack: View {
    let doc: Doc
    private let ink = Color(red: 0.04, green: 0.22, blue: 0.27)

    var body: some View {
        let p = doc.ride
        return ZStack(alignment: .topLeading) {
            Color(red: 0.94, green: 0.965, blue: 0.955)
            Guilloche(color: ink.opacity(0.10), petals: 13, middle: UnitPoint(x: 0.84, y: 0.62), size: 0.62)
            Rectangle().fill(ink).frame(height: 34).padding(.top, 20)
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                Text(L("رقم البطاقة")).font(.system(size: 10, weight: .medium)).opacity(0.6)
                Text(doc.number.isEmpty ? "—" : ltr(digits(doc.number))).font(.system(size: 25, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).padding(.top, 1)
                HStack(alignment: .top, spacing: 22) {
                    if !doc.holder.isEmpty { cell(L("الاسم"), doc.holder) }
                    if p.tyrol { cell(L("النوع"), p.plan.label) }
                    if let e = doc.expiry { cell(L("تنتهي في"), dateText(e)) }
                }
                .padding(.top, 14)
            }
            .foregroundStyle(ink).padding(.horizontal, 22).padding(.bottom, 22)
            Image(systemName: "wave.3.right").font(.system(size: 26, weight: .semibold)).foregroundStyle(ink.opacity(0.85)).frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 22).padding(.top, 74)
        }
        .frame(width: GuiseFace.W, height: GuiseFace.H)
        .environment(\.layoutDirection, Lingo.flow).environment(\.colorScheme, .light).dynamicTypeSize(.large)
    }
    private func cell(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(t).font(.system(size: 9.5, weight: .medium)).opacity(0.6)
            Text(v).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
    @MainActor static func page(_ d: Doc) -> Data? {
        let r = ImageRenderer(content: TransitBack(doc: d))
        r.scale = 4
        r.isOpaque = true
        return r.uiImage.map { Paper.pdf([Sheet(image: $0, mm: Straighten.card)]) }
    }
}

/// تحت البطاقة المفتوحة: خط مترو، محطاته ما تفعله بالبطاقة، ثم متى تقرّبها من الجهاز
struct TransitPanel: View {
    @EnvironmentObject private var vault: Vault
    let doc: Doc
    let guide: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var note: String?
    @State private var busy = false
    @State private var paying = false

    var body: some View {
        let p = doc.ride, known = doc.pass != nil && (!p.tyrol || doc.pass?.kind.isEmpty == false)
        return VStack(spacing: 0) {
            if p.tyrol { stop("checkmark", L("أكّد رحلتك من هاتفك"), L("في تطبيق الشبكة الرسمي، ولا تحتاج أن تُخرج البطاقة"), "ride-confirm", first: true) { openURL(Tram.app) } }
            if p.tyrol { stop("iphone.gen3.radiowaves.left.and.right", L("ادفع بتقريب هاتفك"), L("في حافلات المدينة، ببطاقتك البنكية من المحفظة"), "ride-pay") { paying = true } }
            stop("wave.3.right", L("افتحها بتقريبها"), L("قرّب البطاقة من هاتفك فتظهر هنا، بلا أن تبحث عنها"), "ride-guide", first: !p.tyrol, last: !p.tyrol && !Chip.ready, run: guide)
            if Chip.ready {
                stop(p.chip == nil ? "link" : "checkmark.seal.fill", p.chip == nil ? L("اربطها بشريحتها") : L("مربوطة بشريحتها"), p.chip == nil ? L("فتعرفها خزنة من بين بطاقاتك") : L("المس لتتأكد أنها هي"), "ride-chip", last: !p.tyrol) { Task { await touch() } }
                    .disabled(busy)
            }
            if p.tyrol { if known { rules(p.plan) } else { ask } }
        }
        .padding(.vertical, 8)
        .glassPlate(old: 14, solid: true)
        .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
        .alert(L("ادفع بتقريب هاتفك"), isPresented: $paying) {
            Button(L("افتح المحفظة")) { if let u = URL(string: "shoebox://") { openURL(u) } }
            Button(L("إلغاء"), role: .cancel) {}
        } message: { Text(L("يعمل في الحافلات التي على بابها ملصق «tap&go». قرّب هاتفك من الجهاز حين تصعد، ثم مرة ثانية قبل أن تنزل، وإلا قد يُحسب عليك الطريق إلى آخر الخط. المال من بطاقتك البنكية، لا من بطاقة المواصلات.")) }
        .accessibilityElement(children: .contain).accessibilityIdentifier("ride")
    }

    /// محطة كبيرة تلمسها
    private func stop(_ icon: String, _ t: String, _ s: String, _ id: String, first: Bool = false, last: Bool = false, run: @escaping () -> Void) -> some View {
        Button { tap(.light); run() } label: {
            HStack(spacing: 13) {
                node(icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).fontWeight(.semibold).foregroundStyle(.primary)
                    Text(s).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
            .background(alignment: .leading) { Line(first: first, last: last) }
        }
        .buttonStyle(Squeeze(by: 0.98)).accessibilityIdentifier(id)
    }
    private func node(_ icon: String) -> some View {
        Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 42, height: 42)
            .background(Self.glass, in: Circle()).overlay { Circle().strokeBorder(ReaderLight.wait.tint, lineWidth: 1.6) }
    }
    private static let glass = LinearGradient(colors: [Color(red: 0.19, green: 0.23, blue: 0.24), Color(red: 0.04, green: 0.06, blue: 0.065)], startPoint: .topLeading, endPoint: .bottom)
    /// الخط بين المحطات: يبدأ من أولاها ويقف عند آخرها
    private struct Line: View {
        var first = false, last = false
        var body: some View {
            VStack(spacing: 0) {
                Rectangle().fill(first ? .clear : Tram.teal.opacity(0.55))
                Rectangle().fill(last ? .clear : Tram.teal.opacity(0.55))
            }
            .frame(width: 2).frame(width: 42).padding(.leading, 16).accessibilityHidden(true)
        }
    }

    /// أول مرة تُربط، وبعدها نقول لك هل هي نفسها
    private func touch() async {
        busy = true
        defer { busy = false }
        switch await Chip.read(L("قرّب البطاقة من أعلى ظهر الهاتف")) {
        case .read(let c):
            haptic(.success)
            if let old = doc.pass?.chip { note = old == c ? L("نعم، هذه بطاقتك.") : L("هذه بطاقة أخرى."); return }
            if let o = vault.docs.first(where: { $0.id != doc.id && $0.pass?.chip == c }) { note = L("هذه الشريحة مربوطة ببطاقة «%@».", o.name); return }
            var d = doc
            // النوع لم يُختر بعد: يبقى فارغًا حتى تختاره
            if d.pass == nil { var t = Tram(); t.kind = ""; d.pass = t }
            d.ride.chip = c
            withAnimation(.smooth(duration: 0.3)) { _ = vault.put(d, pdf: nil, cover: nil) }
        case .cancelled: break
        case .failed(let why): haptic(.error); note = why
        }
    }

    /// لم تقل لنا أي بطاقة هي: منها نعرف متى تقرّبها
    private var ask: some View {
        Menu {
            ForEach(Tram.Plan.allCases) { k in
                Button(k.label) {
                    var d = doc
                    d.ride.plan = k
                    haptic(.success)
                    withAnimation(.smooth(duration: 0.35)) { _ = vault.put(d, pdf: nil, cover: nil) }
                }
            }
        } label: {
            HStack(spacing: 13) {
                node("questionmark")
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("أي بطاقة عندك؟")).fontWeight(.semibold).foregroundStyle(Color.primary)
                    Text(L("اختر نوعها فنقول لك متى تقرّبها من الجهاز")).font(.footnote).foregroundStyle(Color.secondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Color(.tertiaryLabel))
            }
            .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
            .background(alignment: .leading) { Line(last: true) }
        }
        .accessibilityIdentifier("ride-ask")
    }

    // MARK: متى تقرّبها

    private func rules(_ p: Tram.Plan) -> some View {
        let l: [(String, String, String)] = !p.twice ? [("bus.fill", L("الحافلة"), L("كلما صعدت")), ("tram.fill", L("القطار"), L("قبل أن تصعد"))]
            : [("bus.fill", L("بين المدن"), L("عند الصعود، ثم عند النزول"))] + (p.metered ? [("building.2.fill", L("داخل المدينة"), L("عند الصعود فقط")), ("tram.fill", L("القطار"), L("قبل الصعود، واكتب رمز محطة الوصول"))] : [])
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 13) {
                Color.clear.frame(width: 42, height: 1)
                Text(L("متى تقرّبها من الجهاز؟")).fontWeight(.semibold)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)
            .background(alignment: .leading) { Line() }
            ForEach(Array(l.enumerated()), id: \.offset) { i, r in
                HStack(spacing: 13) {
                    Circle().fill(Self.glass).frame(width: 13, height: 13).overlay { Circle().strokeBorder(ReaderLight.wait.tint, lineWidth: 1.6) }.frame(width: 42)
                    Image(systemName: r.0).foregroundStyle(.secondary).frame(width: 24)
                    Text(r.1).foregroundStyle(.secondary)
                    Spacer(minLength: 10)
                    Text(r.2).fontWeight(.medium).multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(alignment: .leading) { Line(last: i == l.count - 1) }
                .accessibilityElement(children: .combine)
            }
            if p.metered {
                Label(L("إذا نسيت النزول بين المدن حُسب عليك الطريق كله إلى آخر محطة."), systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain).accessibilityIdentifier("ride-rules")
    }
}

/// في شاشة الكتابة: الشبكة والنوع
struct TransitEditor: View {
    @Binding var pass: Tram
    var body: some View {
        Section {
            Picker(L("الشبكة"), selection: $pass.tyrol) { Text(L("جنوب تيرول")).tag(true); Text(L("شبكة أخرى")).tag(false) }.accessibilityIdentifier("ride-net")
            if pass.tyrol { Picker(L("نوع البطاقة"), selection: $pass.kind) { ForEach(Tram.Plan.allCases) { Text($0.label).tag($0.rawValue) } }.accessibilityIdentifier("ride-plan") }
        }
    }
}

/// كيف تُفتح بتقريبها: خمس خطوات في تطبيق الاختصارات، مرسومة كما تراها هناك
struct TransitGuide: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    meet.padding(.vertical, 6)
                    Text(L("تجهّزها مرة واحدة. بعدها تقرّب بطاقتك والشاشة مضاءة، فتنفتح خزنة عليها.")).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.bottom, 6)
                    step(1, L("في «الاختصارات» المس «الأتمتة»")) { tabs }
                    step(2, L("المس + واختر «NFC»")) { line("wave.3.right", "NFC", .blue) }
                    step(3, L("المس «مسح» وقرّب البطاقة، ثم سمّها كما تحب")) { chip(L("مسح")) }
                    step(4, L("اختر التشغيل الفوري، ثم «التالي»")) { chip(L("التالي")) }
                    step(5, L("ابحث عن «خزنة» واختر «افتح بطاقة المواصلات»")) { app }
                    Button { if let u = URL(string: "shortcuts://") { openURL(u) } } label: { Text(L("افتح الاختصارات")).font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                        .glassyMain().padding(.top, 6).accessibilityIdentifier("guide-open")
                    Button {
                        UIPasteboard.general.string = Tram.link
                        tap(.light)
                        withAnimation { copied = true }
                    } label: { Label(copied ? L("نُسخ الرابط") : L("لم تجدها؟ انسخ الرابط وضعه في «فتح عناوين الويب»"), systemImage: copied ? "checkmark" : "doc.on.doc").font(.footnote).multilineTextAlignment(.leading) }
                        .frame(minHeight: 44)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("افتحها بتقريبها")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
        .accessibilityIdentifier("ride-steps")
    }

    /// بطاقة تقترب من أعلى ظهر الهاتف وتبتعد
    private var meet: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: calm || Demo.still)) { t in
            let s = calm || Demo.still ? 1.4 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.2)
            let near = smooth(0, 0.8, s) * (1 - smooth(2.3, 3.0, s)), hit = smooth(0.7, 0.95, s) * (1 - smooth(2.0, 2.4, s))
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(LinearGradient(colors: [Color(white: 0.30), Color(white: 0.14)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1) }
                    .overlay(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.black.opacity(0.35)).frame(width: 46, height: 46)
                            .overlay { ZStack { lens.offset(x: -9, y: -9); lens.offset(x: -9, y: 10); lens.offset(x: 11, y: 0) } }.padding(9)
                    }
                    .frame(width: 112, height: 176).offset(y: 22)
                ForEach(0..<3, id: \.self) { i in
                    Circle().stroke(Color.accentColor, lineWidth: 2).frame(width: 60 + CGFloat(i) * 34 + 30 * hit).opacity(hit * (0.7 - Double(i) * 0.2)).offset(y: -44)
                }
                CardFace(doc: Doc(kind: .transit)).frame(width: 138, height: 138 / CardFace.ratio).shadow(color: .black.opacity(0.35), radius: 9, y: 6)
                    .rotationEffect(.degrees(-7 + 7 * near)).offset(x: 96 * (1 - near), y: -44 - 18 * (1 - near))
            }
            .frame(height: 226).frame(maxWidth: .infinity)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
    private var lens: some View { Circle().fill(.black).frame(width: 17, height: 17).overlay { Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1.5) } }

    private func step(_ n: Int, _ t: String, @ViewBuilder _ art: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(digits(n)).font(.subheadline.bold()).foregroundStyle(Color(.systemBackground)).frame(width: 26, height: 26).background(Color.accentColor, in: Circle())
                Text(t).fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            art().frame(maxWidth: .infinity).accessibilityHidden(true)
        }
        .padding(16).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
    private var tabs: some View {
        HStack(spacing: 0) {
            tab("square.stack.3d.up.fill", L("الاختصارات"), false)
            tab("clock.badge.checkmark.fill", L("الأتمتة"), true)
            tab("square.grid.2x2.fill", L("المعرض"), false)
        }
        .padding(.vertical, 8).background(Color(.tertiarySystemFill), in: Capsule())
    }
    private func tab(_ i: String, _ t: String, _ on: Bool) -> some View {
        VStack(spacing: 4) { Image(systemName: i).font(.system(size: 18)); Text(t).font(.caption2.weight(on ? .bold : .regular)).lineLimit(1).minimumScaleFactor(0.7) }
            .foregroundStyle(on ? Color.accentColor : .secondary).frame(maxWidth: .infinity).padding(.vertical, 5)
            .background { if on { Capsule().fill(Color.accentColor.opacity(0.16)).padding(.horizontal, 4) } }
    }
    private func line(_ i: String, _ t: String, _ c: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: i).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 32, height: 32).background(c, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(t).fontWeight(.medium)
            Spacer()
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 13).frame(height: 52).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
    private func chip(_ t: String) -> some View { Text(t).fontWeight(.semibold).foregroundStyle(.white).padding(.horizontal, 30).frame(height: 40).background(.blue, in: Capsule()) }
    private var app: some View {
        HStack(spacing: 12) {
            Image("Crest").resizable().scaledToFit().padding(4).frame(width: 34, height: 34).background(Ink.wine, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) { Text(L("افتح بطاقة المواصلات")).fontWeight(.medium); Text(L("خزنة")).font(.caption).foregroundStyle(.secondary) }
            Spacer()
        }
        .padding(.horizontal, 13).frame(height: 56).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
