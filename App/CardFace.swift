import SwiftUI

extension Doc {
    var color: Color { Color(red: rgb[0], green: rgb[1], blue: rgb[2]) }
    /// بلد أشكالها: جواز لم يُكتب بلده غلافه تونسي، فأشكاله كذلك
    var foil: Nation? { nation ?? (bundledCover == nil ? nil : Nation.named("تونس")) }
    /// غلاف الجواز من بلده وحده: لا صورة تحلّ محله، ولا شكل ولا لون. فارغ: بلد لم نرسم جوازه بعد
    var bundledCover: String? {
        guard kind == .passport else { return nil }
        let n = Nation.named(country)
        if let j = n?.jacket { return j }
        return country.trimmingCharacters(in: .whitespaces).isEmpty || n?.id == "TN" || country.contains("تونس") ? "TunisiaPassport" : nil
    }
}

/// زخرفة الوثائق: خطوط متداخلة مثل التي تُطبع على أوراق الهوية
struct Guilloche: View {
    var color: Color
    var petals = 9.0
    var middle = UnitPoint(x: 0.22, y: 0.95)
    var size = 0.62
    var body: some View {
        Canvas { g, s in
            let r = max(s.width, s.height) * size
            let c = CGPoint(x: s.width * middle.x, y: s.height * middle.y)
            for i in 0..<14 {
                let ph = Double(i) / 14 * 2 * .pi
                var p = Path()
                for k in 0...240 {
                    let t = Double(k) / 240 * 2 * .pi
                    let q = r * (0.72 + 0.28 * cos(petals * t + ph))
                    let pt = CGPoint(x: c.x + q * cos(t), y: c.y + q * sin(t))
                    if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
                g.stroke(p, with: .color(color), lineWidth: 0.6)
            }
        }
        .accessibilityHidden(true)
    }
}

struct CardFace: View, Equatable {
    static func == (a: CardFace, b: CardFace) -> Bool { a.doc == b.doc && a.cover === b.cover && a.twin == b.twin }
    static let ratio: CGFloat = 1.586      // مقاس بطاقات الهوية والبنك
    static let corner: CGFloat = 13
    let doc: Doc
    var cover: UIImage?
    var twin = false        // مثلها وثيقة أخرى لشخص آخر، فنكتب اسم صاحبها فوق

    var body: some View {
        Color.clear
            .aspectRatio(CardFace.ratio, contentMode: .fit)
            .overlay { art }
            .overlay(alignment: .top) { warning }
            .overlay { whose }
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous)
                    .strokeBorder(.white.opacity(guise == .folder || guise == .stub ? 0 : 0.14), lineWidth: 0.5)
            }
            .drawingGroup()
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([doc.name, doc.validity?.text ?? "", doc.sensitive ? L("مقفلة") : ""].filter { !$0.isEmpty }.joined(separator: L("، ")))
    }

    private var amber: Color { Color(red: 1, green: 0.80, blue: 0.45) }
    private var isPicture: Bool { guise == .seal && (cover != nil || doc.bundledCover != nil) }

    /// صورة غلاف جديدة لم تُحفظ بعد تسبق الشكل، إلا شكلًا اخترته بيدك
    private var guise: Guise { cover != nil && doc.guise == nil ? .seal : doc.outfit }

    @ViewBuilder private var art: some View {
        if guise != .seal {
            GuiseFace(doc: doc, guise: guise, twin: twin)
        } else if let cover, doc.kind != .passport {
            Image(uiImage: cover).resizable().scaledToFill()
        } else if doc.drawn {
            TicketFace(doc: doc, twin: twin)
        } else if let n = doc.bundledCover {
            Image(n).resizable().scaledToFill()
        } else if let n = doc.nation {
            NationFace(doc: doc, nation: n, twin: twin)
        } else {
            ZStack {
                Color(Shade.down(doc.rgb, 0.27))
                LinearGradient(colors: [.white.opacity(0.13), .clear, .black.opacity(0.16)], startPoint: .top, endPoint: .bottom)
                Guilloche(color: .white.opacity(0.10), petals: Double(5 + doc.kind.name.count))
                SealArt()
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: -1) {
                            Text(doc.name).font(.kufi(21)).lineLimit(1)
                            if twin { Text(doc.holder).font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.gilt).lineLimit(1) }
                        }
                        Spacer(minLength: 8)
                        if doc.validity?.warn == true { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 16)).foregroundStyle(amber) }
                        Image(systemName: doc.sign).font(.system(size: 19, weight: .medium)).opacity(0.85)
                    }
                    .frame(height: 52)
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 3) {
                            if !doc.holder.isEmpty { Text(doc.holder).font(.subheadline.weight(.medium)).lineLimit(1) }
                            Text(doc.validity?.text ?? (doc.title.isEmpty ? "" : doc.kind.name))
                                .font(.footnote)
                                .foregroundStyle(doc.validity?.warn == true ? amber : .white.opacity(0.78))
                        }
                        Spacer(minLength: 8)
                        if doc.sensitive { Image(systemName: "lock.fill").font(.footnote).opacity(0.7) }
                    }
                    .padding(.bottom, 15)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 17)
            }
        }
    }

    /// جوازان من بلد واحد: اسم صاحب كل واحد تحت النجوم، في الجزء الظاهر من الكومة
    @ViewBuilder private var whose: some View {
        if twin, doc.kind == .passport, doc.bundledCover != nil {
            Text(doc.holder).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.gilt).lineLimit(1)
                .padding(.top, 44).padding(.trailing, 15).padding(.leading, 190)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// على الأغلفة المصوّرة: لا نكتب شيئًا إلا إذا اقترب انتهاء الصلاحية
    @ViewBuilder private var warning: some View {
        if isPicture, let v = doc.validity, v.warn {
            let left = doc.daysLeft ?? 0
            Label(left > 0 ? L("باقي %@", spanText(days: left)) : v.text, systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Ink.gilt, in: Capsule())
                .padding(.top, 14)
                .offset(x: 34)
        }
    }
}

