import SwiftUI

extension Doc {
    /// غلاف الجواز التونسي المرفق مع التطبيق، ما لم تضع صورة غلافك
    var bundledCover: String? { kind == .passport && isTunisian ? "TunisiaPassport" : nil }
    private var isTunisian: Bool {
        let c = country.trimmingCharacters(in: .whitespaces).lowercased()
        return c.isEmpty || c.contains("تونس") || c.hasPrefix("tun")
    }
}

/// زخرفة الوثائق: خطوط متداخلة مثل التي تُطبع على أوراق الهوية
struct Guilloche: View {
    var color: Color
    var petals = 9.0
    var body: some View {
        Canvas { g, s in
            let r = max(s.width, s.height) * 0.62
            let c = CGPoint(x: s.width * 0.22, y: s.height * 0.95)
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

struct CardFace: View {
    static let ratio: CGFloat = 1.586      // مقاس بطاقات الهوية والبنك
    static let corner: CGFloat = 13
    let doc: Doc
    var cover: UIImage?

    var body: some View {
        Color.clear
            .aspectRatio(CardFace.ratio, contentMode: .fit)
            .overlay { art }
            .overlay(alignment: .top) { warning }
            .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([doc.name, doc.validity?.text ?? "", doc.sensitive ? "مقفلة" : ""].filter { !$0.isEmpty }.joined(separator: "، "))
    }

    private var amber: Color { Color(red: 1, green: 0.80, blue: 0.45) }
    private var isPicture: Bool { cover != nil || doc.bundledCover != nil }

    @ViewBuilder private var art: some View {
        if let cover {
            Image(uiImage: cover).resizable().scaledToFill()
        } else if let n = doc.bundledCover {
            Image(n).resizable().scaledToFill()
        } else {
            ZStack {
                doc.color
                LinearGradient(colors: [.white.opacity(0.13), .clear, .black.opacity(0.16)], startPoint: .top, endPoint: .bottom)
                Guilloche(color: .white.opacity(0.10), petals: Double(5 + doc.kind.name.count))
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        Text(doc.name).font(.kufi(21)).lineLimit(1)
                        Spacer(minLength: 8)
                        if doc.validity?.warn == true { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 16)).foregroundStyle(amber) }
                        Image(systemName: doc.kind.icon).font(.system(size: 19, weight: .medium)).opacity(0.85)
                    }
                    .frame(height: 52)
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 3) {
                            if !doc.holder.isEmpty { Text(doc.holder).font(.subheadline.weight(.medium)).lineLimit(1) }
                            Text(doc.validity?.text ?? doc.kind.name)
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

    /// على الأغلفة المصوّرة: لا نكتب شيئًا إلا إذا اقترب انتهاء الصلاحية
    @ViewBuilder private var warning: some View {
        if isPicture, let v = doc.validity, v.warn {
            Label(v.text, systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Ink.gilt, in: Capsule())
                .padding(.top, 14)
                .offset(x: 34)
        }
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
            back.scaleEffect(y: -1).opacity(angle < 90 ? 0 : 1)
        }
        .overlay {
            RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous)
                .fill(.black.opacity(0.32 * sin(min(max(angle, 0), 180) * .pi / 180)))
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.45)
        .opacity(staysOpen ? 1 : 1 - max(0, min(1, (angle - 100) / 70)))
    }
}

/// العلامة تحت البطاقة: جواز صغير داخل دائرة، ثم صح بعد بصمة الوجه
struct OpenMark: View {
    var kind: DocKind
    var done: Bool
    var lift: CGFloat           // من صفر إلى واحد مع سحب الإصبع
    var body: some View {
        ZStack {
            Circle().fill(Color.accentColor.opacity(0.10))
            if done {
                Image(systemName: "checkmark").font(.system(size: 24, weight: .bold)).transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color(.systemBackground))
                    .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(lineWidth: 2.4) }
                    .overlay { Image(systemName: kind.icon).font(.system(size: 14, weight: .semibold)).offset(y: -4) }
                    .frame(width: 30, height: 42)
                    .offset(y: 11 - 9 * lift)
                    .transition(.opacity)
            }
        }
        .frame(width: 58, height: 58)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(lineWidth: 3.4) }
        .foregroundStyle(done ? Color.green : Color.accentColor)
        .accessibilityHidden(true)
    }
}
