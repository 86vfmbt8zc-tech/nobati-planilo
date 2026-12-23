import ActivityKit
import SwiftUI
import WidgetKit

private let gilt = Gold.ink
private let ground = Gold.ground

struct FlightIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FlightActivity.self) { c in
            Group {
                // بدأت بطاقة البوابة وهذه ما زالت هنا: تصير سطرًا واحدًا
                if c.isStale, c.attributes.stage == .day { FlightRow(a: c.attributes.facts, s: c.state).padding(.horizontal, 16).padding(.vertical, 10) }
                else { FlightCard(a: c.attributes.facts, s: c.state).padding(16) }
            }
            .activityBackgroundTint(ground).activitySystemActionForegroundColor(gilt)
            .widgetURL(link(c.attributes))
        } dynamicIsland: { c in
            let s = c.state, now = FlightNow(s), gate = now.showsGate && !s.gate.isEmpty
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) { FlightCard(a: c.attributes.facts, s: s).padding(.horizontal, 4).padding(.bottom, 6) }
            } compactLeading: {
                Image(systemName: now.icon).environment(\.layoutDirection, .rightToLeft).foregroundStyle(gilt).padding(.leading, 2)
            } compactTrailing: {
                if gate { GateMark(gate: s.gate, size: 15) }
                else { FlightCount(s: s, now: now).font(.system(size: 14, weight: .semibold)).frame(maxWidth: 58) }
            } minimal: {
                if gate { Text(digits(s.gate)).font(.system(size: 14, weight: .heavy, design: .rounded)).minimumScaleFactor(0.6).foregroundStyle(gilt) }
                else { Image(systemName: now.icon).environment(\.layoutDirection, .rightToLeft).foregroundStyle(gilt) }
            }
            .widgetURL(link(c.attributes))
            .keylineTint(gilt)
        }
    }
    private func link(_ a: FlightActivity) -> URL? { URL(string: "khazna://trip/" + a.facts.doc.uuidString) }
}

private struct FlightRow: View {
    let a: FlightFacts
    let s: FlightState
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "airplane")
            Text(a.from + " إلى " + a.to)
            Spacer(minLength: 6)
            Text(hourText(s.depart, TimeZone(identifier: a.fromZone))).monospacedDigit()
        }
        .font(.footnote.weight(.medium)).foregroundStyle(gilt).environment(\.layoutDirection, .rightToLeft)
    }
}

struct NoteIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NoteActivity.self) { c in
            NoteCard(a: c.attributes, s: c.state).padding(16).activityBackgroundTint(ground).activitySystemActionForegroundColor(gilt)
                .widgetURL(link(c.attributes))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { NoteCard(a: c.attributes, s: c.state).padding(.horizontal, 4).padding(.bottom, 8) }
            } compactLeading: { Image(systemName: c.attributes.icon).foregroundStyle(gilt).padding(.leading, 2) } compactTrailing: {
                if let g = c.state.goal, g > Date() { NoteCount(goal: g).font(.system(size: 14, weight: .semibold)).frame(maxWidth: 58) } else { Image(systemName: "bell.fill").foregroundStyle(gilt) }
            } minimal: { Image(systemName: c.attributes.icon).foregroundStyle(gilt) }
            .widgetURL(link(c.attributes)).keylineTint(gilt)
        }
    }
    private func link(_ a: NoteActivity) -> URL? { URL(string: "khazna://doc/" + a.doc.uuidString) }
}
private struct NoteCount: View {
    let goal: Date
    var body: some View { Text(timerInterval: min(Date(), goal)...max(goal, Date().addingTimeInterval(1)), countsDown: true).monospacedDigit().multilineTextAlignment(.center).foregroundStyle(gilt) }
}
private struct NoteCard: View {
    let a: NoteActivity
    let s: NoteActivity.ContentState
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: a.icon).font(.system(size: 20, weight: .semibold)).frame(width: 42, height: 42).background(gilt.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 2) { Text(s.title).font(.headline).lineLimit(1).minimumScaleFactor(0.75); Text(s.line).font(.subheadline).opacity(0.85).lineLimit(2).minimumScaleFactor(0.8) }
                Spacer(minLength: 4)
                if let g = s.goal, g > Date() {
                    VStack(spacing: 0) { NoteCount(goal: g).font(.title3.weight(.bold)).frame(maxWidth: 92); if !s.word.isEmpty { Text(s.word).font(.caption2).opacity(0.75) } }
                }
            }
            if !a.place.isEmpty, let u = Maps.link(a.place) {
                Link(destination: u) { Label("افتح الطريق", systemImage: "arrow.triangle.turn.up.right.diamond.fill").font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6).background(gilt.opacity(0.16), in: Capsule()) }
            }
        }
        .foregroundStyle(gilt)
        .environment(\.layoutDirection, .rightToLeft)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