/// علم البلد في دائرة بحافة ذهبية
struct FlagBadge: View {
    let nation: Nation
    var size: CGFloat = 30
    var body: some View {
        Image(nation.flag).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
            .overlay { Circle().strokeBorder(Ink.gilt, lineWidth: size > 28 ? 1.4 : 1) }
            .accessibilityHidden(true)
    }
}

/// غلاف وثيقة عرفنا بلدها: علمها واسمها كاملًا في الشريط الظاهر من الكومة، وتحته خريطتها بحرير علمها أمام معالمها وأرضها.
/// رسم من خزنة، وليس تقليدًا لشكل البطاقة الأصلية
private struct NationFace: View {
    let doc: Doc
    let nation: Nation
    let twin: Bool
    private let amber = Color(red: 1, green: 0.80, blue: 0.45), cream = Color(red: 1, green: 0.94, blue: 0.80)

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Color(Shade.down(doc.rgb, 0.27))
                LinearGradient(colors: [.white.opacity(0.14), .clear, .black.opacity(0.20)], startPoint: .top, endPoint: .bottom)
                Image(nation.pattern).renderingMode(.template).resizable().frame(width: w, height: h).foregroundStyle(cream.opacity(0.13))
                RadialGradient(colors: [.white.opacity(0.14), .clear], center: UnitPoint(x: 0.26, y: 0.62), startRadius: 0, endRadius: h * 0.62)
                SealArt(nation: nation)
                Image(nation.view(doc.kind)).renderingMode(.template).resizable().frame(width: w, height: h).foregroundStyle(Color(red: 0.93, green: 0.83, blue: 0.59).opacity(0.62))
                // شكل البلد في وسط الختم: هلال تونس، ونجمة ساحات إيطاليا
                Image("Shapes/" + nation.shapes[0]).renderingMode(.template).resizable().scaledToFit().foregroundStyle(cream.opacity(0.30))
                    .frame(width: h * 0.25, height: h * 0.25).frame(width: h * 0.30, height: h * 0.30)
                    .padding(.leading, w * 0.295 - h * 0.15).padding(.bottom, h * 0.114)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                Image(nation.map).resizable().scaledToFit().frame(width: h * 0.61, height: h * 0.61)
                    .shadow(color: .black.opacity(0.42), radius: 7, y: 5)
                    .padding(.trailing, w * 0.03).padding(.bottom, h * 0.05)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                words
            }
        }
        .transition(.opacity)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                VStack(alignment: .leading, spacing: -1) {
                    Text(doc.name).font(.kufi(20.5)).lineLimit(1).minimumScaleFactor(0.7)
                    Group {
                        if twin { Text(doc.holder).font(.system(size: 11, weight: .semibold)) }
                        else if nation.arabic { Text(nation.state).font(.system(size: 11, weight: .semibold)) }
                        else { Text(nation.state).font(.system(size: 9, weight: .bold)).tracking(0.9).padding(.top, 1) }
                    }
                    .foregroundStyle(Ink.gilt).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 6)
                if doc.validity?.warn == true { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 16)).foregroundStyle(amber) }
                Image(systemName: doc.sign).font(.system(size: 17, weight: .medium)).opacity(0.85)
                FlagBadge(nation: nation).shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            }
            .frame(height: 55)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 7) {
                VStack(alignment: .leading, spacing: 3) {
                    if !doc.holder.isEmpty { Text(doc.holder).font(.subheadline.weight(.medium)).lineLimit(1) }
                    if let v = doc.validity { Text(v.text).font(.footnote).foregroundStyle(v.warn ? amber : .white.opacity(0.80)) }
                }
                if doc.sensitive { Image(systemName: "lock.fill").font(.caption).opacity(0.7).padding(.bottom, 2) }
                Spacer(minLength: 0)
            }
            .shadow(color: .black.opacity(0.35), radius: 3)
            .padding(.bottom, 15)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
    }
}

