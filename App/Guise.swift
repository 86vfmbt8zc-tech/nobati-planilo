import SwiftUI

/// شكل غلاف الوثيقة. لكل وثيقة شكلها ولونها ورمزها، لا تشاركها فيه غيرها
enum Guise: Int, CaseIterable, Identifiable {
    case seal, book, folder, badge, envelope, lab, page, official, photo
    var id: Int { rawValue }
    var name: String { [L("الأصلي"), L("المجلّد"), L("الملف"), L("الشارة"), L("الظرف"), L("المختبر"), L("من الوثيقة"), L("الرسمية"), L("الصورة")][rawValue] }
}

extension Doc {
    /// ما اخترته، وإلا ما يليق بنوعها. الجواز والبطاقات الرسمية والتذاكر تبقى بأغلفتها
    var outfit: Guise {
        if kind == .passport || drawn { return .seal }
        if let g = guise.flatMap({ Guise(rawValue: $0) }) { return g }
        if hasCover || nation != nil { return .seal }
        switch kind {
        case .other: return .folder
        case .certificate: return .official
        case .contract: return .envelope
        default: return .seal
        }
    }
    /// لها شكل تختاره
    var wears: Bool { kind != .passport && !drawn }
    var sign: String { mark ?? kind.icon }
    /// لونها: ما اخترته، ثم لون صفحتها، ثم لون الشكل نفسه
    func paint(_ g: Guise) -> [Double] {
        if let c = tint ?? hue { return c }
        switch g {
        case .seal: return tone
        case .book: return [0.43, 0.07, 0.10]
        case .folder: return [0.87, 0.66, 0.40]
        case .badge: return [0.80, 0.62, 0.30]
        case .envelope: return [0.12, 0.18, 0.25]
        case .lab: return [1, 0.54, 0.11]
        case .page: return [0.24, 0.34, 0.46]
        case .official: return [0.05, 0.29, 0.21]
        case .photo: return [0.16, 0.17, 0.19]
        }
    }
    /// يأخذ من المظهر ما بدّلته أنت وحده: ما رتّبه التطبيق في هذه الأثناء يبقى
    mutating func wear(_ o: Doc, since old: Doc) {
        if o.guise != old.guise { guise = o.guise }
        if o.tint != old.tint { tint = o.tint }
        if o.mark != old.mark { mark = o.mark }
        if o.line != old.line { line = o.line }
        if o.title != old.title { title = o.title; titled = o.titled }
    }
}

/// درجات من لون واحد: تُقرأ الكتابة عليه مهما كان
enum Shade {
    static func lum(_ c: [Double]) -> Double { 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2] }
    static func down(_ c: [Double], _ to: Double) -> [Double] { let l = lum(c); return l <= to ? c : c.map { $0 * to / l } }
    static func up(_ c: [Double], _ to: Double) -> [Double] { let l = lum(c); return l >= to ? c : c.map { $0 + (1 - $0) * (to - l) / (1 - l) } }
}
extension Color {
    init(_ c: [Double]) { self.init(red: c[0], green: c[1], blue: c[2]) }
}

/// من صفر إلى واحد بين a وb، بلا بداية أو نهاية حادة
func smooth(_ a: Double, _ b: Double, _ p: Double) -> Double { let t = min(1, max(0, (p - a) / (b - a))); return t * t * (3 - 2 * t) }

/// غلاف بشكل اخترته. كله مرسوم على مقاس واحد ثم يُكبَّر، فيبقى كما هو على كل هاتف
struct GuiseFace: View {
    static let W: CGFloat = 361, H = 361 / CardFace.ratio
    let doc: Doc
    let guise: Guise
    var twin = false
    /// كم انفتح: للظرف وللصفحة، فأجزاؤهما تتحرك وحدها
    var open = 0.0
    var goal: CGFloat = 1       // عرض الصفحة المفتوحة، بالنسبة إلى عرض البطاقة
    @Environment(\.layoutDirection) private var side
    private var W: CGFloat { Self.W }
    private var H: CGFloat { Self.H }
    private var rtl: Bool { side == .rightToLeft }

