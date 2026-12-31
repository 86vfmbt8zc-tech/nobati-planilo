import SwiftUI

// الراتب: داخل السترة. رقم آخر راتب فوق، وتحته أشهرك ثنيات قميص، ثم الكشوف أوراق في الجيب الداخلي.
// المس ورقة فتخرج من الجيب وتقرؤها. الأرقام من كشف الراتب نفسه، يقرؤها البوت حين يصدر

struct PayPage: View {
    let size: CGSize
    let top: CGFloat
    let open: (Page) -> Void
    @EnvironmentObject private var store: Store
    @State private var picked: String?
    @State private var out: String?          // الورقة التي خرجت من الجيب

    var body: some View {
        let slips = store.slips
        ScrollView {
            VStack(spacing: 0) {
                if let last = slips.last {
                    PayHead(slips: slips, picked: $picked).padding(.horizontal, 20)
                    HStack(spacing: 12) {
                        if let b = last.balance {
                            Fact(title: balanceTitle, value: b == 0 ? tr("متعادل", "Even", "Ausgeglichen", "In pari") : ltr(euros(b)) + hoursUnit,
                                 note: b == 0 ? nil : b < 0 ? tr("ساعات عليك للفندق", "Hours you owe the hotel", "Stunden, die du schuldest", "Ore che devi all'hotel") : tr("ساعات لك عند الفندق", "Hours the hotel owes you", "Stunden, die dir zustehen", "Ore che l'hotel ti deve"), alarm: b < 0)
                        }
                        Fact(title: tr("إجازات باقية", "Leave remaining", "Resturlaub", "Ferie residue"), value: daysText(Int((last.leaveHours / Payslip.contractDay).rounded(.down))), note: hoursLabel(last.leaveHours))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16).padding(.top, 22)
                    pocket(slips.reversed()).padding(.top, 30)
                } else {
                    Empty(title: store.loading ? waitWord : tr("لا كشوف راتب بعد", "No payslips yet", "Noch keine Abrechnungen", "Ancora nessuna busta paga")).padding(.top, 90)
                }
            }
            .padding(.top, top + 14)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh() }
        .frame(width: size.width, height: size.height)
        .background { Lining() }
        .overlay(alignment: .top) { Veil(height: top) }
        .onAppear { if picked == nil { picked = slips.last?.month } }
    }

    // MARK: الجيب

    private func pocket(_ l: [Payslip]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(l.enumerated()), id: \.element.month) { i, s in
                SlipPaper(slip: s, open: out == s.month) {
                    tap()
                    withAnimation(.spring(duration: 0.5, bounce: 0.14)) { out = out == s.month ? nil : s.month }
                } recap: { open(.harvest(s.month)) }
                    .padding(.horizontal, 26 + CGFloat(i % 2) * 7)
                    .zIndex(Double(i))
            }
            Picture("pocket").frame(width: size.width, height: size.width * 330 / 400)
                .overlay {
                    // علامة السترة
                    VStack(spacing: 0) {
                        Text(appName).font(.suit(31, .semi)).foregroundStyle(Ink.chalk)
                        Text(tr("يظهر الكشف الجديد وحده حين يضعه الفندق في بلانيلو.", "A new payslip appears by itself once the hotel puts it in Planilo.", "Eine neue Abrechnung erscheint von selbst, sobald das Hotel sie in Planilo stellt.", "La nuova busta paga appare da sola quando l'hotel la mette in Planilo.")).font(.suit(18)).foregroundStyle(Ink.ash)
                    }
                    .multilineTextAlignment(.center).minimumScaleFactor(0.7)
                    .padding(.horizontal, 22).padding(.vertical, 15).frame(maxWidth: 270).label(8).offset(y: 6)
                }
                .padding(.top, -30)
                .allowsHitTesting(false)          // طرفه فوق آخر ورقة، واللمسة لها
                .zIndex(100)
        }
        .padding(.bottom, Sash.tall(size.height) - 40)
    }
}

private func monthName(_ d: Date?) -> String { d.map { monthNames[rome.component(.month, from: $0) - 1].firstUp } ?? "" }

// MARK: الرأس

