import SwiftUI

/// شكل غلاف الوثيقة. لكل وثيقة شكلها ولونها ورمزها، لا تشاركها فيه غيرها
enum Guise: Int, CaseIterable, Identifiable {
    case seal, book, folder, badge, envelope, lab, page, official, photo, stub, index, wallet, airmail, ledger, brass
    case kilim, velvet, mosaic, denim, museum, news, tape, board, marble, wood
    case receipt, payroll, clinic, keytag, diploma, binder
    case code
    case ramadan, fitr, adha
    case transit                        // أغلفة بطاقة المواصلات تتبادل وحدها
    case streak, titan, summit, aurora  // وهي واحدًا واحدًا
    var id: Int { rawValue }
    var name: String { [L("الأصلي"), L("المجلّد"), L("الملف"), L("الشارة"), L("الظرف"), L("المختبر"), L("من الوثيقة"), L("الرسمية"), L("الصورة"), L("القسيمة"), L("الفهرس"), L("المحفظة"), L("البريد الجوي"), L("السجل"), L("النحاسية"),
                         L("الكليم"), L("المخمل"), L("الفسيفساء"), L("الجينز"), L("المتحف"), L("الجريدة"), L("الشريط"), L("لوحة المغادرة"), L("الرخام"), L("الصدف"),
                         L("الوصل"), L("الكشف"), L("الوصفة"), L("المفتاح"), L("التخرّج"), L("الحافظة"), L("هندسة البرمجيات"), L("رمضان"), L("عيد الفطر"), L("عيد الأضحى"), L("تتبادل وحدها"), L("ضوء الليل"), L("تيتانيوم"), L("قمم الغروب"), L("الشفق")][rawValue] }
    static let rides: [Guise] = [.streak, .titan, .summit, .aurora]
    /// صفحتها ظاهرة في الغلاف نفسه، فتكبر منه إلى مكانها
    var grows: Bool { [.page, .folder, .photo, .wallet, .airmail, .museum, .news].contains(self) }
    /// كما تُعرض عليك: مجموعات
    static var shelves: [(String, [Guise])] {
        let feasts = (L("المناسبات"), [Guise.ramadan, .fitr, .adha]), l = rest
        // في موسمها تأتي أولًا
        return season ? [feasts] + l : l + [feasts]
    }
    /// رمضان وشوّال وذو الحجة، بالتقويم الهجري في الهاتف
    static var season: Bool { [9, 10, 12].contains(Calendar(identifier: .islamicUmmAlQura).component(.month, from: Date())) }
    private static var rest: [(String, [Guise])] {
        [(L("الأساسية"), [.seal, .official, .photo, .page, .folder, .book, .envelope, .badge, .lab]),
         (L("خامات"), [.wallet, .kilim, .velvet, .ledger, .denim, .brass, .marble, .wood, .mosaic]),
         (L("من الحياة"), [.airmail, .museum, .news, .tape, .board, .stub, .index]),
         (L("المواصلات"), [.transit] + rides),
         (L("لأوراقك"), [.receipt, .payroll, .clinic, .keytag, .diploma, .binder, .code])]
    }
}