    static let gold = LinearGradient(stops: [.init(color: Color(red: 0.965, green: 0.886, blue: 0.682), location: 0), .init(color: Color(red: 0.81, green: 0.635, blue: 0.33), location: 0.45),
                                             .init(color: Color(red: 0.953, green: 0.859, blue: 0.627), location: 0.62), .init(color: Color(red: 0.70, green: 0.52, blue: 0.23), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)
    private let cream = Color(red: 0.965, green: 0.945, blue: 0.894), amber = Color(red: 1, green: 0.80, blue: 0.45), coal = [0.067, 0.071, 0.078]

    var body: some View {
        GeometryReader { g in
            Group {
                switch guise {
                case .seal: EmptyView()
                case .book: book
                case .folder: folder
                case .badge: badge
                case .envelope: envelope
                case .lab: lab
                case .page: leaf
                case .official: official
                case .photo: photo
                }
            }
            .frame(width: W, height: H)
            .scaleEffect(g.size.width / W)
            .frame(width: g.size.width, height: g.size.height)
        }
        .dynamicTypeSize(.large)
    }

    // MARK: ما يُكتب على كل غلاف

    private var warn: Bool { doc.validity?.warn == true }
    private var year: String { digits(Calendar(identifier: .gregorian).component(.year, from: doc.dated ?? doc.added)) }
    /// السطر الأخير: الصلاحية إن كانت لها، وإلا تاريخها
    private var when: String { doc.validity?.text ?? dateText(doc.dated ?? doc.added) }
    private var facts: [(String, String)] {
        var l: [(String, String)] = []
        if !doc.holder.isEmpty { l.append((L("الاسم"), doc.holder)) }
        if !doc.number.isEmpty { l.append((L("الرقم"), ltr(digits(doc.number)))) }
        if let s = doc.line, !s.isEmpty { l.append((L(doc.lineName), s)) }
        if l.count < 3, doc.kind != .other { l.append((L("النوع"), doc.kind.name)) }
        if l.count < 3 { l.append((L("الصفحات"), digits(max(1, doc.pages)))) }
        return Array(l.prefix(3))
    }
    /// أرقام كبيرة: آخر ما في رقمها، وإلا سنتها
    private var serial: (String, String) {
        let n = doc.number.split { !$0.isNumber }.map(String.init).filter { $0.count >= 3 }.last.map { String($0.suffix(6)) }
        return n.map { (L("الرقم"), digits($0)) } ?? (L("السنة"), year)
    }
    private func name(_ size: CGFloat, _ s: some ShapeStyle) -> some View {
        VStack(alignment: .leading, spacing: -2) {
            Text(doc.name).font(.kufi(size)).lineLimit(1).minimumScaleFactor(0.55)
            if twin { Text(doc.holder).font(.system(size: 11, weight: .semibold)).lineLimit(1).opacity(0.85) }
        }
        .foregroundStyle(s)
    }
    private func symbol(_ size: CGFloat, _ weight: Font.Weight = .medium) -> some View { Image(systemName: doc.sign).font(.system(size: size, weight: weight)) }
    @ViewBuilder private var bell: some View { if warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 15)).foregroundStyle(amber) } }
    @ViewBuilder private var lock: some View { if doc.sensitive { Image(systemName: "lock.fill").font(.system(size: 11)) } }
    /// مكان نقطة من الرسم: مرسوم للعربية، ويُعكس لغيرها
    private func x(_ v: CGFloat) -> CGFloat { rtl ? v : W - v }

    // MARK: المجلّد: جلد ونقش ذهبي، وكعبه على اليمين كالكتاب العربي

    private var book: some View {
        ZStack {
            ZStack {
                Color(Shade.down(doc.paint(.book), 0.15))
                Image("Cards/leather").resizable()
                LinearGradient(colors: [.white.opacity(0.10), .clear, .black.opacity(0.18)], startPoint: .top, endPoint: .bottom)
                Rectangle().fill(.black.opacity(0.24)).frame(width: 22, height: H).position(x: x(W - 11), y: H / 2)
                Rectangle().fill(.black.opacity(0.36)).frame(width: 1.6, height: H).position(x: x(W - 23.2), y: H / 2)
                Rectangle().fill(.white.opacity(0.15)).frame(width: 1, height: H).position(x: x(W - 21.6), y: H / 2)
                Image("Cards/gilt").resizable().scaleEffect(x: rtl ? -1 : 1)
                symbol(26).foregroundStyle(Self.gold).shadow(color: .black.opacity(0.55), radius: 0.4, x: 0.5, y: 0.9).position(x: x(169.5), y: 141 / 228 * H)
            }
            .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 10) {
                name(25, Self.gold)
                Spacer(minLength: 6)
                bell
                Text(year).font(.system(size: 13, weight: .semibold)).foregroundStyle(Self.gold)
            }
            .shadow(color: .black.opacity(0.5), radius: 0.4, x: 0.5, y: 0.8)
            .padding(.leading, 38).padding(.trailing, 17)
            .frame(height: 62).frame(maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: الرسمية: ورق أمان بخطوط متداخلة، وشريط باسمها، وشعار وزارة البرمجة والتعريب، وخاناتها

    /// من أصدرها، وصاحبها، ورقمها، وتاريخها
    private var entries: [(String, String)] {
        var l: [(String, String)] = []
        if let s = doc.line, !s.isEmpty { l.append((L(doc.lineName), s)) }
        if !doc.holder.isEmpty { l.append((L("الاسم"), doc.holder)) }
        if !doc.number.isEmpty { l.append((L("الرقم"), ltr(digits(doc.number)))) }
        if let v = doc.validity { l.append((L("الصلاحية"), v.text.replacingOccurrences(of: L("الصلاحية"), with: "").split(separator: " ").joined(separator: " "))) }
        else { l.append((L("التاريخ"), dateText(doc.dated ?? doc.added))) }
        return l
    }
    private var official: some View {
        let c = doc.paint(.official), ink = Color(Shade.down(c, 0.075))
        return ZStack {
            LinearGradient(colors: [Color(Shade.up(c, 0.90)), Color(red: 0.87, green: 0.91, blue: 0.945), Color(Shade.up(c, 0.88))], startPoint: .topLeading, endPoint: .bottomTrailing)
            ZStack {
                Image("Cards/rose").resizable().foregroundStyle(Color(Shade.down(c, 0.22)).opacity(0.30)).scaleEffect(1.25).offset(x: -43, y: 14)
                Image("Cards/rose").resizable().foregroundStyle(Color(red: 0.16, green: 0.30, blue: 0.60).opacity(0.20)).scaleEffect(1.5).offset(x: 65, y: -9)
            }
            .scaleEffect(x: rtl ? 1 : -1)
            VStack(spacing: 0) {
                band(Shade.down(c, 0.13))
                Rectangle().fill(Self.gold).frame(height: 3)
                HStack(alignment: .center, spacing: 12) {
                    boxes(entries, ink).frame(maxWidth: .infinity)
                    Image("Ministry").resizable().scaledToFit().frame(width: 92).shadow(color: .black.opacity(0.35), radius: 0.8, y: 1)
                }
                .padding(.horizontal, 17)
                .frame(maxHeight: .infinity)
                // حروف دقيقة كالتي تُطبع في أسفل الوثائق
                Text(String(repeating: L("خزنة") + " · " + L("نسخة رقمية") + " · ", count: 14)).font(.system(size: 5.2, weight: .medium)).tracking(0.9).lineLimit(1).fixedSize()
                    .frame(width: W - 28, alignment: .leading).clipped().opacity(0.7).padding(.bottom, 6)
            }
            .foregroundStyle(ink)
        }
    }
    private func band(_ deep: [Double]) -> some View {
        HStack(spacing: 10) {
            name(22, cream)
            Spacer(minLength: 6)
            bell
            Text(year).font(.system(size: 13, weight: .semibold)).foregroundStyle(cream.opacity(0.9))
        }
        .padding(.horizontal, 17).frame(height: 46)
        .background(LinearGradient(colors: [Color(deep), Color(Shade.up(deep, Shade.lum(deep) + 0.05)), Color(deep)], startPoint: .leading, endPoint: .trailing))
    }
    private func boxes(_ l: [(String, String)], _ ink: Color) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, f in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(f.0).font(.system(size: 9.5)).opacity(0.72).frame(width: 40, alignment: .leading).lineLimit(1).minimumScaleFactor(0.6)
                    Text(f.1).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.55)
                    Spacer(minLength: 0)
                    if i == l.count - 1 { lock }
                }
                .frame(height: 27)
                .overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.27)).frame(height: 0.7) }
            }
        }
    }

    // MARK: الصورة: الوثيقة نفسها غلافها. المقفلة مموّهة، وحين تُفتح تتضح وتكبر إلى مكانها

    private var photo: some View {
        let clear = smooth(0, 0.45, open)
        return ZStack(alignment: .top) {
            PagePeek(doc: doc, blur: doc.sensitive ? 3.2 * (1 - clear) : 0, fill: true, open: smooth(0.10, 0.86, open), goal: goal)
            ZStack {
                LinearGradient(stops: [.init(color: .black.opacity(0.72), location: 0), .init(color: .black.opacity(0.26), location: 0.36), .init(color: .black.opacity(0.14), location: 0.6), .init(color: .black.opacity(0.78), location: 1)], startPoint: .top, endPoint: .bottom)
                HStack(spacing: 10) { name(24, Color.white); Spacer(minLength: 6); bell; Text(year).font(.system(size: 13, weight: .semibold)) }
                    .padding(.horizontal, 17).frame(height: 62).frame(maxHeight: .infinity, alignment: .top)
                HStack(spacing: 6) { Text(doc.holder.isEmpty ? when : doc.holder).font(.system(size: 13, weight: .semibold)).lineLimit(1); Spacer(minLength: 8); lock }
                    .padding(.horizontal, 18).padding(.bottom, 12).frame(maxHeight: .infinity, alignment: .bottom)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.5), radius: 1.5, y: 1)
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .opacity(1 - clear)
        }
        .opacity(1 - smooth(0.88, 1, open))
    }

    // MARK: الملف: ورق مقوّى، ولسان عليه الاسم، وأوراق تطل من خلفه

    private var tab: CGFloat { doc.name.count > 15 ? 84 : 148 }
    /// ظهر الملف، ثم الورقة، ثم وجهه. حين يُفتح ينفرج وجهه وترتفع الورقة من بينهما، ثم ينزل الملف وتأخذ مكانها.
    /// الورقة التي تطل منه هي صفحتك نفسها
    private var folder: some View {
        let c = Shade.up(Shade.down(doc.paint(.folder), 0.62), 0.16), light = Shade.lum(c) > 0.32
        let ink = light ? Color(Shade.down(c, 0.10)) : cream, red = light ? Color(red: 0.36, green: 0.07, blue: 0.03) : cream.opacity(0.85)
        let rise = smooth(0, 0.46, open), grow = smooth(0.34, 0.94, open), drop = smooth(0.24, 0.80, open) * H * 1.42
        return ZStack {
            back(c).offset(y: drop).opacity(1 - smooth(0.68, 0.94, open))
            slip(rise, grow, drop)
            // وجهه، ينفرج إليك من أعلاه
            ZStack {
                panel(c, red, rise)
                label(ink, red)
            }
            .rotation3DEffect(.degrees(-20 * sin(min(1, open / 0.72) * .pi)), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.55)
            .offset(y: drop).opacity(1 - smooth(0.68, 0.94, open))
        }
    }
    private func back(_ c: [Double]) -> some View {
        ZStack {
            UnevenRoundedRectangle(topLeadingRadius: 9, bottomLeadingRadius: CardFace.corner, bottomTrailingRadius: CardFace.corner, topTrailingRadius: 12, style: .continuous)
                .fill(Color(Shade.down(c, Shade.lum(c) * 0.52))).frame(width: W - 6, height: H - 17).position(x: W / 2, y: (H + 17) / 2)
            Rectangle().fill(Color(red: 0.85, green: 0.83, blue: 0.79)).frame(width: 300, height: 176).rotationEffect(.degrees(-0.7)).position(x: 164, y: 116).shadow(color: .black.opacity(0.4), radius: 1.1, y: 1)
        }
        .frame(width: W, height: H)
        .scaleEffect(x: rtl ? 1 : -1)
        .environment(\.layoutDirection, .leftToRight)
    }
    /// الورقة. تُقص عند قاع الملف ما دام أمامها
    private func slip(_ rise: Double, _ grow: Double, _ drop: Double) -> some View {
        let wide = 306 + (W * goal - 306) * grow, high = (33 - 92 * rise) * (1 - smooth(0.46, 1, open)), lean: Double = rtl ? 0.6 : -0.6, side: CGFloat = rtl ? -13 : 13
        return GeometryReader { _ in
            PagePeek(doc: doc, blur: doc.sensitive ? 1.9 * (1 - smooth(0.10, 0.42, open)) : 0, blank: 1 - smooth(0.05, 0.17, open), wide: wide)
                .rotationEffect(.degrees(lean * (1 - rise)), anchor: .top)
                .shadow(color: .black.opacity(0.42 * (1 - grow)), radius: 2.2, y: 1)
                .frame(width: W, alignment: .top)
                .offset(x: side * (1 - grow), y: high)
        }
        .frame(width: W, height: H)
        .mask { Rectangle().frame(width: W + 80, height: H + 700).position(x: W / 2, y: (H - 700) / 2 - 6 + drop) }
        .environment(\.layoutDirection, .leftToRight)
        .opacity(1 - smooth(0.90, 1, open))
    }
    private func panel(_ c: [Double], _ red: Color, _ rise: Double) -> some View {
        ZStack {
            FolderShape(tab: tab).fill(Color(c)).shadow(color: .black.opacity(0.45), radius: 3 + 5 * rise, y: 2 - 5 * rise)
            Image("Cards/paper").resizable().clipShape(FolderShape(tab: tab))
            FolderShape(tab: tab).stroke(.white.opacity(0.28), lineWidth: 1.2)
            Rectangle().fill(.black.opacity(0.13)).frame(height: 1).position(x: W / 2, y: 196.5)
            Rectangle().fill(.white.opacity(0.16)).frame(height: 1).position(x: W / 2, y: 197.5)
            // الختم كتابة، فلا يُعكس مع الرسم
            stamp(red).scaleEffect(x: rtl ? 1 : -1).position(x: 76, y: 128)
        }
        .frame(width: W, height: H)
        .scaleEffect(x: rtl ? 1 : -1)
        .environment(\.layoutDirection, .leftToRight)
    }
    @ViewBuilder private func label(_ ink: Color, _ red: Color) -> some View {
        HStack(spacing: 8) {
            name(24, ink)
            Spacer(minLength: 4)
            if warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 14)).foregroundStyle(red) }
            symbol(16, .semibold).foregroundStyle(ink)
        }
        .padding(.leading, 17)
        .frame(width: W - tab - 14, height: 44)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.top, 11)
        VStack(spacing: 0) {
            ForEach(Array(facts.enumerated()), id: \.offset) { _, f in
                HStack(spacing: 8) {
                    Text(f.0).font(.system(size: 10.5)).foregroundStyle(Color(red: 0.50, green: 0.39, blue: 0.29)).frame(width: 38, alignment: .leading).lineLimit(1).minimumScaleFactor(0.6)
                    Text(f.1).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(red: 0.14, green: 0.10, blue: 0.07)).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                }
                .frame(height: 26)
                .overlay(alignment: .bottom) { Rectangle().fill(Color(red: 0.79, green: 0.73, blue: 0.64)).frame(height: 0.8) }
            }
        }
        .padding(.horizontal, 10).padding(.top, 5).padding(.bottom, 9)
        .frame(width: 196)
        .background { RoundedRectangle(cornerRadius: 2).fill(Color(red: 0.965, green: 0.945, blue: 0.894)).shadow(color: .black.opacity(0.35), radius: 1.1, y: 1) }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.leading, 18).padding(.top, 78)
        HStack(spacing: 6) { Text(when).font(.system(size: 12, weight: .medium)); Spacer(); lock }
            .foregroundStyle(ink).padding(.horizontal, 18).padding(.bottom, 9).frame(maxHeight: .infinity, alignment: .bottom)
    }
    /// مائل وباهت كأنه خُتم باليد
    private func stamp(_ c: Color) -> some View {
        Text(doc.sensitive ? L("سرّي") : L("نسخة")).font(.system(size: 24, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5)
            .foregroundStyle(c)
            .frame(width: 78, height: 32)
            .overlay { RoundedRectangle(cornerRadius: 2).stroke(c, lineWidth: 1).padding(-2) }
            .padding(7)
            .overlay { RoundedRectangle(cornerRadius: 5).stroke(c, lineWidth: 3) }
            .mask { Image("Cards/worn").resizable().frame(width: W, height: H).offset(x: 40, y: 20) }
            .rotationEffect(.degrees(-13))
            .scaleEffect(x: rtl ? 1 : -1)
    }

    // MARK: الشارة: مثل بطاقة الدخول، ورمزها يُقرأ فعلًا

    private var badge: some View {
        let c = doc.paint(.badge), dark = Color(Shade.down(c, 0.045).enumerated().map { ($1 + coal[$0]) / 2 }), on = Shade.lum(c) > 0.36 ? Color(coal) : cream
        let text = Color(coal), dim = Color(red: 0.43, green: 0.41, blue: 0.38)
        func pair(_ a: String, _ b: String, _ size: CGFloat) -> some View {
            VStack(alignment: .leading, spacing: 1) { Text(a).font(.system(size: 10.5)).foregroundStyle(dim); Text(b).font(.system(size: size, weight: .semibold)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.6) }
        }
        let f = facts
        return ZStack(alignment: .top) {
            cream
            Canvas { g, _ in
                for i in 0..<22 {
                    let y = 74 + CGFloat(i) * 7.4
                    var p = Path(); p.move(to: CGPoint(x: 0, y: y))
                    for k in 0..<13 { let a = CGFloat(k) * 30; p.addQuadCurve(to: CGPoint(x: a + 30, y: y), control: CGPoint(x: a + 15, y: y + (k % 2 == 0 ? -6 : 6))) }
                    g.stroke(p, with: .color(Color(c).opacity(0.17)), lineWidth: 0.8)
                }
            }
            VStack(spacing: 0) { dark.frame(height: 62); Color(c).frame(height: 5) }
            Capsule().fill(.black).overlay { Capsule().stroke(.white.opacity(0.34), lineWidth: 1) }.frame(width: 60, height: 14).padding(.top, 12)
            HStack(alignment: .center, spacing: 8) {
                name(23, .white).padding(.top, 14)
                Spacer(minLength: 66)
                bell
                symbol(13, .semibold).foregroundStyle(on).frame(width: 27, height: 27).background(Color(c), in: Circle())
            }
            .padding(.horizontal, 17).frame(height: 62)
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 9) {
                    pair(f[0].0, f[0].1, 18)
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(Array(f.dropFirst().reversed().enumerated()), id: \.offset) { _, x in pair(x.0, x.1, 14).frame(maxWidth: .infinity, alignment: .leading) }
                    }
                    if let b = Bars.of(doc) { Image(uiImage: b).resizable().interpolation(.none).frame(height: 25).blendMode(.multiply) }
                    else { HStack(spacing: 6) { Text(when); lock }.font(.system(size: 12.5, weight: .medium)).foregroundStyle(dim).padding(.top, 4) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 7) {
                    symbol(43).foregroundStyle(on).frame(width: 84, height: 100).background(Color(c), in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).stroke(text, lineWidth: 1.5) }
                    Text(doc.kind.name).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.6).frame(width: 84)
                }
            }
            .padding(.horizontal, 18).padding(.top, 81)
        }
    }

    // MARK: الظرف: ينكسر شمعه، ثم يرتفع لسانه، ثم تخرج الورقة

    private var envelope: some View {
        let base = Shade.up(Shade.down(doc.paint(.envelope), 0.17), 0.09), flap = Shade.up(base, Shade.lum(base) + 0.10)
        let gone = smooth(0.52, 0.95, open), up = smooth(0.16, 0.60, open) * 180, crack = smooth(0, 0.26, open)
        return ZStack {
            ZStack {
                Color(base)
                Pocket().fill(Color(Shade.up(base, Shade.lum(base) + 0.035)))
                Pocket().stroke(.black.opacity(0.35), lineWidth: 1)
                Image("Cards/paper").resizable()
                HStack(spacing: 6) {
                    Text(doc.holder.isEmpty ? doc.kind.name : doc.holder).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(when).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(warn ? amber : cream.opacity(0.85))
                    lock
                }
                .foregroundStyle(cream).padding(.horizontal, 18).padding(.bottom, 11).frame(maxHeight: .infinity, alignment: .bottom)
            }
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .offset(y: gone * H * 0.9).opacity(1 - smooth(0.66, 0.96, open))
            ZStack {
                ZStack {
                    FlapShape().fill(Color(flap)).shadow(color: .black.opacity(0.45), radius: 3, y: 2)
                    Image("Cards/paper").resizable().clipShape(FlapShape())
                    FlapShape(rim: true).stroke(Self.gold.opacity(0.8), lineWidth: 1)
                    HStack(spacing: 10) {
                        name(24.5, Self.gold)
                        Spacer(minLength: 6)
                        bell
                        Text(doc.line ?? "").font(.system(size: 11.5)).foregroundStyle(cream.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 17).frame(height: 60).frame(maxHeight: .infinity, alignment: .top)
                }
                .opacity(up < 90 ? 1 : 0)
                FlapShape().fill(Color(Shade.up(base, 0.42))).opacity(up < 90 ? 0 : 1)
            }
            .clipShape(TopRound())
            .rotation3DEffect(.degrees(up), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
            .opacity(1 - smooth(0.58, 0.86, open))
            ZStack {
                wax.mask(alignment: .leading) { Crack(left: true).frame(width: 90, height: 90) }.rotationEffect(.degrees(-22 * crack), anchor: .bottom).offset(x: -17 * crack, y: 9 * crack)
                wax.mask(alignment: .leading) { Crack(left: false).frame(width: 90, height: 90) }.rotationEffect(.degrees(22 * crack), anchor: .bottom).offset(x: 17 * crack, y: 9 * crack)
            }
            .environment(\.layoutDirection, .leftToRight)
            .opacity(1 - smooth(0.24, 0.44, open))
            .position(x: W / 2, y: 142)
        }
    }
    private var wax: some View {
        ZStack {
            Image("Cards/wax").resizable()
            symbol(20, .semibold).foregroundStyle(Color(red: 0.35, green: 0.02, blue: 0.04)).offset(x: 0.6, y: 1)
            symbol(20, .semibold).foregroundStyle(Color(red: 0.91, green: 0.35, blue: 0.36))
        }
        .frame(width: 90, height: 90)
    }

    // MARK: المختبر: رقم كبير ودائرة وشريط تحذير

    private var lab: some View {
        let hot = Color(Shade.up(doc.paint(.lab), 0.42)), s = serial, dim = Color(red: 0.62, green: 0.64, blue: 0.66)
        return ZStack {
            Color(red: 0.086, green: 0.094, blue: 0.102)
            Image("Cards/paper").resizable().opacity(0.9)
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    name(25, hot)
                    Spacer(minLength: 6)
                    bell
                    Text(doc.line ?? doc.kind.name).font(.system(size: 11.5)).foregroundStyle(Color(red: 0.79, green: 0.80, blue: 0.82)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 17).frame(height: 58)
                Rectangle().fill(.white.opacity(0.14)).frame(height: 1)
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(s.0).font(.system(size: 11)).foregroundStyle(dim)
                        Text(ltr(s.1)).font(.system(size: 56, weight: .heavy)).monospacedDigit().foregroundStyle(cream).lineLimit(1).minimumScaleFactor(0.4).mask { Image("Cards/worn").resizable() }.frame(height: 58)
                        Text(when).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(warn ? amber : cream).lineLimit(1)
                        HStack(spacing: 5) { Text(doc.holder.isEmpty ? doc.kind.name : doc.holder).lineLimit(1); lock }.font(.system(size: 12)).foregroundStyle(dim).padding(.top, 3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ZStack { Circle().stroke(hot, lineWidth: 8).padding(4); symbol(50, .semibold).foregroundStyle(hot) }
                        .frame(width: 122, height: 122).mask { Image("Cards/worn").resizable().frame(width: W, height: H) }
                }
                .padding(.leading, 18).padding(.trailing, 20)
                .frame(maxHeight: .infinity)
                Rectangle().fill(hot).frame(height: 2)
                Hazard(color: hot).frame(height: 19)
            }
        }
    }

    // MARK: من الوثيقة: لونها، وصفحتها نفسها تطل من البطاقة ثم تكبر

    private var leaf: some View {
        let c = Shade.up(doc.paint(.page), 0.10), light = Shade.lum(c) > 0.36, ink = light ? Color(Shade.down(c, 0.055)) : cream
        let p = smooth(0, 0.82, open), w = 196 + (W * goal - 196) * p
        return ZStack {
            ZStack {
                Color(c)
                RadialGradient(colors: [.white.opacity(0.26), .clear], center: UnitPoint(x: rtl ? 0.8 : 0.2, y: 0.1), startRadius: 0, endRadius: W * 0.9)
                HStack(spacing: 10) { name(26, ink); Spacer(minLength: 6); if warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 15)).foregroundStyle(light ? ink : amber) }; symbol(20, .semibold).foregroundStyle(ink) }
                    .padding(.horizontal, 17).frame(height: 62).frame(maxHeight: .infinity, alignment: .top)
                VStack(alignment: .leading, spacing: 3) {
                    if let l = doc.line, !l.isEmpty { Text(l).font(.system(size: 14, weight: .bold)).lineLimit(2) }
                    Text(doc.kind.name).font(.system(size: 12.5))
                    Spacer(minLength: 0)
                    Text(doc.holder).font(.system(size: 12.5, weight: .semibold)).lineLimit(2)
                    HStack(spacing: 5) { Text(when).font(.system(size: 12.5)).lineLimit(2); lock }
                }
                .minimumScaleFactor(0.75)
                .foregroundStyle(ink)
                .frame(width: 116, alignment: .leading)
                .padding(.leading, 17).padding(.top, 84).padding(.bottom, 15)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .opacity(1 - smooth(0.2, 0.62, open))
            GeometryReader { _ in
                // المكان محسوب من زاوية الصفحة العليا، فتكبر وترتفع معًا
                PagePeek(doc: doc, blur: doc.sensitive ? 1.7 * (1 - smooth(0, 0.35, open)) : 0)
                    .frame(width: w)
                    .rotationEffect(.degrees((rtl ? -5 : 5) * (1 - p)), anchor: .top)
                    .shadow(color: .black.opacity(0.42 * (1 - p)), radius: 3, y: 2)
                    .frame(width: W, alignment: .top)
                    .offset(x: (x(16 + 98) - W / 2) * (1 - p), y: 76 * (1 - p))
            }
            .environment(\.layoutDirection, .leftToRight)
            .opacity(1 - smooth(0.86, 1, open))
        }
    }
}

