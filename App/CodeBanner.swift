import SwiftUI

/// بانر المبرمج: معلومات الورقة تُكتب أمامك كأنها برنامج، وتحتها تعريف هندسة البرمجيات بمراحلها
struct CodeBanner: View {
    let doc: Doc
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var typed = 0
    @State private var stage = -1

    private static let gold = Color(red: 0.95, green: 0.78, blue: 0.42), sky = Color(red: 0.56, green: 0.70, blue: 1), mint = Color(red: 0.48, green: 0.86, blue: 0.74), dim = Color.white.opacity(0.55)

    /// كل سطر كلمات بألوانها. ليس فيها إلا ما في الوثيقة
    private var lines: [[(String, Color)]] {
        var l: [[(String, Color)]] = [[(L("مهندس") + " ", Self.gold), ("{", Self.dim)]]
        func row(_ k: String, _ v: String) { l.append([("    " + k, Self.sky), (": ", Self.dim), ("«" + v + "»", Self.mint)]) }
        if !doc.holder.isEmpty { row(L("الاسم"), doc.holder) }
        row(L("المجال"), L("هندسة البرمجيات"))
        if let s = doc.fact(Breed.school)?.value { row(L("المعهد"), s) }
        if let a = doc.fact("البداية")?.day { row(L("منذ"), dateText(a)) }
        for d in doc.duties.prefix(3) { row(L("يعمل"), d) }
        l.append([("}", Self.dim)])
        return l
    }
    private var total: Int { lines.reduce(0) { $0 + $1.reduce(0) { $0 + $1.0.count } } }

    var body: some View {
        VStack(spacing: 0) {
            screen
            meaning
        }
        .background(LinearGradient(colors: [Color(red: 0.10, green: 0.16, blue: 0.52), Color(red: 0.03, green: 0.05, blue: 0.20)], startPoint: .topTrailing, endPoint: .bottomLeading))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Ink.gilt.opacity(0.35), lineWidth: 1) }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine).accessibilityIdentifier("code-banner")
        .task {
            guard !calm, !Demo.still else { typed = total; stage = 4; return }
            try? await Task.sleep(for: .seconds(0.35))
            while typed < total, !Task.isCancelled { typed = min(total, typed + 2); try? await Task.sleep(for: .milliseconds(24)) }
            for i in 0..<5 { try? await Task.sleep(for: .seconds(0.16)); withAnimation(.spring(duration: 0.4, bounce: 0.35)) { stage = i } }
        }
    }

    private var screen: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([Color(red: 0.72, green: 0.12, blue: 0.18), Self.gold, Self.mint], id: \.self) { Circle().fill($0).frame(width: 9, height: 9) }
                Spacer()
                Text(L("هندسة البرمجيات")).font(.footnote.weight(.semibold)).foregroundStyle(Ink.gilt)
            }
            .padding(.horizontal, 16).frame(height: 38).background(.white.opacity(0.06))
            // المكان محجوز كله من البداية، فلا تقفز الصفحة والكتابة تظهر
            ZStack(alignment: .topLeading) {
                code(total).opacity(0)
                code(typed)
            }
            .padding(16)
        }
        .background(.black.opacity(0.42))
    }
    private func code(_ n: Int) -> some View {
        var left = n
        let all = lines
        return VStack(alignment: .leading, spacing: 7) {
            ForEach(Array(all.enumerated()), id: \.offset) { i, words in
                let t = words.reduce(Text(verbatim: "")) { out, w in
                    let take = max(0, min(left, w.0.count))
                    left -= take
                    return out + Text(verbatim: String(w.0.prefix(take))).foregroundColor(w.1)
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(digits(i + 1)).font(.caption2).foregroundStyle(.white.opacity(0.3)).monospacedDigit().frame(width: 16, alignment: .trailing)
                    (t + Text(verbatim: left == 0 && n < total && n > 0 ? "▏" : "").foregroundColor(Self.gold)).font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var meaning: some View {
        let steps = [(L("فهم"), "lightbulb.fill"), (L("تصميم"), "pencil.and.ruler.fill"), (L("كتابة"), "chevron.left.forwardslash.chevron.right"), (L("اختبار"), "checklist"), (L("صيانة"), "wrench.and.screwdriver.fill")]
        return VStack(alignment: .leading, spacing: 14) {
            Text(L("تحويل الفكرة إلى برنامج يعمل ويبقى يعمل: نفهم الحاجة، ونصمم الحل، ثم نكتبه ونختبره ونصونه.")).font(.subheadline).foregroundStyle(.white.opacity(0.82))
            HStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    VStack(spacing: 6) {
                        Image(systemName: s.1).font(.system(size: 14, weight: .semibold)).foregroundStyle(stage >= i ? Color(red: 0.05, green: 0.08, blue: 0.28) : .white.opacity(0.5))
                            .frame(width: 38, height: 38).background(stage >= i ? AnyShapeStyle(GuiseFace.gold) : AnyShapeStyle(.white.opacity(0.10)), in: Circle())
                        Text(s.0).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(stage >= i ? 0.95 : 0.5)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
    }
}