extension Doc {
    /// ما اخترته، وإلا ما يليق بنوعها. الجواز والبطاقات الرسمية والتذاكر تبقى بأغلفتها
    var outfit: Guise {
        if kind == .passport || drawn { return .seal }
        if rotates { return Rota.shared.guise }
        if let g = guise.flatMap({ Guise(rawValue: $0) }) { return g }
        if hasCover { return .seal }
        if let b = Breed.of(self) { return b.guise }
        if nation != nil { return .seal }
        switch kind {
        case .other: return .folder
        case .certificate: return .official
        case .contract: return .envelope
        default: return .seal
        }
    }
    /// غلافها يتبدّل وحده: بطاقة المواصلات، ما لم تثبّت لها واحدًا
    var rotates: Bool { guise == Guise.transit.rawValue || (guise == nil && kind == .transit && !hasCover) }
    /// هو المختار في شاشة الأشكال
    func wearing(_ g: Guise) -> Bool { rotates ? g == .transit : outfit == g }
    /// لها شكل تختاره
    var wears: Bool { kind != .passport && !drawn }
    var sign: String { mark ?? kind.icon }
    /// لونها: ما اخترته، ثم لون صفحتها، ثم لون الشكل نفسه
    func paint(_ g: Guise) -> [Double] {
        // ما كانت خامته صورة يبقى بلونه حتى تختار له لونًا
        if let c = tint ?? (Plate.of(g) == nil ? hue : nil) { return c }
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
        case .stub: return [0.56, 0.09, 0.13]
        case .index: return [0.12, 0.35, 0.30]
        case .wallet: return [0.55, 0.29, 0.13]
        case .airmail: return [0.12, 0.25, 0.56]
        case .ledger: return [0.42, 0.11, 0.15]
        case .brass: return [0.78, 0.60, 0.29]
        case .kilim: return [0.55, 0.07, 0.14]
        case .velvet: return [0.42, 0.02, 0.06]
        case .mosaic: return [0.86, 0.80, 0.68]
        case .denim: return [0.80, 0.53, 0.35]
        case .museum: return [0.10, 0.24, 0.19]
        case .news: return [0.89, 0.86, 0.79]
        case .tape: return [0.23, 0.25, 0.29]
        case .board: return [0.11, 0.12, 0.13]
        case .marble: return [0.08, 0.08, 0.10]
        case .wood: return [0.38, 0.22, 0.12]
        case .receipt: return [0.18, 0.42, 0.38]
        case .payroll: return [0.74, 0.87, 0.75]
        case .clinic: return [0.08, 0.48, 0.40]
        case .keytag: return [0.52, 0.11, 0.15]
        case .diploma: return [0.87, 0.78, 0.60]
        case .binder: return [0.30, 0.31, 0.33]
        case .code: return [0.07, 0.11, 0.38]
        case .ramadan: return [0.13, 0.09, 0.32]
        case .fitr: return [0.05, 0.33, 0.25]
        case .adha: return [0.11, 0.10, 0.09]
        case .transit, .streak: return [0.02, 0.07, 0.10]
        case .titan: return [0.66, 0.64, 0.60]
        case .summit: return [0.45, 0.38, 0.50]
        case .aurora: return [0.05, 0.42, 0.42]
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
                case .stub: stub
                case .index: index
                case .board: board
                default: if let p = Plate.of(guise) { plate(p) }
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
    private var when: String { doc.validity?.text ?? (doc.kind == .transit ? doc.pass?.kind.isEmpty == false ? doc.ride.line : "" : nil) ?? dateText(doc.dated ?? doc.added) }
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

    // MARK: الأشكال الجديدة تشترك في خاناتها: صاحبها ورقمها، وآخرها صلاحيتها

    private var until: (String, String) {
        doc.validity.map { (L("الصلاحية"), $0.text.replacingOccurrences(of: L("الصلاحية"), with: "").split(separator: " ").joined(separator: " ")) } ?? (L("التاريخ"), dateText(doc.dated ?? doc.added))
    }
    private var trio: [(String, String)] {
        var l: [(String, String)] = []
        if let b = Breed.of(doc) {
            // المبلغ لا يُكتب على غلاف وثيقة مقفلة
            for n in b.shows { if let f = doc.fact(n), !(doc.sensitive && f.code != nil), !f.shown.isEmpty { l.append((L(n), f.shown)) } }
        }
        if !doc.holder.isEmpty { l.append((L("الاسم"), doc.holder)) }
        if !doc.number.isEmpty { l.append((L("الرقم"), ltr(digits(doc.number)))) }
        if l.count < 2, let s = doc.line, !s.isEmpty { l.append((L(doc.lineName), s)) }
        if l.count < 2, doc.kind == .transit { l.append((L("الشبكة"), doc.ride.network)) }
        if l.count < 2 { l.append((L("النوع"), doc.kind.name)) }
        if l.count < 2 { l.append((L("الصفحات"), digits(max(1, doc.pages)))) }
        return Array(l.prefix(2)) + [until]
    }
    private var mark: String { L("خزنة") + " · " + L("نسخة رقمية") }
    private let alarm = Color(red: 0.64, green: 0.10, blue: 0.15)
    private func pair(_ a: String, _ b: String, _ size: CGFloat, dim: Color, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(a).font(.system(size: 9.8)).foregroundStyle(dim)
            Text(b).font(.system(size: size, weight: .semibold)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.55)
        }
    }

    // MARK: القسيمة: ورقة مثقّبة، وكعبها بلونها وعليه رقمها واقفًا

