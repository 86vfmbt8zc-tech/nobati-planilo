import SwiftUI

/// من صنع خزنة: بطاقته كما في موقعه، وأين تجده
struct MakerView: View {
    @Environment(\.openURL) private var openURL
    private struct Way: Identifiable { let id: String; let icon: String; let link: String }
    private let ways = [
        Way(id: "الموقع الشخصي", icon: "globe", link: "https://dh4hr1.com"),
        Way(id: "الظاهري هولدينغز", icon: "building.2", link: "https://dhahriholdings.com"),
        Way(id: "إنستغرام", icon: "camera", link: "https://www.instagram.com/dh4hr1/"),
        Way(id: "راسلني", icon: "envelope", link: "mailto:contact@dhahriholdings.com")
    ]
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                card
                VStack(spacing: 0) {
                    ForEach(Array(ways.enumerated()), id: \.element.id) { i, w in
                        if i > 0 { Divider().padding(.leading, 56) }
                        Button { if let u = URL(string: w.link) { openURL(u) } } label: {
                            HStack(spacing: 14) {
                                Image(systemName: w.icon).foregroundStyle(Color.accentColor).frame(width: 26)
                                Text(w.id)
                                Spacer()
                                Image(systemName: "arrow.up.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .panel()
                Text("خزنة، الإصدار " + ltr(digits(version))).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("المطوّر").navigationBarTitleDisplayMode(.inline)
    }

    private var card: some View {
        Color.clear.aspectRatio(0.86, contentMode: .fit).frame(maxWidth: 340)
            .overlay {
                ZStack(alignment: .bottom) {
                    LinearGradient(colors: [Color(red: 0.13, green: 0.20, blue: 0.62), Ink.royal, Color(red: 0.03, green: 0.05, blue: 0.22)], startPoint: .top, endPoint: .bottom)
                    Guilloche(color: Ink.gilt.opacity(0.16), petals: 12, middle: UnitPoint(x: 0.5, y: 0.42), size: 0.56)
                    Image("Amine").resizable().scaledToFit()
                    LinearGradient(colors: [.clear, Color(red: 0.03, green: 0.05, blue: 0.20).opacity(0.94)], startPoint: UnitPoint(x: 0.5, y: 0.56), endPoint: UnitPoint(x: 0.5, y: 0.90))
                    Glow(lines: false)
                    VStack(spacing: 5) {
                        Text("أمين الظاهري").font(.kufi(32, relativeTo: .title)).foregroundStyle(Ink.gilt)
                        Text("مهندس برمجيات").font(.headline).foregroundStyle(.white)
                        Text("المؤسّس والمدير التنفيذي، الظاهري هولدينغز").font(.footnote).foregroundStyle(.white.opacity(0.78))
                    }
                    .multilineTextAlignment(.center).padding(.horizontal, 16).padding(.bottom, 22)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Ink.gilt.opacity(0.55), lineWidth: 1) }
            .shadow(color: .black.opacity(0.22), radius: 18, y: 10)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .combine).accessibilityIdentifier("maker")
    }
}

/// صفّه في آخر الإعدادات
struct MakerRow: View {
    var body: some View {
        HStack(spacing: 14) {
            Image("Amine").resizable().scaledToFill().frame(width: 52, height: 52, alignment: .top)
                .background(Ink.royal).clipShape(Circle())
                .overlay { Circle().strokeBorder(Ink.gilt.opacity(0.8), lineWidth: 1.2) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("هذا التطبيق من المطوّر أمين").font(.body.weight(.medium))
                Text("مهندس برمجيات").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
