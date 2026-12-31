import SwiftUI

// دفتر الرواتب: كل كشف في ظرف مختوم. المس الظرف فينفتح وتخرج منه الورقة.
// الأرقام من كشف الراتب نفسه، يقرؤها البوت حين يصدر

struct PayPage: View {
    @EnvironmentObject private var store: Store
    @State private var picked: String?
    @State private var open: String?
    @State private var recap: Tag?
    private struct Tag: Identifiable { let id: String }

    var body: some View {
        let slips = store.slips
        Leaf(title: tr("الراتب", "Pay", "Gehalt", "Stipendio")) {
            ScrollView {
                VStack(spacing: 18) {
                    if let last = slips.last {
                        PayHead(slips: slips, picked: $picked)
                        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                            GridRow {
                                if let b = last.balance {
                                    FactTile(title: balanceTitle, value: b == 0 ? tr("متعادل", "Even", "Ausgeglichen", "In pari") : ltr(euros(b)) + hoursUnit,
                                             note: b == 0 ? nil : b < 0 ? tr("ساعات عليك للفندق", "Hours you owe the hotel", "Stunden, die du schuldest", "Ore che devi all'hotel") : tr("ساعات لك عند الفندق", "Hours the hotel owes you", "Stunden, die dir zustehen", "Ore che l'hotel ti deve"), tint: b < 0 ? .red : Ink.cash)
                                }
                                FactTile(title: tr("إجازات باقية", "Leave remaining", "Resturlaub", "Ferie residue"), value: daysText(Int((last.leaveHours / Payslip.contractDay).rounded(.down))), note: hoursLabel(last.leaveHours))
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Heading(tr("كشوف الراتب", "Payslips", "Lohnabrechnungen", "Buste paga")).padding(.top, 4)
                        VStack(spacing: 14) {
                            ForEach(slips.reversed()) { s in
                                Envelope(slip: s, open: open == s.month) {
                                    tap()
                                    withAnimation(.spring(duration: 0.5, bounce: 0.12)) { open = open == s.month ? nil : s.month }
                                } recap: { recap = Tag(id: s.month) }
                                .accessibilityIdentifier("slip-" + s.month)
                            }
                        }
                        Text(tr("يظهر الكشف الجديد وحده حين يضعه الفندق في بلانيلو.", "A new payslip appears by itself once the hotel puts it in Planilo.", "Eine neue Abrechnung erscheint von selbst, sobald das Hotel sie in Planilo stellt.", "La nuova busta paga appare da sola quando l'hotel la mette in Planilo."))
                            .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                    } else {
                        ContentUnavailableView(tr("لا كشوف راتب بعد", "No payslips yet", "Noch keine Abrechnungen", "Ancora nessuna busta paga"), systemImage: "envelope")
                            .padding(.top, 80)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 32)
            }
            .sheet(item: $recap) { HarvestPage(month: $0.id).modifier(Tongue()) }
        }
        .onAppear { if picked == nil { picked = slips.last?.month } }
    }
}

func daysText(_ n: Int) -> String {
    guard Lang.now == .ar else { return "\(n)" + tr("", n == 1 ? " day" : " days", n == 1 ? " Tag" : " Tage", n == 1 ? " giorno" : " giorni") }
    switch n {
    case 1: return "يوم"
    case 2: return "يومان"
    case 3...10: return loc("\(n)") + " أيام"
    default: return loc("\(n)") + " يومًا"
    }
}

private func monthName(_ d: Date?) -> String { d.map { monthNames[rome.component(.month, from: $0) - 1].firstUp } ?? "" }

// MARK: الرأس

/// أعمدة الأشهر على القماش الأخضر. المس عمودًا فيظهر راتبه
private struct PayHead: View {
    let slips: [Payslip]
    @Binding var picked: String?
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var t = 0.0

    var body: some View {
        let list = Array(slips.suffix(8)), s = slips.first { $0.month == picked } ?? slips[slips.count - 1]
        let top = list.map(\.net).max() ?? 1, low = (list.map(\.net).min() ?? 0) * 0.62, tone = Hue.green.tone
        let year = s.date.map { rome.component(.year, from: $0) } ?? 0
        let same = slips.filter { $0.month.hasPrefix("\(year)-") }
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(monthName(s.date) + " " + loc("\(year)")).font(.kufi(22)).foregroundStyle(Ink.gilt).contentTransition(.opacity)
                (Text(loc("\(Int(s.net.rounded()))")).font(.system(size: 46, weight: .bold, design: .rounded)) + Text(euroMark).font(.title3.weight(.semibold)))
                    .foregroundStyle(.white).contentTransition(.numericText(value: s.net))
                Text(tr("الصافي في حسابك", "Net, paid to you", "Netto auf dein Konto", "Netto sul tuo conto")).font(.subheadline).foregroundStyle(.white.opacity(0.88))
            }
            Grow(t: calm ? 9 : t, step: 0.07) { part in
            HStack(alignment: .bottom, spacing: 9) {
                ForEach(Array(list.enumerated()), id: \.element.month) { i, p in
                    let on = p.month == s.month, h = max(10, 92 * CGFloat((p.net - low) / max(1, top - low)))
                    Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.snappy(duration: 0.3)) { picked = p.month } } label: {
                        VStack(spacing: 7) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(on ? AnyShapeStyle(LinearGradient(colors: [Ink.pale, Ink.gilt], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.22)))
                                .frame(height: max(6, h * part(i)))
                            Text(monthName(p.date)).font(.system(size: 11, weight: on ? .bold : .medium)).foregroundStyle(on ? Ink.gilt : .white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: 54).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(monthName(p.date) + comma + euroText(Int(p.net.rounded())))
                    if list.count < 5 { Spacer(minLength: 0) }
                }
            }
            }
            .frame(height: 118)
            if same.count > 1 {
                Rectangle().fill(.white.opacity(0.18)).frame(height: 0.7)
                HStack {
                    Text(tr("مجموع \(loc("\(year)"))، \(daysOf(same.count))", "\(year) total, \(daysOf(same.count))", "Summe \(year), \(daysOf(same.count))", "Totale \(year), \(daysOf(same.count))")).font(.subheadline)
                    Spacer()
                    Text(euroText(Int(same.reduce(0) { $0 + $1.net }.rounded()))).font(.system(.headline, design: .rounded)).foregroundStyle(Ink.gilt)
                }
                .foregroundStyle(.white.opacity(0.92))
            }
        }
        .padding(18)
        .background {
            ZStack {
                LinearGradient(colors: [tone.top.mix(tone.low, 0.12).color, tone.body.mix(tone.top, 0.4).color], startPoint: .top, endPoint: .bottom)
                Rays(middle: UnitPoint(x: Lang.now.rtl ? 0.14 : 0.86, y: 0.16))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onAppear { let long = Wave.whole(list.count, 0.07); withAnimation(.linear(duration: long).delay(0.15)) { t = long } }
    }
    private func daysOf(_ n: Int) -> String {
        switch Lang.now {
        case .ar: return n == 2 ? "كشفان" : loc("\(n)") + (n <= 10 ? " كشوف" : " كشفًا")
        case .en: return "\(n) payslips"
        case .de: return "\(n) Abrechnungen"
        case .it: return "\(n) buste paga"
        }
    }
}

// MARK: الظرف

/// جيب الظرف: حافته العليا تنزل إلى الوسط
private struct Pocket: Shape {
    var dip: CGFloat
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX - 9, y: r.minY + dip - 4))
            p.addQuadCurve(to: CGPoint(x: r.midX + 9, y: r.minY + dip - 4), control: CGPoint(x: r.midX, y: r.minY + dip + 3))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}