    private var stub: some View {
        let c = Shade.up(Shade.down(doc.paint(.stub), 0.085), 0.03), acc = Color(c), ink = Color(red: 0.165, green: 0.08, blue: 0.094), dim = Color(red: 0.48, green: 0.42, blue: 0.39), t = trio
        return ZStack {
            HStack(spacing: 0) {
                ZStack {
                    cream
                    Canvas { g, s in
                        for i in 0..<15 {
                            let y = 150 + CGFloat(i) * 4.2
                            var p = Path(); p.move(to: CGPoint(x: 0, y: y))
                            for k in 0..<13 { let a = CGFloat(k) * 22; p.addQuadCurve(to: CGPoint(x: a + 22, y: y), control: CGPoint(x: a + 11, y: y + (k % 2 == 0 ? -5 : 5))) }
                            g.stroke(p, with: .color(acc.opacity(0.13)), lineWidth: 0.7)
                        }
                        // وردة خطوط خلف البيانات
                        for i in 0..<15 {
                            let e = Path(ellipseIn: CGRect(x: -92, y: -34, width: 184, height: 68)).applying(CGAffineTransform(rotationAngle: CGFloat(i) * .pi / 15)).applying(CGAffineTransform(translationX: s.width * 0.3, y: 118))
                            g.stroke(e, with: .color(acc.opacity(0.11)), lineWidth: 0.7)
                        }
                    }
                    .scaleEffect(x: rtl ? 1 : -1)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 10) {
                            name(25, ink)
                            Spacer(minLength: 6)
                            if warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 15)).foregroundStyle(alarm) }
                        }
                        .frame(height: 55)
                        Rectangle().fill(acc).frame(height: 1.5)
                        Rectangle().fill(acc).frame(height: 0.6).padding(.top, 1.9)
                        pair(t[0].0, t[0].1, 16, dim: dim, ink: ink).padding(.top, 9)
                        HStack(alignment: .top, spacing: 12) {
                            pair(t[2].0, t[2].1, 13.5, dim: dim, ink: warn ? alarm : ink).frame(maxWidth: .infinity, alignment: .leading)
                            pair(t[1].0, t[1].1, 13.5, dim: dim, ink: ink).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.top, 7)
                        Spacer(minLength: 4)
                        if let b = Bars.of(doc) { Image(uiImage: b).resizable().interpolation(.none).frame(height: 27).blendMode(.multiply) }
                        HStack(spacing: 6) { Text(mark).font(.system(size: 9.5, weight: .medium)).lineLimit(1); Spacer(minLength: 0); lock }.foregroundStyle(dim).padding(.top, 7)
                    }
                    .padding(.horizontal, 18).padding(.bottom, 11)
                }
                ZStack {
                    acc
                    VStack(spacing: 0) {
                        ZStack {
                            Circle().stroke(cream, lineWidth: 1.3)
                            Circle().stroke(cream.opacity(0.8), lineWidth: 0.6).padding(3.6)
                            symbol(21).foregroundStyle(cream)
                        }
                        .frame(width: 54, height: 54).padding(.top, 31)
                        Spacer(minLength: 0)
                        Text(year).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(cream.opacity(0.9)).padding(.bottom, 11)
                    }
                    Text("№ " + ltr(serial.1)).font(.system(size: 15, weight: .semibold)).tracking(2.2).foregroundStyle(cream).lineLimit(1).fixedSize()
                        .rotationEffect(.degrees(-90)).offset(x: 4, y: 38)
                }
                .frame(width: 100)
            }
            Image("Cards/paper").resizable()
            Path { p in p.move(to: CGPoint(x: x(100), y: 13)); p.addLine(to: CGPoint(x: x(100), y: H - 13)) }
                .stroke(.black.opacity(0.42), style: StrokeStyle(lineWidth: 1.1, dash: [3, 4.2]))
                .environment(\.layoutDirection, .leftToRight)
        }
        .mask { Punch(holes: [(x(100), 0, 8), (x(100), H, 8)]).fill(style: FillStyle(eoFill: true)).environment(\.layoutDirection, .leftToRight) }
    }

    // MARK: الفهرس: بطاقة أرشيف مسطّرة، وصفحتها مصغّرة بمشبك

    private var index: some View {
        let c = Shade.up(Shade.down(doc.paint(.index), 0.11), 0.04), acc = Color(c), ink = Color(red: 0.105, green: 0.145, blue: 0.196), dim = Color(red: 0.42, green: 0.455, blue: 0.50)
        let l = Array(trio.prefix(2)) + [(L("النوع"), doc.kind.name), until]
        return ZStack {
            ZStack {
                Color(red: 0.965, green: 0.945, blue: 0.89)
                ForEach(0..<6, id: \.self) { i in Rectangle().fill(Color(red: 0.435, green: 0.65, blue: 0.775).opacity(0.6)).frame(width: W, height: 0.8).position(x: W / 2, y: 87.4 + CGFloat(i) * 24) }
                Rectangle().fill(alarm).frame(width: W, height: 1.6).position(x: W / 2, y: 60.8)
                Rectangle().fill(alarm).frame(width: W, height: 0.6).position(x: W / 2, y: 63.9)
                Image("Cards/paper").resizable()
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 5, bottomTrailingRadius: 5, topTrailingRadius: 0).fill(acc).frame(width: 88, height: 35)
                    .shadow(color: .black.opacity(0.4), radius: 1.1, y: 1).position(x: x(60), y: 17.5)
                PagePeek(doc: doc, blur: doc.sensitive ? 1.7 : 0, wide: 56)
                    .shadow(color: .black.opacity(0.4), radius: 1.1, y: 1)
                    .frame(width: 56, height: 80, alignment: .top)
                    .rotationEffect(.degrees(rtl ? -4 : 4))
                    .position(x: x(52), y: 116)
                Image("Cards/clip").resizable().frame(width: 24, height: 48).scaleEffect(x: rtl ? 1 : -1).position(x: x(69), y: 83.5)
                Text(doc.sensitive ? L("سرّي") : L("محفوظة")).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(acc)
                    .frame(width: 61, height: 17)
                    .overlay { RoundedRectangle(cornerRadius: 1.5).stroke(acc, lineWidth: 0.6).padding(-1.5) }
                    .padding(5)
                    .overlay { RoundedRectangle(cornerRadius: 3).stroke(acc, lineWidth: 1.8) }
                    .mask { Image("Cards/worn").resizable().frame(width: W, height: H) }
                    .opacity(0.85)
                    .rotationEffect(.degrees(rtl ? -8 : 8))
                    .position(x: x(60), y: 171)
            }
            .frame(width: W, height: H)
            .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 8) {
                Text(String(doc.kind.name.prefix(1)) + " · " + ltr(String(serial.1.suffix(3)))).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                symbol(13, .semibold)
            }
            .foregroundStyle(Color(red: 0.965, green: 0.945, blue: 0.89))
            .frame(width: 88, height: 35)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(.trailing, 16)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    name(25, ink)
                    Spacer(minLength: 6)
                    if warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 15)).foregroundStyle(alarm) }
                }
                .padding(.trailing, 100).frame(height: 62)
                ForEach(Array(l.enumerated()), id: \.offset) { i, f in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(f.0).font(.system(size: 10.2)).foregroundStyle(dim).frame(width: 44, alignment: .leading).lineLimit(1).minimumScaleFactor(0.6)
                        Text(f.1).font(.system(size: 14, weight: .semibold)).foregroundStyle(i == l.count - 1 && warn ? alarm : ink).lineLimit(1).minimumScaleFactor(0.55)
                        Spacer(minLength: 0)
                    }
                    .padding(.trailing, 96).frame(height: 24)
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Text(mark).font(.system(size: 9.8, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(year).font(.system(size: 11.5, weight: .semibold))
                    lock
                }
                .foregroundStyle(dim).padding(.bottom, 22)
            }
            .padding(.horizontal, 18)
        }
        .mask { Punch(holes: [(W / 2, 207, 7.6)]).fill(style: FillStyle(eoFill: true)) }
    }

    // MARK: أغلفة خامتها صورة: جلد ونحاس وورق. الكتابة والصفحة فوقها من التطبيق

    private func plate(_ p: Plate) -> some View {
        let fade = guise.grows ? smooth(0.10, 0.52, open) : 0
        return ZStack {
            ZStack {
                stuff(p)
                Spots { headline(p); values(p); footline(p) }
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .shadow(color: p.lift, radius: 0, x: 0.3, y: 0.8)
                extras(p)
            }
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .opacity(1 - fade)
            if let r = p.window { window(r, p.round, shine: guise == .wallet) }
        }
        .opacity(guise.grows ? 1 - smooth(0.88, 1, open) : 1)
    }
    /// الخامة، وتتشرّب اللون الذي تختاره
    private func stuff(_ p: Plate) -> some View {
        ZStack {
            Image("Covers/" + p.art).resizable()
            if let t = doc.tint {
                Color(t).opacity(p.soak).blendMode(.color)
                    .mask { ZStack { Rectangle(); if let s = p.spare { Rectangle().frame(width: s.width, height: s.height).position(x: s.midX, y: s.midY).blendMode(.destinationOut) } }.compositingGroup() }
            }
        }
        .compositingGroup()
        .scaleEffect(x: rtl ? 1 : -1)
        .environment(\.layoutDirection, .leftToRight)
    }
    private func tone(_ p: Plate, _ i: Int) -> Color { i == 2 && warn ? p.hot : p.ink }
    @ViewBuilder private func headline(_ p: Plate) -> some View {
        let face = p.gilt ? AnyShapeStyle(Self.gold) : AnyShapeStyle(p.top ?? p.ink), room = W - p.from - p.to
        if p.mid {
            name(p.size, face).multilineTextAlignment(.center).spot(p.from, p.head, room, .center)
        } else {
            name(p.size, face).spot(p.from, p.head, room - (p.dates ? 78 : 0))
            if p.dates {
                HStack(spacing: 9) {
                    if warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 15)).foregroundStyle(p.top == nil ? p.hot : amber) }
                    Text(year).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.gilt ? AnyShapeStyle(p.dim) : face)
                }
                .spot(p.from, p.head - 5, room, .trailing)
            }
        }
    }
    @ViewBuilder private func values(_ p: Plate) -> some View {
        let t = trio, room = W - p.from - p.to, wide = p.wide ?? room
        switch p.way {
        case let .rows(y, pitch, lab, size):
            ForEach(0..<3, id: \.self) { i in
                Text(t[i].0).font(.system(size: 9.8, weight: .medium)).foregroundStyle(p.dim).spot(p.from, y + CGFloat(i) * pitch, lab - 5)
                Text(t[i].1).font(.system(size: size, weight: .semibold)).foregroundStyle(tone(p, i)).spot(p.from + lab, y + CGFloat(i) * pitch, wide - lab)
            }
        case let .pairs(y, pitch):
            ForEach(0..<3, id: \.self) { i in
                Text(t[i].0).font(.system(size: 9.8, weight: .medium)).foregroundStyle(p.dim).spot(p.from, y + CGFloat(i) * pitch, wide)
                Text(t[i].1).font(.system(size: 14, weight: .semibold)).foregroundStyle(tone(p, i)).spot(p.from, y + 18 + CGFloat(i) * pitch, wide)
            }
        case let .stack(a, b, c, big):
            let side: HorizontalAlignment = p.mid ? .center : .leading
            Text(t[0].1).font(.system(size: big, weight: .bold)).foregroundStyle(p.ink).spot(p.from, a, wide, side)
            Text(t[1].1).font(.system(size: big * 0.76, weight: .semibold)).foregroundStyle(p.ink.opacity(0.92)).spot(p.from, b, wide, side)
            Text(when).font(.system(size: 15, weight: .bold)).foregroundStyle(tone(p, 2)).spot(p.from, c, wide, side)
        case .own: EmptyView()
        }
    }
    @ViewBuilder private func footline(_ p: Plate) -> some View {
        let wide = p.wide ?? W - p.from - p.to
        if p.foot > 0 {
            Text(mark).font(.system(size: 10, weight: .medium)).foregroundStyle(p.dim).spot(p.from, p.foot, wide - 20)
            if doc.sensitive { Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(p.dim).spot(p.from, p.foot, wide, .trailing) }
        }
    }
    /// ما يخص غلافًا وحده: رمز خطوط، طابع، بكرتان، عمود جريدة
    @ViewBuilder private func extras(_ p: Plate) -> some View {
        if let r = p.code, let b = Bars.of(doc) {
            Image(uiImage: b).resizable().interpolation(.none).frame(width: r.width, height: r.height).blendMode(.multiply).position(x: x(r.midX), y: r.midY).environment(\.layoutDirection, .leftToRight)
        }
        switch guise {
        case .airmail: postage
        case .museum:
            Text(doc.kind.name).font(.system(size: 10.5, weight: .bold)).foregroundStyle(Color(red: 0.23, green: 0.16, blue: 0.05)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 66).position(x: x(105), y: 161)
                .environment(\.layoutDirection, .leftToRight)
        case .tape: reels
        case .news: column
        case .code: program
        case .titan, .summit, .aurora:
            Image(systemName: "wave.3.right").font(.system(size: 21, weight: .bold)).foregroundStyle(p.ink).shadow(color: p.lift, radius: 0, x: 0.3, y: 0.8)
                .position(x: x(34), y: 36).environment(\.layoutDirection, .leftToRight)
        default: EmptyView()
        }
    }
    /// برنامج قصير بالعربية في لوح الغلاف
    private var program: some View {
        let gold = Color(red: 0.95, green: 0.78, blue: 0.42), sky = Color(red: 0.56, green: 0.70, blue: 1), mint = Color(red: 0.48, green: 0.86, blue: 0.74), dim = Color.white.opacity(0.55)
        func w(_ s: String, _ c: Color) -> Text { Text(s).foregroundColor(c) }
        let l: [(CGFloat, Text)] = [
            (0, w("مشروع ", gold) + w("ألفا ", mint) + w("{", dim)),
            (8, w("فكّر", sky) + w("()", dim)),
            (8, w("كرّر حتى ", gold) + w("ينجح ", mint) + w("{", dim)),
            (16, w("اكتب", sky) + w("(الشيفرة)", dim)),
            (16, w("اختبر", sky) + w("()", dim)),
            (8, w("}", dim)),
            (8, w("أطلق", sky) + w("(للناس)", dim)),
            (0, w("}", dim))]
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, r in
                HStack(spacing: 7) {
                    Text(Lingo.arabic ? digits(i + 1) : String(i + 1)).font(.system(size: 7.5, weight: .medium)).foregroundStyle(.white.opacity(0.32)).frame(width: 11)
                    r.1.font(.system(size: 10, weight: .medium)).lineLimit(1).padding(.leading, r.0)
                }
                .frame(height: 15.6)
            }
        }
        .frame(width: 136, height: 128, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
        .position(x: x(90), y: 116)
        .environment(\.layoutDirection, .leftToRight)
    }
    /// صفحتها في نافذة الغلاف. حين تُفتح تكبر منها إلى مكانها
    private func window(_ r: CGRect, _ round: CGFloat, shine: Bool) -> some View {
        let p = smooth(0.06, 0.86, open), at = rtl ? r.midX : W - r.midX, old = guise == .news
        return ZStack {
            PagePeek(doc: doc, blur: doc.sensitive ? 1.6 * (1 - smooth(0, 0.35, open)) : 0, fill: true, open: p, goal: W * goal / r.width, round: round)
                .frame(width: r.width, height: r.height)
                .grayscale(old ? 1 - p : 0).colorMultiply(old ? Color(red: 0.90 + 0.10 * p, green: 0.85 + 0.15 * p, blue: 0.74 + 0.26 * p) : .white)
                .position(x: at + (W / 2 - at) * p, y: r.midY + (r.height / 2 - r.midY) * p)
            if shine, open < 0.4 { gloss(r, round).position(x: at, y: r.midY).opacity(1 - smooth(0, 0.3, open)) }
        }
        .frame(width: W, height: H)
        .environment(\.layoutDirection, .leftToRight)
    }
    /// لمعة النافذة وظل حافتها
    private func gloss(_ r: CGRect, _ round: CGFloat) -> some View {
        ZStack {
            Path { q in q.addLines([CGPoint(x: 0, y: 74), CGPoint(x: 96, y: 0), CGPoint(x: 134, y: 0), CGPoint(x: 0, y: 103)]); q.closeSubpath() }.fill(.white.opacity(0.20))
            Path { q in q.addLines([CGPoint(x: 60, y: 112), CGPoint(x: 172, y: 26), CGPoint(x: 172, y: 40), CGPoint(x: 78, y: 112)]); q.closeSubpath() }.fill(.white.opacity(0.12))
            LinearGradient(colors: [.black.opacity(0.34), .clear], startPoint: .top, endPoint: .bottom).frame(height: 7).frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(width: r.width, height: r.height)
        .clipShape(RoundedRectangle(cornerRadius: round, style: .continuous))
    }
    private var born: Date { doc.dated ?? doc.added }
    /// ما على الطابع وختم البريد من كتابة: يوم أضفتها
    private var postage: some View {
        let day = Calendar(identifier: .gregorian).dateComponents([.day, .month], from: born), ink = Color(red: 0.13, green: 0.15, blue: 0.18), navy = Color(red: 0.106, green: 0.153, blue: 0.25)
        return ZStack {
            Text(L("خزنة")).font(.system(size: 9.5, weight: .bold)).frame(width: 50, alignment: rtl ? .trailing : .leading).position(x: x(109), y: 99.5).foregroundStyle(navy)
            Text(year).font(.system(size: 9.5, weight: .bold)).position(x: x(45), y: 99.5).foregroundStyle(navy)
            VStack(spacing: -1) {
                Text(ltr(digits("\(day.day ?? 1).\(day.month ?? 1)"))).font(.system(size: 10.5, weight: .bold))
                Text(year).font(.system(size: 8.5, weight: .bold))
            }
            .foregroundStyle(ink.opacity(0.8)).rotationEffect(.degrees(rtl ? -9 : 9)).position(x: x(130.6), y: 121.5)
            Text(L("بريد جوي")).font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6).frame(width: 66).position(x: x(63), y: 194.5)
        }
        .frame(width: W, height: H)
        .environment(\.layoutDirection, .leftToRight)
    }
    /// بكرتا الشريط: تدوران حين تُفتح
    private var reels: some View {
        let ink = Color(red: 0.137, green: 0.149, blue: 0.176), turn = 620 * smooth(0, 0.62, open)
        return ZStack {
            Reel().rotationEffect(.degrees(12 - turn)).frame(width: 31, height: 31).position(x: 122, y: 100)
            Reel().rotationEffect(.degrees(40 - turn * 1.3)).frame(width: 31, height: 31).position(x: 239, y: 100)
            Text(doc.holder.isEmpty ? trio[0].1 : doc.holder).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 160, alignment: rtl ? .trailing : .leading).position(x: x(241), y: 61)
            Text(doc.number.isEmpty ? doc.kind.name : ltr(digits(doc.number))).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 110, alignment: rtl ? .leading : .trailing).position(x: x(95), y: 61)
            Text(when).font(.system(size: 14, weight: .bold)).foregroundStyle(warn ? alarm : ink).lineLimit(1).minimumScaleFactor(0.6).frame(width: 190, alignment: rtl ? .trailing : .leading).position(x: x(226), y: 148.5)
            Text(L("الوجه أ")).font(.system(size: 12, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 70, alignment: rtl ? .leading : .trailing).position(x: x(75), y: 149)
            HStack(spacing: 6) { lock; Text(mark).font(.system(size: 9.6, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(Color(red: 0.66, green: 0.68, blue: 0.72)).frame(width: 124).position(x: W / 2, y: 206)
        }
        .foregroundStyle(ink)
        .frame(width: W, height: H)
        .environment(\.layoutDirection, .leftToRight)
    }
    /// الصفحة الأولى: عنوانها صلاحيتها، وخبرها ما في الوثيقة
    private var column: some View {
        let ink = Color(red: 0.11, green: 0.106, blue: 0.098), t = trio
        return ZStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(dateText(born)).fontWeight(.semibold)
                Text(L("العدد %@", ltr(serial.1)))
                Text(mark)
            }
            .font(.system(size: 8.6)).frame(width: 108, alignment: .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(.trailing, 16).padding(.top, 18)
            VStack(alignment: .leading, spacing: 3) {
                Text(when).font(.system(size: 22, weight: .bold)).lineLimit(1).minimumScaleFactor(0.55)
                Text(t[0].1).font(.system(size: 11.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                HStack(alignment: .top, spacing: 10) {
                    Text(L("قالت خزنة إن هذه الوثيقة محفوظة في هاتف صاحبها وحده، ولا يراها أحد غيره.")).frame(maxWidth: .infinity, alignment: .leading)
                    Rectangle().fill(ink.opacity(0.4)).frame(width: 0.6, height: 58)
                    Text(L("%1$@: %2$@. وعدد صفحاتها %3$@.", t[1].0, t[1].1, digits(max(1, doc.pages)))).frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.system(size: 8.6)).lineSpacing(2.2).padding(.top, 3)
            }
            .frame(width: 185, alignment: .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.leading, 16).padding(.top, 66)
            HStack {
                Text(L("الطقس: وثائقك في أمان")).fontWeight(.semibold)
                Spacer()
                Text(L("البقية في الداخل"))
                Spacer()
                HStack(spacing: 6) { Text(year).fontWeight(.semibold); lock }
            }
            .font(.system(size: 8.6)).padding(.horizontal, 16).padding(.bottom, 9).frame(maxHeight: .infinity, alignment: .bottom)
        }
        .foregroundStyle(ink)
    }

    // MARK: لوحة المغادرة: صفائح كلوحة المطار، تنقلب واحدة بعد واحدة

    private var board: some View {
        let sun = Color(red: 1, green: 0.79, blue: 0.235), white = Color(red: 0.957, green: 0.945, blue: 0.91), dim = Color(red: 0.60, green: 0.62, blue: 0.65), t = trio
        let base = doc.tint.map { Shade.down($0, 0.02) } ?? [0.075, 0.08, 0.088]
        return ZStack {
            LinearGradient(colors: [Color(Shade.up(base, Shade.lum(base) + 0.012)), Color(Shade.down(base, Shade.lum(base) * 0.5))], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 11) {
                    flap(0, 42) { name(25, sun).padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .leading) }
                    HStack(spacing: 2) { ForEach(Array(year.enumerated()), id: \.offset) { i, c in flap(i, 42) { Text(String(c)).font(.system(size: 20, weight: .semibold)).foregroundStyle(white).frame(width: 21) } } }.environment(\.layoutDirection, .leftToRight)
                }
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 8) {
                        Text(t[i].0).font(.system(size: 10, weight: .semibold)).foregroundStyle(dim).lineLimit(1).minimumScaleFactor(0.6).frame(width: 49, alignment: .leading)
                        flap(i + 1, 30) { Text(t[i].1).font(.system(size: 16, weight: i == 2 ? .bold : .semibold)).foregroundStyle(i == 2 ? sun : white).lineLimit(1).minimumScaleFactor(0.55).padding(.horizontal, 11).frame(maxWidth: .infinity, alignment: .leading) }
                    }
                }
                Spacer(minLength: 0)
                Rectangle().fill(.white.opacity(0.12)).frame(height: 0.8)
                HStack(spacing: 7) {
                    Circle().fill(warn ? amber : Color(red: 0.37, green: 0.83, blue: 0.54)).frame(width: 7, height: 7)
                    Text(L("محفوظة في خزنة")).font(.system(size: 11, weight: .semibold)).foregroundStyle(white.opacity(0.85))
                    Spacer(minLength: 0)
                    lock.foregroundStyle(dim)
                }
            }
            .padding(.horizontal, 18).padding(.top, 13).padding(.bottom, 13)
        }
    }
    private func flap(_ i: Int, _ h: CGFloat, @ViewBuilder _ c: () -> some View) -> some View {
        let a = smooth(0.03 + Double(i) * 0.09, 0.30 + Double(i) * 0.09, open)
        return c()
            .frame(height: h)
            .background { VStack(spacing: 0) { Color(white: 0.21); Color(white: 0.14) } }
            .overlay { Rectangle().fill(.black.opacity(0.75)).frame(height: 0.9) }
            .overlay { HStack { Rectangle().fill(.black).frame(width: 1.8, height: 7); Spacer(minLength: 0); Rectangle().fill(.black).frame(width: 1.8, height: 7) } }
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .shadow(color: .black.opacity(0.5), radius: 1, y: 1)
            .rotation3DEffect(.degrees(-100 * a), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
            .opacity(1 - smooth(0.7, 1, a))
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
/// بكرة شريط بستة أسنان
private struct Reel: View {
    var body: some View {
        ZStack {
            Circle().fill(Color(red: 0.953, green: 0.937, blue: 0.902))
            Circle().fill(Color(red: 0.098, green: 0.106, blue: 0.125)).padding(5.5)
            ForEach(0..<6, id: \.self) { i in RoundedRectangle(cornerRadius: 0.6).fill(Color(red: 0.953, green: 0.937, blue: 0.902)).frame(width: 3.2, height: 5).offset(y: -7.5).rotationEffect(.degrees(Double(i) * 60)) }
        }
    }
}
/// البطاقة كلها إلا دوائر مثقوبة فيها: ثقبا القسيمة، وثقب بطاقة الفهرس. تُملأ بقاعدة الزوجي والفردي
private struct Punch: Shape {
    static var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    let holes: [(CGFloat, CGFloat, CGFloat)]
    func path(in r: CGRect) -> Path {
        var p = Path(CGRect(x: -40, y: -40, width: r.width + 80, height: r.height + 80))
        for h in holes { p.addEllipse(in: CGRect(x: h.0 - h.2, y: h.1 - h.2, width: h.2 * 2, height: h.2 * 2)) }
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
    var round = CardFace.corner
    @State private var page: UIImage?
    private static var kept: [String: UIImage] = [:]
    static func drop() { kept = [:] }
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
            .clipShape(RoundedRectangle(cornerRadius: round + (CardFace.corner - round) * open, style: .continuous))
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
    var gilt = Gilded(on: false)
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
            let h = g.size.height, w = g.size.width, shut = p < 0.001
            switch doc.outfit {
            // وهي مقفلة وجه واحد: لو كانت نصفين لوقع ظل أحدهما على الآخر فبان خط في وسطها
            case .lab where shut, .velvet where shut, .mosaic where shut, .marble where shut, .code where shut, .ramadan where shut, .fitr where shut, .stub where shut, .streak where shut, .titan where shut, .summit where shut, .aurora where shut: face
            case .envelope, .page, .folder, .photo, .wallet, .airmail, .museum, .news:
                if p < 0.001 { face } else { GuiseFace(doc: doc, guise: doc.outfit, twin: twin, open: p, goal: goal) }
            case .book, .ledger, .binder:
                // الغلاف يدور حول كعبه
                ZStack {
                    face.opacity(angle < 90 ? 1 : 0)
                    back.scaleEffect(x: -1).opacity(angle < 90 ? 0.001 : 1)
                }
                .overlay { RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous).fill(.black.opacity(0.30 * sin(p * .pi))).allowsHitTesting(false) }
                // النظام يعكس الدوران مع اتجاه الكتابة: كعب الكتاب العربي على اليمين
                .rotation3DEffect(.degrees(-angle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
                .opacity(1 - smooth(0.60, 0.95, p))
            case .badge, .keytag:
                // تُرفع من شقها وهي تتأرجح
                face.rotationEffect(.degrees(9 * sin(p * 3 * .pi) * (1 - p)), anchor: .top).offset(y: -smooth(0, 1.05, p) * h * 1.25).opacity(1 - smooth(0.60, 0.94, p))
            case .lab, .velvet, .mosaic, .marble, .code, .ramadan, .fitr:
                // بابان ينزلقان
                let d = smooth(0.02, 0.95, p) * w * 0.66
                ZStack {
                    face.mask { Half(left: true) }.offset(x: -d)
                    face.mask { Half(left: false) }.offset(x: d)
                }
                .environment(\.layoutDirection, .leftToRight)
                .opacity(1 - smooth(0.70, 0.98, p))
            case .stub:
                // الكعب ينقطع عند ثقوبه ويسقط، والورقة تمضي إلى الجهة الأخرى
                let t = smooth(0.04, 0.92, p), s: CGFloat = rtl ? 1 : -1
                ZStack {
                    face.mask { Cut(at: rtl ? 100 / 361 : 261 / 361, first: rtl) }
                        .rotationEffect(.degrees(Double(s) * -11 * t), anchor: rtl ? .bottomLeading : .bottomTrailing).offset(x: -s * t * w * 0.34, y: t * h * 0.5)
                    face.mask { Cut(at: rtl ? 100 / 361 : 261 / 361, first: !rtl) }.offset(x: s * smooth(0.16, 0.95, p) * w * 0.8)
                }
                .environment(\.layoutDirection, .leftToRight)
                .opacity(1 - smooth(0.66, 0.97, p))
            case .transit, .streak, .titan, .summit, .aurora:
                // ضوء يعبرها فيكشف صفحتها وراءه
                let t = smooth(0.02, 0.92, p), at = 1.12 * t - 0.06
                face.mask { SoftEdge(at: at, soft: 0.10) }
                    .overlay {
                        LinearGradient(colors: [.clear, .white.opacity(0.95), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 46).position(x: w * (1 - at), y: h / 2).blendMode(.plusLighter).opacity(smooth(0, 0.08, p) * (1 - smooth(0.80, 0.96, p)))
                            .mask { RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous) }
                    }
                    .environment(\.layoutDirection, .leftToRight)
            case .index:
                // تميل إليك من أعلاها كبطاقة تُقلَّب في درجها، ثم تنزل
                face.rotation3DEffect(.degrees(-86 * smooth(0, 0.78, p)), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
                    .offset(y: smooth(0.30, 1, p) * h * 0.55).opacity(1 - smooth(0.56, 0.9, p))
            case .brass, .denim:
                // تنفك من براغيها إلا واحدًا، فتتدلى منه ثم تسقط
                face.rotationEffect(.degrees(66 * smooth(0.03, 0.58, p)), anchor: UnitPoint(x: 0.04, y: 0.06)).offset(y: smooth(0.40, 1, p) * h * 1.4)
                    .environment(\.layoutDirection, .leftToRight)
                    .opacity(1 - smooth(0.66, 0.95, p))
            case .kilim, .diploma, .adha:
                // تُطوى كما يُطوى السجاد: الأسطوانة تمشي والباقي يختفي وراءها
                let t = smooth(0.03, 0.93, p), edge = w * (1 - t), roll = doc.outfit == .kilim ? Color(red: 0.42, green: 0.05, blue: 0.10) : Color(red: 0.87, green: 0.78, blue: 0.60)
                ZStack(alignment: .leading) {
                    face.mask(alignment: .leading) { Rectangle().frame(width: max(0.5, edge)) }
                    Capsule().fill(roll).overlay { Capsule().fill(LinearGradient(colors: [.black.opacity(0.45), .white.opacity(0.28), .black.opacity(0.35)], startPoint: .leading, endPoint: .trailing)) }
                        .frame(width: 10 + 22 * t, height: h + 4).shadow(color: .black.opacity(0.45), radius: 4, x: 2)
                        .offset(x: edge - 9).opacity(smooth(0, 0.05, p))
                }
                .environment(\.layoutDirection, .leftToRight)
                .opacity(1 - smooth(0.84, 0.99, p))
            case .wood, .clinic:
                // غطاء علبة يُرفع من أسفله، أو ورقة تُقلب حول مشبكها
                face.rotation3DEffect(.degrees(112 * smooth(0, 0.86, p)), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.45)
                    .opacity(1 - smooth(0.58, 0.88, p))
            case .receipt, .payroll:
                // تخرج من الطابعة إلى أعلى
                face.offset(y: -h * 1.2 * smooth(0, 1, p)).mask(alignment: .top) { Rectangle().frame(height: h).padding(.horizontal, -20) }.opacity(1 - smooth(0.80, 0.98, p))
            case .tape:
                // البكرتان تدوران، ثم يُخرَج الشريط
                Group { if p < 0.001 { face } else { GuiseFace(doc: doc, guise: .tape, twin: twin, open: p) } }
                    .offset(y: -h * 1.3 * smooth(0.46, 1, p)).opacity(1 - smooth(0.72, 0.97, p))
            case .board:
                Group { if p < 0.001 { face } else { GuiseFace(doc: doc, guise: .board, twin: twin, open: p).clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous)) } }
                    .opacity(1 - smooth(0.62, 0.95, p))
            case .seal, .official: face
            }
        }
    }
    private var face: some View { CardFace(doc: doc, twin: twin).environment(\.layoutDirection, side).modifier(gilt) }
    private var rtl: Bool { side == .rightToLeft }

    /// ما قبل خط عمودي من البطاقة أو ما بعده، بهامش يتسع لما يخرج عنها
    private struct Cut: Shape {
        static var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
        let at: CGFloat, first: Bool
        func path(in r: CGRect) -> Path {
            let x = r.width * at
            return Path(first ? CGRect(x: -30, y: -30, width: x + 30, height: r.height + 60) : CGRect(x: x, y: -30, width: r.width - x + 30, height: r.height + 60))
        }
    }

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
        content.opacity(outfit.grows ? smooth(0.80, 0.92, p) : 1)
    }
}
