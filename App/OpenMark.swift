import SwiftUI

/// العلامة تحت البطاقة بعد بصمة الوجه: تتحرك لتدعوك إلى السحب. تختارها من الإعدادات
enum MarkStyle: Int, CaseIterable, Identifiable {
    case finger = 10, pocket, cover, light, dial, touch
    var id: Int { rawValue }
    static let store = "mark"
    static let alone = "alone"      // تُفتح الوثيقة وحدها بعد البصمة

    var name: String {
        switch self {
        case .finger: return "إصبع يسحب"
        case .pocket: return "بطاقة من الجيب"
        case .cover: return "غلاف يُفتح"
        case .light: return "ضوء يصعد"
        case .dial: return "قرص الخزنة"
        case .touch: return "لمسة"
        }
    }
}

struct OpenMark: View {
    /// ينظر إلى وجهك، نجح، اسحب لتفتح، لم ينجح، مقفلة
    enum Face { case look, ok, go, no, shut }
    var style: MarkStyle
    var face: Face
    var lift: CGFloat           // من صفر إلى واحد مع سحب الإصبع
    var side: CGFloat = 72      // ضلع المربع الذي تتحرك فيه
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
                SwipeMark(style: style, lift: lift, still: calm || Demo.still).transition(.scale(scale: 0.86).combined(with: .opacity))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    private func ring(_ content: some View, color: Color) -> some View {
        content.foregroundStyle(color).frame(width: 60, height: 60)
            .background(color.opacity(0.10), in: Circle())
            .overlay { Circle().strokeBorder(color, lineWidth: 3.4) }
            .scaleEffect(1 + 0.08 * lift)
    }
}

/// كل العلامات مرقّمة وتتحرك أمامك، تلمس واحدة فتصير علامتك
struct MarkPicker: View {
    @AppStorage(MarkStyle.store) private var mark = MarkStyle.finger
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(Array(MarkStyle.allCases.enumerated()), id: \.element) { i, m in
                let on = mark == m
                Button { mark = m; tap(.light) } label: {
                    VStack(spacing: 8) {
                        OpenMark(style: m, face: .go, lift: 0)
                        Text(digits(i + 1) + ". " + m.name).font(.caption).foregroundStyle(on ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 4)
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