private struct Lid: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX - 11, y: r.maxY - 7))
            p.addQuadCurve(to: CGPoint(x: r.midX + 11, y: r.maxY - 7), control: CGPoint(x: r.midX, y: r.maxY + 2))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.closeSubpath()
        }
    }
}

private struct Envelope: View {
    let slip: Payslip
    let open: Bool
    let action: () -> Void
    let recap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var paper: CGFloat = 300        // ارتفاع الورقة كما هي

    private let shut: CGFloat = 126
    private let deep: CGFloat = 92                 // ما يبقى من الورقة داخل الظرف
    private let skin = Hue.graphite.tone.mix(Hue.navy.tone, 0.45)
    private static let skinShape = UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 3, style: .continuous)

    var body: some View {
        let lid = shut * 0.62, turn = open ? 180.0 : 0
        VStack(spacing: 0) {
            Color.clear.frame(height: open ? max(0, paper - deep + 6) : 0)
            ZStack(alignment: .top) {
                Self.skinShape.fill(skin.body.color)
                flap(lid, seal: false).modifier(Hinge(angle: turn, front: false))
            }
            .frame(height: shut, alignment: .top)
            .overlay(alignment: .bottom) {
                SlipPaper(slip: slip, on: open, tuck: deep, recap: recap)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { paper = $0 }
                    .padding(.horizontal, 12)
                    .offset(y: open ? deep - shut : paper - shut + 12)
                    .mask(alignment: .bottom) { Rectangle().frame(height: 1400).padding(.bottom, 4) }      // لا يخرج شيء من أسفل الظرف
                    .allowsHitTesting(open)
            }
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    ZStack(alignment: .top) {
                        Pocket(dip: lid * 0.78).fill(LinearGradient(colors: [skin.top.mix(skin.low, 0.22).color, skin.top.color], startPoint: .top, endPoint: .bottom))
                        Pocket(dip: lid * 0.78).stroke(Ink.gilt.opacity(0.45), lineWidth: 0.8)
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(monthName(slip.date)).font(.kufi(21)).foregroundStyle(Ink.gilt)
                                Text(slip.date.map { loc("\(rome.component(.year, from: $0))") } ?? "").font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                            }
                            Spacer()
                            Image(systemName: open ? "chevron.up" : "envelope.open").font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.gilt.opacity(0.9))
                        }
                        .padding(.horizontal, 17).padding(.bottom, 13).frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .frame(height: shut)
                    .clipShape(Self.skinShape)
                    flap(lid, seal: true).shadow(color: .black.opacity(0.35), radius: 4, y: 3).modifier(Hinge(angle: turn, front: true))
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: open ? .contain : .ignore)
        .accessibilityLabel(tr("كشف راتب ", "Payslip ", "Abrechnung ", "Busta paga ") + monthName(slip.date))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private func flap(_ h: CGFloat, seal: Bool) -> some View {
        ZStack(alignment: .bottom) {
            Lid().fill(LinearGradient(colors: [skin.top.mix(skin.low, 0.34).color, skin.top.mix(skin.low, 0.10).color], startPoint: .top, endPoint: .bottom))
            Lid().stroke(Ink.gilt.opacity(0.6), lineWidth: 0.8)
            if seal {
                ZStack {
                    Image("Card/wax").resizable().scaledToFit()
                    Image(systemName: "clock.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(hex: 0x5E070C))
                }
                .frame(width: 50, height: 50).offset(y: 16)
            }
        }
        .frame(height: h)
        .clipShape(Rectangle().inset(by: -30))
    }
}

