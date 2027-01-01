import SwiftUI

/// شكل البطاقة: الشكل واللون والرمز والاسم، وتراها تتبدّل أمامك
struct Studio: View {
    @Environment(\.dismiss) private var dismiss
    let given: Doc
    let cover: UIImage?
    /// ما صار، وما كان: فلا نمس إلا ما بدّلته
    let change: (Doc, Doc) -> Void
    @State private var doc: Doc
    @State private var sent: Doc
    @State private var late: Task<Void, Never>?

    init(given: Doc, cover: UIImage?, change: @escaping (Doc, Doc) -> Void) {
        self.given = given
        self.cover = cover
        self.change = change
        _doc = State(initialValue: given)
        _sent = State(initialValue: given)
    }
    private func send() { late?.cancel(); if doc != sent { change(doc, sent); sent = doc } }

    private static let paints: [[Double]] = [[0.43, 0.07, 0.10], [0.10, 0.17, 0.36], [0.04, 0.33, 0.36], [0.08, 0.30, 0.19], [0.31, 0.17, 0.45], [0.87, 0.66, 0.40], [0.89, 0.84, 0.73], [0.16, 0.17, 0.19]]
    private static let marks = ["doc.fill", "atom", "briefcase.fill", "building.2.fill", "building.columns.fill", "graduationcap.fill", "cross.case.fill", "house.fill", "car.fill", "signature", "scalemass.fill", "banknote.fill", "chart.pie.fill", "bolt.fill", "wifi", "shield.fill", "key.fill", "star.fill", "crown.fill", "heart.fill", "globe"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    ZStack { CardFace(doc: doc, cover: cover).id(doc.outfit).transition(.turned) }
                        .shadow(color: .black.opacity(0.28), radius: 14, y: 8)
                        .padding(.horizontal, 20)
                        .accessibilityIdentifier("studio-card")
                    part(L("الشكل")) { shapes }
                    part(L("اللون")) { paints }
                    part(L("الرمز")) { marks }
                    part(L("الاسم على البطاقة")) { names }
                }
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("شكل البطاقة")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() }.fontWeight(.semibold) } }
        }
        // يُحفظ وأنت تختار. الكتابة تنتظر لحظة حتى تنتهي
        .onChange(of: doc) { _, _ in
            late?.cancel()
            late = Task { try? await Task.sleep(for: .seconds(0.4)); if !Task.isCancelled { send() } }
        }
        // التطبيق عرف لونها واسمها وأنت هنا: يظهران، وما بدّلته يبقى
        .onChange(of: given.groomed) { _, _ in
            var d = given
            d.wear(doc, since: sent)
            (doc, sent) = (d, given)
        }
        .onDisappear { send() }
    }

    private func part(_ t: String, @ViewBuilder _ c: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(t).font(.subheadline.weight(.medium)).foregroundStyle(.secondary).padding(.horizontal, 20).accessibilityAddTraits(.isHeader)
            c()
        }
    }
    private func ring(_ on: Bool, _ r: CGFloat) -> some View { RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(on ? Color.accentColor : .clear, lineWidth: 2.5) }

    private var shapes: some View {
        VStack(alignment: .leading, spacing: 18) { ForEach(Array(rows.enumerated()), id: \.offset) { _, s in VStack(alignment: .leading, spacing: 8) { Text(s.0).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).padding(.horizontal, 6); shelf(s.1) } } }
            .padding(.horizontal, 14)
    }
    /// بطاقة المواصلات تجد أغلفتها أولًا
    private var rows: [(String, [Guise])] { let l = Guise.shelves; return doc.kind == .transit ? l.filter { $0.1.contains(.transit) } + l.filter { !$0.1.contains(.transit) } : l }
    private func shelf(_ l: [Guise]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 12) {
            ForEach(l) { g in
                Button { withAnimation { doc.guise = g.rawValue }; Foley.play(Foley.stuff(doc)) } label: {
                    VStack(spacing: 5) {
                        Mini(doc: with(g), cover: g == .seal ? cover : nil).padding(5).overlay { ring(doc.wearing(g), 14) }
                        Text(g.name).font(.footnote.weight(doc.wearing(g) ? .semibold : .regular)).foregroundStyle(doc.wearing(g) ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(Squeeze(by: 0.95))
                .accessibilityLabel(L("شكل %@", g.name)).accessibilityAddTraits(doc.wearing(g) ? .isSelected : []).accessibilityIdentifier("guise-\(g.rawValue)")
            }
        }
    }
    private func with(_ g: Guise) -> Doc { var d = doc; d.guise = g.rawValue; return d }

    private var paints: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                // لونها هي: من صفحتها إن كان فيها لون، وإلا لون الشكل
                dot(auto, on: doc.tint == nil, id: "paint-auto", label: L("من الوثيقة")) { doc.tint = nil }
                Rectangle().fill(.separator).frame(width: 1, height: 26)
                ForEach(Array(Self.paints.enumerated()), id: \.offset) { i, c in dot(c, on: doc.tint == c, id: "paint-\(i)", label: L("لون %@", digits(i + 1))) { doc.tint = c } }
                ColorPicker(L("لون آخر"), selection: Binding(get: { Color(doc.tint ?? auto) }, set: { c in
                    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
                    if UIColor(c).getRed(&r, green: &g, blue: &b, alpha: nil) { doc.tint = [r, g, b].map { min(1, max(0, Double($0))) } }
                }), supportsOpacity: false).labelsHidden().frame(width: 44, height: 44).accessibilityIdentifier("paint-any")
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }
    private var auto: [Double] { var d = doc; d.tint = nil; return d.outfit == .seal ? d.tone : d.paint(d.outfit) }
    private func dot(_ c: [Double], on: Bool, id: String, label: String, pick: @escaping () -> Void) -> some View {
        Button { tap(.light); withAnimation(.easeOut(duration: 0.2)) { pick() } } label: {
            Circle().fill(Color(c)).overlay { Circle().strokeBorder(.primary.opacity(0.16), lineWidth: 0.5) }
                .overlay { if id == "paint-auto" { Image(systemName: "doc.viewfinder").font(.system(size: 13, weight: .semibold)).foregroundStyle(Shade.lum(c) > 0.4 ? .black : .white) } }
                .frame(width: 34, height: 34).padding(5)
                .overlay { Circle().strokeBorder(on ? Color.accentColor : .clear, lineWidth: 2.5) }
                .contentShape(Rectangle())
        }
        .buttonStyle(Squeeze(by: 0.9))
        .accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier(id)
    }

    private var marks: some View {
        let l = Self.marks.contains(doc.sign) ? Self.marks : [doc.sign] + Self.marks
        return ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(l, id: \.self) { m in
                    Button { tap(.light); withAnimation(.easeOut(duration: 0.2)) { doc.mark = m } } label: {
                        Image(systemName: m).font(.system(size: 19, weight: .medium)).foregroundStyle(doc.sign == m ? Color.accentColor : .primary)
                            .frame(width: 50, height: 46)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay { ring(doc.sign == m, 13) }
                    }
                    .buttonStyle(Squeeze(by: 0.92))
                    .accessibilityAddTraits(doc.sign == m ? .isSelected : []).accessibilityIdentifier("mark-" + m)
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 0) {
                TextField(doc.formal, text: Binding(get: { doc.title.isEmpty ? "" : L(doc.title) }, set: { doc.title = $0; doc.titled = $0.isEmpty ? nil : true })).padding(.horizontal, 16).frame(height: 50).accessibilityIdentifier("studio-name")
                Divider().padding(.leading, 16)
                TextField(L(doc.lineName), text: Binding(get: { doc.line ?? "" }, set: { doc.line = $0.isEmpty ? nil : $0 })).padding(.horizontal, 16).frame(height: 50).accessibilityIdentifier("studio-line")
            }
            .panel()
            // ما اقترحه التطبيق، واسم الملف الأول
            let l = (doc.ideas ?? []).filter { $0 != doc.title }
            if !l.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(l, id: \.self) { s in
                            Button { tap(.light); withAnimation { doc.title = s; doc.titled = true } } label: { Text(L(s)).font(.subheadline.weight(.medium)).lineLimit(1).padding(.horizontal, 14).frame(height: 36).background(Color(.secondarySystemGroupedBackground), in: Capsule()) }
                                .buttonStyle(Squeeze(by: 0.95))
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 16)
    }
}

/// غلاف كامل مصغّر: يُرسم على مقاسه ثم يُصغَّر، فتبقى كتابته في أماكنها
private struct Mini: View {
    let doc: Doc
    let cover: UIImage?
    var body: some View {
        Color.clear.aspectRatio(CardFace.ratio, contentMode: .fit)
            .overlay {
                GeometryReader { g in
                    CardFace(doc: doc, cover: cover).frame(width: 361, height: 361 / CardFace.ratio).scaleEffect(g.size.width / 361).frame(width: g.size.width, height: g.size.height)
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