// MARK: أشكال وقطع. كلها بإحداثيات ثابتة لا يعكسها اتجاه الكتابة

/// ملف بلسان عند اليمين
private struct FolderShape: Shape {
    static var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    var tab: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 58))
        p.addQuadCurve(to: CGPoint(x: 8, y: 50), control: CGPoint(x: 0, y: 50))
        p.addLine(to: CGPoint(x: tab - 30, y: 50))
        p.addCurve(to: CGPoint(x: tab, y: 8), control1: CGPoint(x: tab - 16, y: 50), control2: CGPoint(x: tab - 16, y: 8))
        p.addLine(to: CGPoint(x: r.width - 10, y: 8))
        p.addQuadCurve(to: CGPoint(x: r.width, y: 18), control: CGPoint(x: r.width, y: 8))
        p.addLine(to: CGPoint(x: r.width, y: r.height))
        p.addLine(to: CGPoint(x: 0, y: r.height))
        p.closeSubpath()
        return p
    }
}
/// لسان الظرف. rim: الخط الذهبي داخل حافته
private struct FlapShape: Shape {
    var rim = false
    func path(in r: CGRect) -> Path {
        let w = r.width, d: CGFloat = rim ? 6 : 0
        var p = Path()
        if !rim { p.move(to: .zero); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: 60)) } else { p.move(to: CGPoint(x: w, y: 60 - d)) }
        p.addLine(to: CGPoint(x: w * 0.56, y: 140 - d))
        p.addQuadCurve(to: CGPoint(x: w * 0.44, y: 140 - d), control: CGPoint(x: w / 2, y: 156 - d))
        p.addLine(to: CGPoint(x: 0, y: 60 - d))
        if !rim { p.closeSubpath() }
        return p
    }
}
/// طيّة الظرف السفلى
private struct Pocket: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.height))
        p.addLine(to: CGPoint(x: r.width * 0.42, y: 118))
        p.addQuadCurve(to: CGPoint(x: r.width * 0.58, y: 118), control: CGPoint(x: r.width / 2, y: 98))
        p.addLine(to: CGPoint(x: r.width, y: r.height))
        return p
    }
}
/// زاويتا البطاقة العليان للسان وهو يدور
private struct TopRound: Shape {
    func path(in r: CGRect) -> Path { Path(roundedRect: CGRect(x: -0.5, y: 0, width: r.width + 1, height: r.height + 40), cornerRadius: CardFace.corner, style: .continuous) }
}
/// نصف الشمع: خط انكسار متعرّج
private struct Crack: Shape {
    static var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    let left: Bool
    func path(in r: CGRect) -> Path {
        let c = r.midX, k: [CGFloat] = [2, -5, 4, -3, 6, -4, 1], far: CGFloat = left ? r.minX : r.maxX
        var p = Path()
        p.move(to: CGPoint(x: far, y: r.minY))
        for (i, d) in k.enumerated() { p.addLine(to: CGPoint(x: c + d, y: r.minY + r.height * CGFloat(i) / CGFloat(k.count - 1))) }
        p.addLine(to: CGPoint(x: far, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
private struct Hazard: View {
    let color: Color
    var body: some View {
        Canvas { g, s in
            g.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(red: 0.047, green: 0.051, blue: 0.055)))
            for i in -1..<Int(s.width / 34) + 2 {
                let x = CGFloat(i) * 34
                var p = Path()
                p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x + 17, y: 0)); p.addLine(to: CGPoint(x: x - 3, y: s.height)); p.addLine(to: CGPoint(x: x - 20, y: s.height)); p.closeSubpath()
                g.fill(p, with: .color(color))
            }
        }
    }
}