/// آخر راتب، والأشهر ثنيات قميص بيضاء. المس ثنية فيظهر راتبها
private struct PayHead: View {
    let slips: [Payslip]
    @Binding var picked: String?
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var t = 0.0

    var body: some View {
        let list = Array(slips.suffix(8)), s = slips.first { $0.month == picked } ?? slips[slips.count - 1]
        let top = list.map(\.net).max() ?? 1, low = (list.map(\.net).min() ?? 0) * 0.62
        let year = s.date.map { rome.component(.year, from: $0) } ?? 0
        let same = slips.filter { $0.month.hasPrefix("\(year)-") }
        VStack(alignment: .leading, spacing: 0) {
            Text(monthName(s.date) + " " + loc("\(year)")).font(.suit(27, .semi)).foregroundStyle(Ink.ash).contentTransition(.opacity).accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(loc("\(Int(s.net.rounded()))")).font(.clock(88)).contentTransition(.numericText(value: s.net))
                Text(euroMark).font(.suit(30, .semi))
            }
            .foregroundStyle(Ink.chalk).lineLimit(1).minimumScaleFactor(0.6).tight(78)
            Text(tr("الصافي في حسابك", "Net, paid to you", "Netto auf dein Konto", "Netto sul tuo conto")).font(.suit(20)).foregroundStyle(Ink.ash)
            Grow(t: calm || Demo.still ? 9 : t, step: 0.07) { part in
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(list.enumerated()), id: \.element.month) { i, p in
                        let on = p.month == s.month, h = max(12, 96 * CGFloat((p.net - low) / max(1, top - low)))
                        Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.snappy(duration: 0.3)) { picked = p.month } } label: {
                            VStack(spacing: 4) {
                                Spacer(minLength: 0)
                                Pleats(on: on).frame(height: max(6, h * part(i)))
                                Text(monthName(p.date)).font(.suit(16.5, on ? .semi : .medium)).foregroundStyle(on ? Ink.chalk : Ink.ash).lineLimit(1).minimumScaleFactor(0.55)
                                Circle().fill(Ink.thread).frame(width: 5, height: 5).opacity(on ? 1 : 0)
                            }
                            .frame(maxWidth: 56).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(monthName(p.date) + comma + euroText(Int(p.net.rounded())))
                    }
                    if list.count < 5 { Spacer(minLength: 0) }
                }
            }
            .frame(height: 138).padding(.top, 14)
            if same.count > 1 {
                HStack {
                    Text(tr("مجموع \(loc("\(year)"))، \(papers(same.count))", "\(year) total, \(papers(same.count))", "Summe \(year), \(papers(same.count))", "Totale \(year), \(papers(same.count))")).font(.suit(20)).foregroundStyle(Ink.ash)
                    Spacer()
                    Text(euroText(Int(same.reduce(0) { $0 + $1.net }.rounded()))).font(.suit(24, .semi)).foregroundStyle(Ink.chalk)
                }
                .lineLimit(1).minimumScaleFactor(0.7).padding(.top, 10)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onAppear { let long = Wave.whole(list.count, 0.07); withAnimation(.linear(duration: long).delay(0.15)) { t = long } }
    }
    private func papers(_ n: Int) -> String {
        switch Lang.now {
        case .ar: return n == 2 ? "كشفان" : loc("\(n)") + (n <= 10 ? " كشوف" : " كشفًا")
        case .en: return "\(n) payslips"
        case .de: return "\(n) Abrechnungen"
        case .it: return "\(n) buste paga"
        }
    }
}

/// عمود من قماش القميص المثني
private struct Pleats: View {
    let on: Bool
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { _ in LinearGradient(stops: [.init(color: Color(hex: 0xA9ADB7), location: 0), .init(color: Color(hex: 0xEDEEF0), location: 0.22), .init(color: .white, location: 1)], startPoint: .leading, endPoint: .trailing) }
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous))
        .opacity(on ? 1 : 0.34)
    }
}

// MARK: الكشف

/// ورقة في الجيب: يظهر رأسها، وحين تخرج تظهر كلها
private struct SlipPaper: View {
    let slip: Payslip
    let open: Bool
    let action: () -> Void
    let recap: () -> Void
    @State private var full: CGFloat = 330

