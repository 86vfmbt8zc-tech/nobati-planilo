#if WIDGETLAB
import SwiftUI
import WidgetKit

// أشكال الأداة كلها في شاشة واحدة، للتصوير في المحاكي
struct WidgetLab: View {
    private var day: Date { rome.startOfDay(for: Date()) }
    private func iv(_ a: String, _ b: String, _ plus: Int = 0) -> Interval {
        let d = rome.date(byAdding: .day, value: plus, to: day)!
        return Interval(start: DayPlan.time(a, on: d)!, end: DayPlan.time(b, on: d)!, text: twelveHour(a) + " - " + twelveHour(b))
    }

    var body: some View {
        let one = iv("07:40", "12:10"), two = iv("18:15", "22:15"), next = iv("07:40", "12:10", 1)
        let week = ShiftProvider.sample.week
        let before = ShiftEntry(date: DayPlan.time("05:00", on: day)!, content: .shift(one, today: [one, two], then: two), week: week)
        let during = ShiftEntry(date: DayPlan.time("20:00", on: day)!, content: .shift(two, today: [one, two], then: next), week: week)
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 16) { box(before, .systemSmall, 158, 158); box(during, .systemSmall, 158, 158) }
                box(during, .systemMedium, 338, 158)
                box(before, .systemLarge, 338, 354)
                HStack(spacing: 16) { box(before, .accessoryRectangular, 172, 76); box(before, .accessoryCircular, 76, 76) }
                HStack(spacing: 16) {
                    box(ShiftEntry(date: Date(), content: .needsKey), .systemSmall, 158, 158)
                    box(ShiftEntry(date: Date(), content: .nothing), .systemSmall, 158, 158)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGray4))
    }

    private func box(_ e: ShiftEntry, _ f: WidgetFamily, _ w: CGFloat, _ h: CGFloat) -> some View {
        let home = f == .systemSmall || f == .systemMedium || f == .systemLarge
        return ShiftWidgetView(entry: e, shown: f)
            .padding(home ? 16 : 6)
            .frame(width: w, height: h)
            .background { if home { ShiftWidgetView.Ground(entry: e, tall: f == .systemLarge) } else { Color.black } }
            .environment(\.colorScheme, home ? .light : .dark)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
#else
import SwiftUI

struct WidgetLab: View { var body: some View { EmptyView() } }
#endif
