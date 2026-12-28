import SwiftUI

// زجاج النظام السائل. من iOS 26 وما بعده هو زجاج أبل نفسه، فيتبع تحديثات النظام وشريط شفافية الزجاج في iOS 27 وحده.
// وعلى الأنظمة الأقدم يبقى الشكل السابق كما كان.
// البطاقات والصفحات محتوى، فلا زجاج عليها. الزجاج لما يُلمس فوقها.

extension View {
    /// زر ثانوي
    @ViewBuilder func glassy(_ shape: ButtonBorderShape = .capsule) -> some View {
        if #available(iOS 26.0, *) { buttonStyle(.glass).buttonBorderShape(shape) }
        else { buttonStyle(.bordered).buttonBorderShape(shape == .capsule ? .roundedRectangle(radius: 14) : shape) }
    }

    /// الزر الأهم في الشاشة
    @ViewBuilder func glassyMain() -> some View {
        if #available(iOS 26.0, *) { buttonStyle(.glassProminent).buttonBorderShape(.capsule).foregroundStyle(Color(.systemBackground)) }
        else { buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 15)).foregroundStyle(Color(.systemBackground)) }
    }

    /// شريط أو بلاطة تُلمس. بلون أو بلا لون
    @ViewBuilder func glassTile(_ tint: Color? = nil, radius: CGFloat = 26, old: CGFloat = 18) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(tint.map { .regular.tint($0).interactive() } ?? .regular.interactive(), in: .rect(cornerRadius: radius, style: .continuous))
        } else {
            background(tint ?? Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: old, style: .continuous))
        }
    }

    /// شريط ملوّن في القائمة. لون صلب لا زجاج: الزجاج يعيد حساب ما خلفه مع كل حركة تمرير، وتحت لون غامق لا يُرى فرقه
    func slab(_ tint: Color) -> some View {
        background {
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(tint)
                .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 0.7) }
        }
    }

    /// لوح ثابت فوق المحتوى: الانتظار، ومعلومات الوثيقة فوق خلفيتها المصنفرة
    @ViewBuilder func glassPlate(radius: CGFloat = 26, old: CGFloat = 18, solid: Bool = false) -> some View {
        if #available(iOS 26.0, *) { glassEffect(.regular, in: .rect(cornerRadius: radius, style: .continuous)) }
        else if solid { background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: old, style: .continuous)) }
        else { background(.regularMaterial, in: RoundedRectangle(cornerRadius: old, style: .continuous)) }
    }

    /// مجموعة صفوف على خلفية الشاشة، باستدارة قوائم النظام
    func panel(_ old: CGFloat = 16) -> some View {
        var r = old
        if #available(iOS 26.0, *) { r = 26 }
        return background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: r, style: .continuous))
    }

    /// زر عائم أسفل الشاشة، والمحتوى يذوب تحته
    @ViewBuilder func bottomButton(@ViewBuilder _ content: () -> some View) -> some View {
        if #available(iOS 26.0, *) { safeAreaBar(edge: .bottom, content: content).scrollEdgeEffectStyle(.soft, for: .bottom) }
        else { safeAreaInset(edge: .bottom, content: content) }
    }
}

/// زجاج متجاور يُرسم معًا، فيتجاوب بعضه مع بعض
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 6
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer(spacing: spacing) { content } } else { content }
    }
}
