import SwiftUI

// أسبوعك بأعمدة: ما عملته ذهبي، وما بقي خافت. المس البطاقة فتنقلب إلى الأسبوع القادم وترجع

struct WeekCard: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var next = false
    @State private var t = 0.0

    private static let gold = Color(hex: 0xC9A95A)
    private static var letters: [String] {
        switch Lang.now {
        case .ar: return ["ن", "ث", "ر", "خ", "ج", "س", "ح"]
        case .en: return ["M", "T", "W", "T", "F", "S", "S"]
        case .de: return ["M", "D", "M", "D", "F", "S", "S"]
        case .it: return ["L", "M", "M", "G", "V", "S", "D"]
        }
    }
    private struct Day { var hours = 0.0, done = 0.0, today = false }

    /// سبعة أيام من الاثنين إلى الأحد، حتى التي بلا جدول
    private func week(_ n: Int, _ now: Date) -> [Day] {
        let today = rome.startOfDay(for: now), back = (rome.component(.weekday, from: today) + 5) % 7
        return (0..<7).map { i in
            let d = rome.date(byAdding: .day, value: i - back + n * 7, to: today)!
            guard let p = store.days.first(where: { rome.isDate($0.date, inSameDayAs: d) }) else { return Day(today: d == today) }
            let done = p.intervals.reduce(0) { $0 + max(0, min(now, $1.end).timeIntervalSince($1.start)) } / 3600
            return Day(hours: p.hours, done: min(done, p.hours), today: d == today)
        }
    }
    private func pay(_ l: [Day]) -> Int { l.reduce(0) { $0 + store.earn($1.hours) } }

    var body: some View {
        let now = Demo.now, this = week(0, now), then = week(1, now), list = next ? then : this
        let later = then.contains { $0.hours > 0 }, top = max(1, (this + then).map(\.hours).max() ?? 1)
        let hours = list.reduce(0) { $0 + $1.hours }, money = pay(list), long = Wave.whole(7, 0.05)
        if later || this.contains(where: { $0.hours > 0 }) {
            Button {
                guard later else { return }
                tap()
                withAnimation(.snappy(duration: 0.42)) { next.toggle() }
            } label: {
                HStack(alignment: .bottom, spacing: 14) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(next ? tr("الأسبوع القادم", "Next week", "Nächste Woche", "Prossima settimana") : tr("هذا الأسبوع", "This week", "Diese Woche", "Questa settimana"))
                            if later { Image(systemName: "arrow.left.arrow.right").font(.system(size: 11, weight: .bold)).foregroundStyle(.tertiary) }
                        }
                        .font(.subheadline).foregroundStyle(.secondary).contentTransition(.opacity)
                        Text(hoursLabel(hours)).font(.system(.title2, design: .rounded).weight(.bold)).contentTransition(.numericText(value: hours))
                        Text(euroText(money)).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Ink.cash).contentTransition(.numericText(value: Double(money)))
                    }
                    .lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                    Grow(t: calm || Demo.still ? long : t, step: 0.05) { part in
                        HStack(alignment: .bottom, spacing: 9) {
                            ForEach(0..<7, id: \.self) { i in
                                let d = list[i], tall = 50 * CGFloat(d.hours / top) * part(i)
                                VStack(spacing: 5) {
                                    ZStack(alignment: .bottom) {
                                        Capsule().fill(d.hours > 0 ? Self.gold.opacity(0.30) : Color(.systemGray4)).frame(width: d.hours > 0 ? 13 : 5, height: d.hours > 0 ? max(13, tall) : 5)
                                        Capsule().fill(Self.gold).frame(width: 13, height: d.done > 0 ? max(13, tall * CGFloat(d.done / max(0.01, d.hours))) : 0).opacity(d.done > 0 ? 1 : 0)
                                    }
                                    .frame(width: 15, height: 50, alignment: .bottom)
                                    Text(Self.letters[i]).font(.system(size: 12, weight: d.today ? .bold : .medium, design: .rounded)).foregroundStyle(d.today ? Color.accentColor : .secondary)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                .panel().contentShape(Rectangle())
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .buttonStyle(Squeeze(by: 0.985))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((next ? tr("الأسبوع القادم", "Next week", "Nächste Woche", "Prossima settimana") : tr("هذا الأسبوع", "This week", "Diese Woche", "Questa settimana")) + comma + hoursLabel(hours) + comma + euroText(money))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("week")
            .onAppear { withAnimation(.linear(duration: long).delay(0.55)) { t = long } }
        }
    }
}