/// غطاء الظرف يدور حول حافته العليا. قبل نصف الدورة هو أمام الورقة، وبعدها خلفها
private struct Hinge: ViewModifier, Animatable {
    var angle: Double
    let front: Bool
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.35)
            .opacity((angle < 90) == front ? 1 : 0)
    }
}

/// الورقة داخل الظرف
private struct SlipPaper: View {
    let slip: Payslip
    let on: Bool
    let tuck: CGFloat
    let recap: () -> Void
    private let ink = Color(hex: 0x28344A)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("كشف الراتب", "Payslip", "Lohnabrechnung", "Busta paga")).font(.kufi(19)).foregroundStyle(ink)
                Spacer()
                (Text(loc("\(Int(slip.net.rounded()))")).font(.system(size: 28, weight: .bold, design: .rounded)) + Text(euroMark).font(.subheadline.weight(.semibold))).foregroundStyle(Color(hex: 0x12694C))
            }
            Rectangle().fill(Color(hex: 0xA8343B)).frame(height: 1.6).padding(.vertical, 8)
            row(tr("ساعات حسبها الفندق", "Hours counted by the hotel", "Vom Hotel gezählte Stunden", "Ore contate dall'hotel"), hoursLabel(slip.hours))
            row(tr("أيام العمل", "Working days", "Arbeitstage", "Giorni di lavoro"), daysText(Int(slip.days)))
            if let b = slip.balance { row(balanceTitle, b == 0 ? tr("متعادل", "Even", "Ausgeglichen", "In pari") : ltr(euros(b)) + hoursUnit) }
            row(tr("إجازات باقية", "Leave remaining", "Resturlaub", "Ferie residue"), hoursLabel(slip.leaveHours))
            if let h = slip.holiday { row(tr("زيادة العطل قبل الضرائب", "Holiday bonus before tax", "Feiertagszuschlag brutto", "Maggiorazione festiva lorda"), euroText(Int(h.amount.rounded()))) }
            if !slip.daily.isEmpty {
                Text(tr("ساعاتك يومًا بيوم", "Your hours, day by day", "Deine Stunden Tag für Tag", "Le tue ore giorno per giorno")).font(.caption.weight(.medium)).foregroundStyle(ink.opacity(0.7)).padding(.top, 11).padding(.bottom, 5)
                let top = max(1, slip.daily.max() ?? 1), long = Wave.whole(slip.daily.count)
                Grow(t: on ? long : 0) { part in
                    HStack(alignment: .bottom, spacing: 2.5) {
                        ForEach(Array(slip.daily.enumerated()), id: \.offset) { i, h in
                            Capsule().fill(h > 0 ? Color(hex: 0x1D5E73) : Color(hex: 0xC9BC9A)).frame(height: max(3, 40 * CGFloat(h / top) * part(i)))
                        }
                    }
                    .frame(height: 42, alignment: .bottom)
                }
                .animation(on ? .linear(duration: long).delay(0.3) : .easeOut(duration: 0.2), value: on)
            }
            Button { tap(); recap() } label: {
                Label(tr("شاهد حصاد الشهر", "See the month recap", "Monatsrückblick ansehen", "Guarda il riepilogo"), systemImage: "sparkles").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 40)
                    .foregroundStyle(Ink.pale).background(Hue.petrol.tone.top.color, in: Capsule())
            }
            .buttonStyle(Squeeze()).padding(.top, 12)
            .accessibilityIdentifier("recap-" + slip.month)
        }
        .padding(.horizontal, 17).padding(.top, 15).padding(.bottom, tuck + 6)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 8, style: .continuous).fill(Color(hex: 0xF4ECD8))
                .overlay { Image("Card/paper").resizable().opacity(0.6) }
                .shadow(color: .black.opacity(0.28), radius: 6, y: -1)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    private func row(_ t: String, _ v: String) -> some View {
        HStack { Text(t).foregroundStyle(ink.opacity(0.78)); Spacer(minLength: 8); Text(v).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(ink) }
            .font(.subheadline).lineLimit(1).minimumScaleFactor(0.75).padding(.vertical, 5)
            .accessibilityElement(children: .combine)
    }
}
