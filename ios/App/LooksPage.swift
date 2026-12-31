import SwiftUI

// شكل البطاقات. لكل نوع من الأيام شكله ولونه، وما تختاره يظهر أمامك في لحظته

struct LooksPage: View {
    let kind: DayKind
    static var title: String { tr("شكل البطاقات", "Card style", "Kartenstil", "Stile delle schede") }
    var body: some View { Leaf(title: Self.title) { LooksBody(kind: kind) } }
}

struct LooksBody: View {
    @State var kind: DayKind
    @ObservedObject private var looks = Looks.shared
    @EnvironmentObject private var store: Store
    @Namespace private var ring

    /// يوم من هذا النوع: من جدولك إن وُجد، وإلا يوم نموذجي
    private func sample(_ k: DayKind) -> DayPlan {
        if let p = store.coming().first(where: { $0.kind == k && !rome.isDateInToday($0.date) }) { return p }
        var day = rome.date(byAdding: .day, value: 1, to: rome.startOfDay(for: Date()))!
        while isHoliday(day) != (k == .holiday) { day = rome.date(byAdding: .day, value: 1, to: day)! }
        func iv(_ a: String, _ b: String) -> Interval { Interval(start: DayPlan.time(a, on: day)!, end: DayPlan.time(b, on: day)!, text: twelveHour(a) + " - " + twelveHour(b)) }
        let m = iv("07:40", "12:10"), e = iv("18:15", "22:15")
        return DayPlan(raw: RemoteDay(date: "-", off: k == .rest, times: nil), date: day, intervals: k == .rest ? [] : k == .morning ? [m] : k == .evening ? [e] : [m, e])
    }

    var body: some View {
        let g = looks[kind], p = sample(kind)
        GeometryReader { geo in
            let w = geo.size.width - 40, small = (geo.size.width - 40 - 24) / 3
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(DayKind.allCases) { k in
                                let on = k == kind
                                Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.snappy(duration: 0.3)) { kind = k } } label: {
                                    Text(k.name).font(.subheadline.weight(on ? .semibold : .regular)).foregroundStyle(on ? Ink.gilt : .primary).padding(.horizontal, 15).frame(height: 38)
                                        .background { if on { Capsule().fill(Hue.petrol.tone.top.color).matchedGeometryEffect(id: "kind", in: ring) } else { Capsule().fill(Color(.secondarySystemGroupedBackground)) } }
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("kind-" + k.rawValue).accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .padding(.horizontal, -20)

                    // تنقلب إلى شكلها الجديد
                    DayFace(info: CardInfo(p, guise: g), width: w, live: true)
                        .shadow(color: .black.opacity(0.28), radius: 14, y: 8)
                        .id("\(kind.rawValue)-\(g.look.rawValue)-\(g.hue?.rawValue ?? -1)")
                        .transition(.asymmetric(insertion: .modifier(active: Tip(angle: 88), identity: Tip(angle: 0)).animation(.spring(duration: 0.36, bounce: 0.18).delay(0.13)), removal: .modifier(active: Tip(angle: -88), identity: Tip(angle: 0)).animation(.easeIn(duration: 0.14))))

                    Heading(tr("الشكل", "Style", "Stil", "Stile"))
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(small), spacing: 12), count: 3), spacing: 14) {
                        ForEach(Look.allCases) { l in
                            let on = l == g.look
                            Button { pick(Guise(look: l, hue: g.hue)) } label: {
                                VStack(spacing: 7) {
                                    DayFace(info: CardInfo(p, guise: Guise(look: l, hue: g.hue)), width: 330).drawingGroup()
                                        .scaleEffect(small / 330).frame(width: small, height: DayFace.tall(small))
                                        .overlay { if on { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color(hex: 0xC9A95A), lineWidth: 2.5).padding(-4.5) } }
                                    Text(l.name).font(.footnote.weight(on ? .semibold : .regular)).foregroundStyle(on ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.7)
                                }
                            }
                            .buttonStyle(Squeeze(by: 0.94)).accessibilityLabel(l.name).accessibilityIdentifier("look-\(l.rawValue)").accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }

                    if g.look.tinted {
                        Heading(tr("اللون", "Colour", "Farbe", "Colore"))
                        HStack(spacing: 14) {
                            dot(nil, g)
                            Rectangle().fill(Color(.separator)).frame(width: 1, height: 34)
                            ForEach(Hue.allCases) { h in dot(h, g) }
                        }
                        .frame(maxWidth: .infinity)
                    }

                    Button { looks.same(as: g); haptic(.success) } label: {
                        Text(tr("استعمله لكل الأيام", "Use it for every day", "Für alle Tage verwenden", "Usalo per tutti i giorni")).font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .glassy().accessibilityIdentifier("look-all")
                    Text(tr("لكل نوع من الأيام شكله وحده. تغيير بطاقة الصباح لا يمس بطاقة المساء.", "Each kind of day keeps its own style. Changing the morning card leaves the evening one alone.", "Jede Tagesart behält ihren eigenen Stil. Änderst du die Frühschicht, bleibt die Spätschicht, wie sie ist.", "Ogni tipo di giornata ha il suo stile. Se cambi quella del mattino, quella della sera resta com'è."))
                        .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 6)
                }
                .padding(20)
            }
        }
    }

    private func pick(_ g: Guise) {
        guard looks[kind] != g else { return }
        tap()
        withAnimation { looks[kind] = g }
    }

    private func dot(_ h: Hue?, _ g: Guise) -> some View {
        let on = g.hue == h, a = h?.tone ?? kind.heaven.0, b = h?.tone ?? kind.heaven.1
        return Button { pick(Guise(look: g.look, hue: h)) } label: {
            Circle().fill(LinearGradient(colors: [a.top.mix(a.low, 0.22).color, b.top.color], startPoint: .leading, endPoint: .trailing))
                .overlay { if h == nil { Image(systemName: "sun.horizon.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.gilt) } }
                .frame(width: 38, height: 38)
                .overlay { if on { Circle().strokeBorder(Color(hex: 0xC9A95A), lineWidth: 2.5).padding(-5) } }
        }
        .buttonStyle(Squeeze(by: 0.88))
        .accessibilityLabel(h?.name ?? tr("لون اليوم", "The day's colour", "Farbe des Tages", "Colore del giorno"))
        .accessibilityIdentifier("hue-\(h?.rawValue ?? -1)").accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct Tip: ViewModifier {
    let angle: Double
    func body(content: Content) -> some View { content.rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45).opacity(abs(angle) > 85 ? 0 : 1) }
}