/// ظهر غلاف الجواز المفتوح: نقشة خزنة، واسم النسخة بلغتين.
/// رسم داخل التطبيق فقط. لا يمس صورة الجواز، ولا يدخل في أي ملف
struct PassportLeaf: View {
    let color: Color
    var body: some View {
        ZStack {
            Ink.paper
            color.opacity(0.12)
            Guilloche(color: color.opacity(0.30), petals: 12, middle: .center, size: 0.52)
            // هالة هادئة، فتُقرأ الكلمات فوق النقشة
            EllipticalGradient(stops: [.init(color: Ink.paper, location: 0.35), .init(color: Ink.paper.opacity(0), location: 1)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.46)
            VStack(spacing: 0) {
                Text(L("الجواز الإلكتروني")).font(.kufi(33, relativeTo: .title))
                Text("E-PASSPORT").font(.system(size: 21, weight: .semibold)).tracking(7).offset(x: 3.5).padding(.top, 2)
                Rectangle().fill(color.opacity(0.5)).frame(width: 54, height: 1).padding(.vertical, 13)
                Text(L("نسخة رقمية من الجواز الأصلي")).font(.system(size: 13, weight: .medium))
                if Lingo.code != "en" { Text("Digital copy of the original").font(.system(size: 12)).opacity(0.75).padding(.top, 2) }
            }
            .foregroundStyle(color)
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("leaf")
    }
}

/// الغلاف وهو ينقلب إلى الأعلى مثل دفتر، فيظهر ظهره بعد منتصف الحركة
struct Flip<Front: View, Back: View>: View, Animatable {
    var angle: Double
    var staysOpen: Bool         // الجواز يبقى مفتوحًا أمامك، والبطاقة يختفي غلافها
    @ViewBuilder var front: Front
    @ViewBuilder var back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        ZStack {
            front.opacity(angle < 90 ? 1 : 0)
            // مرسوم قبل أن يظهر، فلا تتعثر الحركة في منتصفها
            back.scaleEffect(y: -1).opacity(angle < 90 ? 0.001 : 1)
        }
        // ضوء يمر على الغلاف وهو يدور: يلمع قبل أن يقف، ويظلم وراءه
        .overlay {
            let t = min(max(angle, 0), 180) * .pi / 180, lit = max(0, sin(t * 1.6)) * (angle < 90 ? 0.30 : 0), dim = angle < 90 ? 0.20 * sin(t) : 0.34 * sin(t)
            RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous)
                .fill(LinearGradient(colors: [.black.opacity(dim), .white.opacity(lit), .black.opacity(dim * 0.6)], startPoint: .top, endPoint: .bottom))
                .opacity(angle > 0.5 ? 1 : 0)
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.45)
        .opacity(staysOpen ? 1 : 1 - max(0, min(1, (angle - 100) / 70)))
    }
}
