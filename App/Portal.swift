import SwiftUI

// قطع صفحة الإعدادات: الرأس، والشريط المتحرك، والتبويبات، والمربعات، وصفحات الشرح

/// بطاقة في الشريط. كلها من صنع أمين، ولا شعار هنا لجهة حقيقية
private struct House: Identifiable {
    let id: String, name: String, line: String, top: Color, low: Color
    static func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
    static var all: [House] { [
        House(id: "HouseMinistry", name: L("وزارة البرمجة والتعريب"), line: L("برامج تتكلم العربية"), top: c(18, 104, 76), low: c(7, 56, 42)),
        House(id: "HouseHolding", name: L("الظاهري هولدينغز"), line: L("سيارات، عقارات، أصول رقمية"), top: c(31, 53, 154), low: c(15, 26, 98)),
        House(id: "HouseAlpha", name: L("ألفا"), line: L("تطبيقات صُنعت باليد"), top: c(142, 22, 28), low: c(77, 3, 7)),
        House(id: "HouseMiqat", name: L("ميقات"), line: L("نوبات العمل والراتب"), top: c(19, 105, 126), low: c(8, 53, 67)),
        House(id: "HouseHisn", name: L("حصن"), line: L("الحاسوب من هاتفك"), top: c(96, 64, 38), low: c(44, 28, 16))
    ] }
}

/// الشريط: البطاقات تمر من اليسار إلى اليمين بلا توقف. البطاقات نفسها لا يُعاد رسمها، يتغيّر مكانها فقط
struct Ribbon: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @State private var began = Date()
    private static let wide: CGFloat = 268, gap: CGFloat = 10, speed = 30.0

    var body: some View {
        Color(.secondarySystemGroupedBackground).frame(height: 112)
            .overlay(alignment: .leading) {
                TimelineView(.animation(paused: calm || Demo.still || phase != .active)) { t in
                    Lane().equatable().offset(x: place(t.date))
                }
            }
            .environment(\.layoutDirection, .leftToRight)       // المكان يُحسب من اليسار، والنص داخل البطاقة من اليمين
            .clipped()
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(House.all.map(\.name).joined(separator: L("، "))).accessibilityIdentifier("ribbon")
    }
    private func place(_ d: Date) -> CGFloat {
        let lap = Double(Self.wide + Self.gap) * Double(House.all.count)
        return CGFloat(20 - 2 * lap + (max(0, d.timeIntervalSince(began)) * Self.speed).truncatingRemainder(dividingBy: lap))
    }

    private struct Lane: View, Equatable {
        nonisolated static func == (a: Lane, b: Lane) -> Bool { true }
        var body: some View {
            HStack(spacing: Ribbon.gap) {
                ForEach(0..<3, id: \.self) { _ in ForEach(House.all) { card($0) } }
            }
            .fixedSize()
        }
        private func card(_ h: House) -> some View {
            HStack(spacing: 11) {
                Image(h.id).resizable().frame(width: 62, height: 62)
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.name).font(Lingo.arabic ? .headline : .subheadline.weight(.semibold)).lineLimit(Lingo.arabic ? 1 : 2)
                    Text(h.line).font(.footnote).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                }
                .minimumScaleFactor(0.62)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white).padding(.horizontal, 12)
            .frame(width: Ribbon.wide, height: 86)
            .background(LinearGradient(colors: [h.top, h.low], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Ink.gilt.opacity(0.4), lineWidth: 1) }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .environment(\.layoutDirection, Lingo.flow)
        }
    }
}

/// قماش أحمر يمتد إلى أعلى الشاشة وراء زر «تم»، وعليه الشعار
struct PortalHead: View {
    var body: some View {
        VStack(spacing: 1) {
            Image("Crest").resizable().scaledToFit().frame(width: 112, height: 112).accessibilityHidden(true)
            Text(L("خزنة")).font(.kufi(32, relativeTo: .title)).foregroundStyle(Ink.gilt)
            Text(L("الخدمات والإعدادات")).font(.subheadline).foregroundStyle(.white.opacity(0.9))
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .frame(maxWidth: .infinity).padding(.top, -38).padding(.bottom, 18)
        .background {
            Color.clear.overlay { Image("Cloth").resizable().scaledToFill() }
                .overlay { LinearGradient(colors: [.clear, .black.opacity(0.22)], startPoint: .center, endPoint: .bottom) }
                .clipped().padding(.top, -640)
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.gilt).frame(height: 2) }
        .accessibilityElement(children: .combine)
    }
}

enum PortalPart: String, CaseIterable { case services = "الخدمات", copies = "النسخ", tastes = "التفضيلات", about = "عن خزنة" }

