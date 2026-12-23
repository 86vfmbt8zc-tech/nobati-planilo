import ActivityKit
import SwiftUI
import WidgetKit

struct FlightIsland: Widget {
    private static let gilt = Color(red: 0.96, green: 0.89, blue: 0.68)
    private static let ground = Color(red: 0.05, green: 0.08, blue: 0.32)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FlightActivity.self) { c in
            card(c).padding(18).activityBackgroundTint(Self.ground).activitySystemActionForegroundColor(Self.gilt)
                .widgetURL(URL(string: "khazna://trip/" + c.attributes.doc.uuidString))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { card(c).padding(.horizontal, 6).padding(.bottom, 8) }
            } compactLeading: {
                Image(systemName: "airplane").environment(\.layoutDirection, .rightToLeft).foregroundStyle(Self.gilt)
            } compactTrailing: {
                left(c).font(.system(size: 14, weight: .semibold)).foregroundStyle(Self.gilt).frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "airplane").environment(\.layoutDirection, .rightToLeft).foregroundStyle(Self.gilt)
            }
            .widgetURL(URL(string: "khazna://trip/" + c.attributes.doc.uuidString))
        }
    }

    /// العدّ حتى الإقلاع، ثم حتى الوصول
    @ViewBuilder private func left(_ c: ActivityViewContext<FlightActivity>) -> some View {
        if c.isStale { Text("وصلت") }
        else {
            let goal = Date() < c.attributes.depart ? c.attributes.depart : c.attributes.arrive
            Text(timerInterval: Date()...max(Date().addingTimeInterval(1), goal), countsDown: true).monospacedDigit().multilineTextAlignment(.center)
        }
    }

    private func card(_ c: ActivityViewContext<FlightActivity>) -> some View {
        let a = c.attributes
        return VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 1) { Text(a.from).font(.title3.bold()); Text(a.departText).font(.subheadline).opacity(0.85) }
                Spacer()
                VStack(spacing: 1) {
                    left(c).font(.title2.bold()).frame(maxWidth: 110)
                    Text(c.isStale ? a.number : Date() < a.depart ? "حتى الإقلاع" : "حتى الوصول").font(.caption).opacity(0.75)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) { Text(a.to).font(.title3.bold()); Text(a.arriveText).font(.subheadline).opacity(0.85) }
            }
            ProgressView(timerInterval: a.depart...max(a.depart.addingTimeInterval(60), a.arrive), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .tint(Self.gilt)
            HStack {
                Text("\u{2066}" + a.number + "\u{2069}").fontWeight(.semibold)
                Spacer()
                if !c.state.gate.isEmpty { Text("البوابة " + c.state.gate) }
                if !c.state.seat.isEmpty { Spacer(); Text("المقعد " + c.state.seat) }
            }
            .font(.subheadline)
        }
        .foregroundStyle(Self.gilt)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