    static let head: CGFloat = 60

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: action) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(monthName(slip.date)).font(.suit(26, .semi)).foregroundStyle(Ink.ink)
                    Text(slip.date.map { loc("\(rome.component(.year, from: $0))") } ?? "").font(.suit(20)).foregroundStyle(Ink.soft)
                    Spacer()
                    Text(euroText(Int(slip.net.rounded()))).font(.suit(25, .semi)).foregroundStyle(Ink.ink)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 18).frame(height: Self.head).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("slip-" + slip.month)
            .accessibilityValue(open ? tr("مفتوح", "Open", "Offen", "Aperta") : tr("مطوي", "Folded", "Gefaltet", "Piegata"))
            .accessibilityLabel(tr("كشف راتب ", "Payslip ", "Abrechnung ", "Busta paga ") + monthName(slip.date) + comma + euroText(Int(slip.net.rounded())))
            details.padding(.horizontal, 18).padding(.bottom, 44)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { full = $0 }
                .frame(height: open ? full : 0, alignment: .top)
                .opacity(open ? 1 : 0).allowsHitTesting(open).accessibilityHidden(!open)
        }
        .background(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5, style: .continuous).fill(LinearGradient(colors: [.white, Color(hex: 0xE7E9EC)], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) { Rectangle().fill(.black.opacity(0.07)).frame(height: 1).padding(.top, Self.head - 1) }
                .shadow(color: .black.opacity(0.42), radius: 7, y: -2)
                .padding(.bottom, -64)            // تكمل الورقة نزولًا خلف التي بعدها، وفي الجيب
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(tr("ساعات حسبها الفندق", "Hours counted by the hotel", "Vom Hotel gezählte Stunden", "Ore contate dall'hotel"), hoursLabel(slip.hours))
            row(tr("أيام العمل", "Working days", "Arbeitstage", "Giorni di lavoro"), daysText(Int(slip.days)))
            if let b = slip.balance { row(balanceTitle, b == 0 ? tr("متعادل", "Even", "Ausgeglichen", "In pari") : ltr(euros(b)) + hoursUnit) }
            row(tr("إجازات باقية", "Leave remaining", "Resturlaub", "Ferie residue"), hoursLabel(slip.leaveHours))
            if let h = slip.holiday { row(tr("زيادة العطل قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"), euroText(Int(h.amount.rounded()))) }
            if !slip.daily.isEmpty {
                Text(tr("ساعاتك يومًا بيوم", "Your hours, day by day", "Deine Stunden Tag für Tag", "Le tue ore giorno per giorno")).font(.suit(18)).foregroundStyle(Ink.soft).padding(.top, 10).padding(.bottom, 5)
                let top = max(1, slip.daily.max() ?? 1), long = Wave.whole(slip.daily.count)
                Grow(t: open ? long : 0) { part in
                    HStack(alignment: .bottom, spacing: 2.5) {
                        ForEach(Array(slip.daily.enumerated()), id: \.offset) { i, h in
                            Rectangle().fill(h > 0 ? Ink.ink : Color(hex: 0xC3C6CD)).frame(height: max(2, 40 * CGFloat(h / top) * part(i)))
                        }
                    }
                    .frame(height: 42, alignment: .bottom)
                }
                .animation(open ? .linear(duration: long).delay(0.2) : .easeOut(duration: 0.2), value: open)
            }
            Button { tap(); recap() } label: { Pill(text: tr("شاهد حصاد الشهر", "See the month recap", "Monatsrückblick ansehen", "Guarda il riepilogo"), icon: "sparkles", light: false) }
                .buttonStyle(Squeeze()).padding(.top, 14)
                .accessibilityIdentifier("recap-" + slip.month)
        }
        .padding(.top, 6)
    }
    private func row(_ t: String, _ v: String) -> some View {
        HStack { Text(t).foregroundStyle(Ink.soft); Spacer(minLength: 8); Text(v).font(.suit(22, .semi)).foregroundStyle(Ink.ink) }
            .font(.suit(20)).lineLimit(1).minimumScaleFactor(0.65).padding(.vertical, 4)
            .accessibilityElement(children: .combine)
    }
}