/// رمز خطوط من رقمها، يقرأه أي ماسح. يُصنع مرة واحدة
@MainActor private enum Bars {
    private static var kept: [String: UIImage] = [:]
    static func of(_ d: Doc) -> UIImage? {
        guard d.number.count < 22, let c = CodeArt.bars(d) else { return nil }
        if let k = kept[d.number] { return k }
        let im = CodeArt.image(c)
        kept[d.number] = im
        return im
    }
}

/// أول صفحة من الوثيقة مصغّرة. المقفلة تظهر مموّهة: شكلها يُعرف وكلماتها لا تُقرأ
struct PagePeek: View {
    let doc: Doc
    var blur: CGFloat = 0
    var blank = 0.0         // ورقة بسطور فقط، قبل أن تُرى الكتابة
    var fill = false        // تملأ البطاقة كلها
    var open = 0.0          // وهي تملؤها: كم كبرت إلى مكان الصفحة المفتوحة
    var goal: CGFloat = 1
    var wide: CGFloat?      // عرضها، وارتفاعها يتبعه. فارغ: ما يتسع له مكانها
    @State private var page: UIImage?
    private static var kept: [String: UIImage] = [:]
    private var key: String { doc.id.uuidString + "\(Vault.shared.edits[doc.id] ?? 0)" }
    var body: some View {
        let im = page ?? Self.kept[key]
        Group { if fill { cover(im) } else { thumb(im) } }
        .task(id: key) {
            if let k = Self.kept[key] { page = k; return }
            let u = Vault.shared.url(doc)
            guard let im = await Task.detached(priority: .utility, operation: { Paper.images(u, limit: 1, side: 900).first }).value else { return }
            if Self.kept.count > 12 { Self.kept = [:] }
            Self.kept[key] = im
            page = im
        }
    }
    /// تملأ البطاقة من صفحتها، ثم تكبر إلى مكان الصفحة المفتوحة وهي في وسطها
    private func cover(_ im: UIImage?) -> some View {
        GeometryReader { g in
            let r = im.map { $0.size.width / max(1, $0.size.height) } ?? 0.707
            let from = max(g.size.width, g.size.height * r) * (blur > 0 ? 1.04 : 1), w = from + (g.size.width * goal - from) * open, tall = w / r
            ZStack {
                Color(white: 0.9)
                if let im { Image(uiImage: im).resizable().frame(width: w, height: tall).blur(radius: blur) }
            }
            .frame(width: g.size.width * (1 + (goal - 1) * open), height: g.size.height + (tall - g.size.height) * open, alignment: r < 1 ? .top : .center)
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .frame(width: g.size.width, alignment: .top)
        }
    }
    private func thumb(_ im: UIImage?) -> some View {
        let r = im.map { $0.size.width / max(1, $0.size.height) } ?? 0.707
        return ZStack(alignment: .top) {
            Color.white
            if let im, blank < 1 { Image(uiImage: im).resizable().blur(radius: blur).opacity(1 - blank) }
            if im == nil || blank > 0 {
                VStack(alignment: .leading, spacing: 5) { ForEach(0..<14, id: \.self) { i in Rectangle().fill(.black.opacity(0.42)).frame(width: 64 - CGFloat((i * 13) % 39), height: 1.3) } }.padding(.leading, 11).padding(.top, 5).frame(maxWidth: .infinity, alignment: .leading).opacity(im == nil ? 1 : blank)
            }
        }
        .aspectRatio(r, contentMode: .fit)
        .frame(width: wide, height: wide.map { $0 / r })
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

// MARK: الفتح

/// كل شكل ينفتح بطريقته، ويتبع إصبعك من أول السحب إلى آخره. الزاوية نفسها التي ينقلب بها غلاف الجواز، من صفر إلى ١٨٠
struct Unseal<Back: View>: View, Animatable {
    var angle: Double
    let doc: Doc
    var twin = false
    var goal: CGFloat = 1
    @ViewBuilder var back: Back
    @Environment(\.layoutDirection) private var side
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let p = min(1, max(0, angle / 180))
        GeometryReader { g in
            let h = g.size.height, w = g.size.width
            switch doc.outfit {
            case .envelope, .page, .folder, .photo:
                if p < 0.001 { face } else { GuiseFace(doc: doc, guise: doc.outfit, twin: twin, open: p, goal: goal) }
            case .book:
                // الغلاف يدور حول كعبه
                ZStack {
                    face.opacity(angle < 90 ? 1 : 0)
                    back.scaleEffect(x: -1).opacity(angle < 90 ? 0.001 : 1)
                }
                .overlay { RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous).fill(.black.opacity(0.30 * sin(p * .pi))).allowsHitTesting(false) }
                // النظام يعكس الدوران مع اتجاه الكتابة: كعب الكتاب العربي على اليمين
                .rotation3DEffect(.degrees(-angle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
                .opacity(1 - smooth(0.60, 0.95, p))
            case .badge:
                // تُرفع من شقها وهي تتأرجح
                face.rotationEffect(.degrees(9 * sin(p * 3 * .pi) * (1 - p)), anchor: .top).offset(y: -smooth(0, 1.05, p) * h * 1.25).opacity(1 - smooth(0.60, 0.94, p))
            case .lab:
                // بابان ينزلقان
                let d = smooth(0.02, 0.95, p) * w * 0.66
                ZStack {
                    face.mask { Half(left: true) }.offset(x: -d)
                    face.mask { Half(left: false) }.offset(x: d)
                }
                .environment(\.layoutDirection, .leftToRight)
                .opacity(1 - smooth(0.70, 0.98, p))
            case .seal, .official: face
            }
        }
    }
    private var face: some View { CardFace(doc: doc, twin: twin).environment(\.layoutDirection, side) }

    private struct Half: Shape {
        static var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
        let left: Bool
        func path(in r: CGRect) -> Path {
            var p = Path()
            let a = CGPoint(x: r.width * 0.55, y: 0), b = CGPoint(x: r.width * 0.45, y: r.height), x: CGFloat = left ? -20 : r.width + 20
            p.move(to: CGPoint(x: x, y: -20)); p.addLine(to: CGPoint(x: a.x, y: -20)); p.addLine(to: a); p.addLine(to: b); p.addLine(to: CGPoint(x: b.x, y: r.height + 20)); p.addLine(to: CGPoint(x: x, y: r.height + 20)); p.closeSubpath()
            return p
        }
    }
}

/// الصفحة نفسها تنتظر حتى تصل صورتها المصغّرة إلى مكانها: من داخل الملف، أو من البطاقة في «من الوثيقة»
struct Drawn: ViewModifier, Animatable {
    var angle: Double
    let outfit: Guise
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        let p = angle / 180
        content.opacity(outfit == .page || outfit == .folder || outfit == .photo ? smooth(0.80, 0.92, p) : 1)
    }
}
