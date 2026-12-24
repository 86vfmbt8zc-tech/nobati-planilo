import SwiftUI

/// العلامة تحت البطاقة. تختارها من الإعدادات
enum MarkStyle: Int, CaseIterable, Identifiable {
    case face = 1, faceRing, lock, arrows, touch, card, key, shield, book
    var id: Int { rawValue }
    static let store = "mark"
    static let alone = "alone"      // تُفتح الوثيقة وحدها بعد البصمة
    /// العلامة الآن تدعوك إلى السحب بعد نجاح البصمة، فلا معنى لوجه فيها
    static let choices: [MarkStyle] = [.touch, .arrows, .card, .book, .key, .lock, .shield]
    var swipe: MarkStyle { Self.choices.contains(self) ? self : .touch }

    var name: String {
        switch self {
        case .face: return "بصمة الوجه"
        case .faceRing: return "وجه في دائرة"
        case .lock: return "قفل"
        case .arrows: return "سهمان"
        case .touch: return "إصبع يسحب"
        case .card: return "بطاقة هوية"
        case .key: return "مفتاح"
        case .shield: return "درع"
        case .book: return "دفتر"
        }
    }
    var symbol: String {
        switch self {
        case .face, .faceRing: return "faceid"
        case .lock: return "lock.fill"
        case .arrows: return "chevron.up"
        case .touch: return "hand.draw.fill"
        case .card: return "person.text.rectangle.fill"
        case .key: return "key.fill"
        case .shield: return "lock.shield.fill"
        case .book: return "text.book.closed.fill"
        }
    }
}

struct OpenMark: View {
    /// ينظر إلى وجهك، نجح، اسحب لتفتح، لم ينجح، مقفلة
    enum Face { case look, ok, go, no, shut }
    var style: MarkStyle
    var face: Face
    var lift: CGFloat           // من صفر إلى واحد مع سحب الإصبع
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shake = 0

    var body: some View {
        ZStack {
            switch face {
            case .look:
                Image(systemName: "faceid").font(.system(size: 54, weight: .light)).foregroundStyle(Color.accentColor)
                    .symbolEffect(.pulse, options: .repeating, isActive: !calm && !Demo.on).transition(.opacity)
            case .ok:
                ring(Image(systemName: "checkmark").font(.system(size: 25, weight: .bold)), color: .green).transition(.scale(scale: 0.6).combined(with: .opacity))
            case .no:
                ring(Image(systemName: "xmark").font(.system(size: 24, weight: .bold)), color: .red).transition(.scale(scale: 0.6).combined(with: .opacity))
                    .keyframeAnimator(initialValue: CGFloat(0), trigger: shake) { v, x in v.offset(x: x) } keyframes: { _ in
                        KeyframeTrack { CubicKeyframe(-9, duration: 0.08); CubicKeyframe(8, duration: 0.09); CubicKeyframe(-5, duration: 0.09); CubicKeyframe(0, duration: 0.1) }
                    }
                    .onAppear { if !calm { shake += 1 } }
            case .shut:
                ring(Image(systemName: "lock.fill").font(.system(size: 24, weight: .semibold)), color: .accentColor).transition(.opacity)
            case .go:
                mark.transition(.opacity)
            }
        }
        .frame(width: 66, height: 66)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var mark: some View {
        switch style.swipe {
        case .arrows:
            // سهمان يصعدان بالتناوب، مثل دعوة للسحب
            if calm || Demo.on { chevrons(lit: 2) } else {
                PhaseAnimator([0, 1, 2]) { chevrons(lit: $0) } animation: { _ in .easeInOut(duration: 0.45) }
            }
        case .face, .faceRing, .touch, .key, .shield, .book:
            // ترتفع قليلًا وتعود، تدلّك على السحب
            let hand = Image(systemName: style.swipe.symbol).font(.system(size: 46, weight: .regular)).symbolRenderingMode(.hierarchical).foregroundStyle(Color.accentColor).offset(y: -6 * lift)
            if calm || Demo.on { hand } else {
                PhaseAnimator([0, -9]) { y in hand.offset(y: y) } animation: { _ in .easeInOut(duration: 0.7) }
            }
        case .lock, .card:
            Image(systemName: style.symbol).font(.system(size: style == .lock ? 26 : 24, weight: .semibold))
                .foregroundStyle(Color(.systemBackground)).frame(width: 60, height: 60).background(Color.accentColor, in: Circle()).scaleEffect(1 + 0.08 * lift)
        }
    }

    private func chevrons(lit: Int) -> some View {
        VStack(spacing: -4) {
            Image(systemName: "chevron.up").opacity(lit == 2 ? 1 : 0.35)
            Image(systemName: "chevron.up").opacity(lit == 1 ? 1 : 0.35)
        }
        .font(.system(size: 34, weight: .semibold)).foregroundStyle(Color.accentColor)
    }

    private func ring(_ content: some View, color: Color) -> some View {
        content.foregroundStyle(color).frame(width: 60, height: 60)
            .background(color.opacity(0.10), in: Circle())
            .overlay { Circle().strokeBorder(color, lineWidth: 3.4) }
            .scaleEffect(1 + 0.08 * lift)
    }
}

/// كل العلامات مرقّمة، تلمس واحدة فتصير علامتك
struct MarkPicker: View {
    @AppStorage(MarkStyle.store) private var mark = MarkStyle.touch
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(Array(MarkStyle.choices.enumerated()), id: \.element) { i, m in
                let on = mark.swipe == m
                Button { mark = m; tap(.light) } label: {
                    VStack(spacing: 8) {
                        OpenMark(style: m, face: .go, lift: 0)
                        Text(digits(i + 1) + ". " + m.name).font(.caption).foregroundStyle(on ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? Color.accentColor.opacity(0.12) : Color(.tertiarySystemFill).opacity(0.5)) }
                    .overlay { if on { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 2) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(m.name).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}
