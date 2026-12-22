import SwiftUI

/// العلامة تحت البطاقة. تختارها من الإعدادات
enum MarkStyle: Int, CaseIterable, Identifiable {
    case face = 1, faceRing, lock, arrows, touch, card, key, shield, book
    var id: Int { rawValue }
    static let store = "mark"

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
    var style: MarkStyle
    var done: Bool
    var lift: CGFloat           // من صفر إلى واحد مع سحب الإصبع
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        ZStack {
            if done { ring(Image(systemName: "checkmark").font(.system(size: 25, weight: .bold)), color: .green).transition(.scale(scale: 0.6).combined(with: .opacity)) }
            else { mark.transition(.opacity) }
        }
        .frame(width: 66, height: 66)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var mark: some View {
        switch style {
        case .face:
            Image(systemName: style.symbol).font(.system(size: 54, weight: .light)).foregroundStyle(Color.accentColor).scaleEffect(1 + 0.08 * lift)
        case .faceRing:
            ring(Image(systemName: style.symbol).font(.system(size: 30, weight: .regular)), color: .accentColor)
        case .arrows:
            // سهمان يصعدان بالتناوب، مثل دعوة للسحب
            if calm || Demo.on { chevrons(lit: 2) } else {
                PhaseAnimator([0, 1, 2]) { chevrons(lit: $0) } animation: { _ in .easeInOut(duration: 0.45) }
            }
        case .touch, .key, .shield, .book:
            Image(systemName: style.symbol).font(.system(size: 46, weight: .regular)).symbolRenderingMode(.hierarchical).foregroundStyle(Color.accentColor).offset(y: -6 * lift)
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
    @AppStorage(MarkStyle.store) private var mark = MarkStyle.face
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(MarkStyle.allCases) { m in
                Button { mark = m; tap(.light) } label: {
                    VStack(spacing: 8) {
                        OpenMark(style: m, done: false, lift: 0)
                        Text(digits(m.rawValue) + ". " + m.name).font(.caption).foregroundStyle(mark == m ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(mark == m ? Color.accentColor.opacity(0.12) : Color(.tertiarySystemFill).opacity(0.5)) }
                    .overlay { if mark == m { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 2) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(m.name).accessibilityAddTraits(mark == m ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}