/// التبويبات تحت الشريط، والخط الأحمر ينزلق إلى ما اخترته
struct PortalTabs: View {
    @Binding var part: PortalPart
    @Namespace private var line
    var body: some View {
        HStack(spacing: 0) {
            ForEach(PortalPart.allCases, id: \.self) { p in
                let on = p == part
                Button { tap(.light); withAnimation(.snappy(duration: 0.28)) { part = p } } label: {
                    Text(L(p.rawValue)).fontWeight(on ? .semibold : .regular).foregroundStyle(on ? .primary : .secondary)
                        .lineLimit(1).minimumScaleFactor(0.65)
                        .padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 46)
                        .overlay(alignment: .bottom) { if on { Capsule().fill(Color.accentColor).frame(height: 3).padding(.horizontal, 12).matchedGeometryEffect(id: "line", in: line) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("part-\(p)").accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(alignment: .bottom) { Divider() }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

struct PortalPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.55 : 1).animation(.easeOut(duration: 0.15), value: configuration.isPressed) }
}

struct PortalBadge: View {
    let icon: String
    var body: some View {
        Image(systemName: icon).font(.system(size: 19, weight: .medium)).foregroundStyle(Color.accentColor)
            .frame(width: 40, height: 40).background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// صف في مجموعة
struct PortalRow<Tail: View>: View {
    let icon: String, title: String
    @ViewBuilder var tail: Tail
    var body: some View {
        HStack(spacing: 13) { PortalBadge(icon: icon); Text(title).multilineTextAlignment(.leading); Spacer(minLength: 8); tail }
            .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 60).contentShape(Rectangle())
    }
}

struct PortalMore: View { var body: some View { Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) } }

/// مربع خدمة يفتح صفحتها
struct PortalTile<Page: View>: View {
    let icon: String, title: String, line: String
    var tint: Color = .secondary
    @ViewBuilder var page: () -> Page
    var body: some View {
        NavigationLink(destination: page) {
            VStack(alignment: .leading, spacing: 2) {
                PortalBadge(icon: icon).padding(.bottom, 9)
                Text(title).font(.headline)
                Text(line).font(.subheadline).foregroundStyle(tint)
            }
            .multilineTextAlignment(.leading).padding(15)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).panel().contentShape(Rectangle())
        }
        .buttonStyle(PortalPress())
    }
}

/// خطوات خدمة واحدة، مرقّمة
struct GuidePage: View {
    let title: String, steps: [String], foot: String
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, t in
                        if i > 0 { Divider().padding(.leading, 60) }
                        HStack(alignment: .top, spacing: 14) {
                            Text(digits(i + 1)).font(.headline).foregroundStyle(Color.accentColor).frame(width: 32, height: 32).background(Color.accentColor.opacity(0.10), in: Circle())
                            Text(t).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4)
                        }
                        .padding(14).accessibilityElement(children: .combine)
                    }
                }
                .panel()
                Text(foot).font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 14)
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("guide")
    }
}

/// كل مقاسات الأداة كما ستظهر، واحدة تحت واحدة
struct WidgetPage: View {
    let data: Summary
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Text(L("اضغط مطوّلًا على الشاشة الرئيسية أو شاشة القفل، ثم أضف أداة واختر خزنة. تعرض الأسماء والتواريخ فقط.")).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                named(L("متوسطة")) { tile(SummaryView(data: data, now: Date(), wide: true), 330, 158) }
                named(L("كبيرة")) { tile(SummaryLarge(data: data, now: Date()), 330, 330) }
                named(L("صغيرة")) { tile(SummaryView(data: data, now: Date(), wide: false), 158, 158) }
                named(L("شاشة القفل")) {
                    HStack(spacing: 14) {
                        SummaryLockRound(data: data, now: Date()).frame(width: 62, height: 62)
                        SummaryLockWide(data: data, now: Date()).frame(width: 160)
                    }
                    .padding(14).foregroundStyle(.white).tint(.white).environment(\.colorScheme, .dark)
                    .background(Color(white: 0.16), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("أداة الشاشة")).navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("widget-preview")
    }
    private func named(_ name: String, @ViewBuilder _ v: () -> some View) -> some View {
        VStack(spacing: 9) { v(); Text(name).font(.footnote).foregroundStyle(.secondary) }
    }
    private func tile(_ v: some View, _ w: CGFloat, _ h: CGFloat) -> some View {
        v.padding(17).frame(width: w, height: h).background { SummaryView.ground }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

extension View {
    /// الرأس يصل إلى أعلى الورقة، فلا يذوب تحت الشريط العلوي
    @ViewBuilder func headless() -> some View {
        if #available(iOS 26.0, *) { toolbarBackground(.hidden, for: .navigationBar).scrollEdgeEffectHidden(true, for: .top) }
        else { toolbarBackground(.hidden, for: .navigationBar) }
    }
}
