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
                // جانبا الكاميرا: رقم الرحلة والمقعد
                DynamicIslandExpandedRegion(.leading) { side(ltr(c.attributes.facts.number)) }
                DynamicIslandExpandedRegion(.trailing) { side(s.seat.isEmpty ? "" : L("المقعد %@", ltr(digits(s.seat)))) }
                DynamicIslandExpandedRegion(.bottom) { FlightCard(a: c.attributes.facts, s: s, island: true).padding(.horizontal, 6).padding(.top, 2) }
            } compactLeading: {
                // البوابة، أو الطائرة وهي تقطع الطريق، أو صورة الخطوة. وبجانبها كم بقي لها
                Group {
                    if now == .air { AirRing(s: s) }
                    else if gate { GateMark(gate: s.gate, size: 14) }
                    else { Image(systemName: now.icon).environment(\.layoutDirection, Lingo.flow).foregroundStyle(gilt) }
                }
                .padding(.horizontal, 4)
            } compactTrailing: {
                FlightCount(s: s, now: now).font(.system(size: 14, weight: .semibold)).frame(maxWidth: 58).padding(.horizontal, 4)
            } minimal: {
                if now == .air { AirRing(s: s, size: 21) }
                else if gate { Text(digits(s.gate)).font(.system(size: 14, weight: .heavy, design: .rounded)).minimumScaleFactor(0.6).foregroundStyle(gilt) }
                else { Image(systemName: now.icon).environment(\.layoutDirection, Lingo.flow).foregroundStyle(gilt) }
            }
            .widgetURL(link(c.attributes))
            .keylineTint(gilt)
        }
    }
    private func link(_ a: FlightActivity) -> URL? { URL(string: "khazna://trip/" + a.facts.doc.uuidString) }
    private func side(_ t: String) -> some View { Text(t).font(.footnote.weight(.semibold)).foregroundStyle(gilt.opacity(0.85)).lineLimit(1).fixedSize().padding(.horizontal, 8).padding(.top, 5) }
}

private struct FlightRow: View {
    let a: FlightFacts
    let s: FlightState
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "airplane")
            Text(L("%1$@ إلى %2$@", a.from, a.to))
            Spacer(minLength: 6)
            Text(hourText(s.depart, TimeZone(identifier: a.fromZone))).monospacedDigit()
        }
        .font(.footnote.weight(.medium)).foregroundStyle(gilt).environment(\.layoutDirection, Lingo.flow)
    }
}

struct NoteIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NoteActivity.self) { c in
            NoteCard(a: c.attributes, s: c.state).padding(16).activityBackgroundTint(ground).activitySystemActionForegroundColor(gilt)
                .widgetURL(link(c.attributes))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { NoteCard(a: c.attributes, s: c.state).padding(.horizontal, 8).padding(.bottom, 6) }
            } compactLeading: { Image(systemName: c.attributes.icon).foregroundStyle(gilt).padding(.horizontal, 5) } compactTrailing: {
                Group { if let g = c.state.goal, g > Date() { NoteCount(goal: g).font(.system(size: 14, weight: .semibold)).frame(maxWidth: 58) } else { Image(systemName: "bell.fill").foregroundStyle(gilt) } }.padding(.horizontal, 5)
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
                Link(destination: u) { Label(L("افتح الطريق"), systemImage: "arrow.triangle.turn.up.right.diamond.fill").font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6).background(gilt.opacity(0.16), in: Capsule()) }
            }
        }
        .foregroundStyle(gilt)
        .environment(\.layoutDirection, Lingo.flow)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

struct ReadIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReadActivity.self) { c in
            ReadCard(s: c.state).padding(16).activityBackgroundTint(ground).activitySystemActionForegroundColor(gilt).widgetURL(URL(string: "khazna://home"))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { ReadCard(s: c.state).padding(.horizontal, 8).padding(.bottom, 6) }
            } compactLeading: { Image(systemName: icon(c.state)).foregroundStyle(gilt).padding(.horizontal, 5) } compactTrailing: { ReadRing(s: c.state).padding(.horizontal, 5) } minimal: { ReadRing(s: c.state) }
            .widgetURL(URL(string: "khazna://home")).keylineTint(gilt)
        }
    }
    private func icon(_ s: ReadActivity.ContentState) -> String { s.done ? "wallet.pass.fill" : "doc.viewfinder" }
}
private struct ReadRing: View {
    let s: ReadActivity.ContentState
    var body: some View {
        if s.done { Image(systemName: "checkmark.circle.fill").foregroundStyle(gilt) } else if s.failed { Image(systemName: "exclamationmark.circle.fill").foregroundStyle(gilt) }
        else { ProgressView(value: Double(s.step) + 0.5, total: Double(ReadActivity.steps)).progressViewStyle(.circular).tint(gilt).frame(width: 20, height: 20) }
    }
}
private struct ReadCard: View {
    let s: ReadActivity.ContentState
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: s.done ? "checkmark" : s.failed ? "exclamationmark" : "doc.viewfinder").font(.system(size: 20, weight: .semibold)).frame(width: 42, height: 42).background(gilt.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.done ? L("البطاقة جاهزة") : s.failed ? L("لم تكتمل القراءة") : L("أقرأ وثيقتك")).font(.headline)
                    Text(s.text).font(.subheadline).opacity(0.85).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            if !s.failed {
                HStack(spacing: 5) { ForEach(0..<ReadActivity.steps, id: \.self) { i in Capsule().fill(gilt.opacity(i < s.step || s.done ? 1 : i == s.step ? 0.55 : 0.2)).frame(height: 4) } }
            }
        }
        .foregroundStyle(gilt).environment(\.layoutDirection, Lingo.flow).dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// الحافلة أو القطار الذي تتابعه
struct RideIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RideActivity.self) { c in
            RideCard(a: c.attributes, s: c.state, done: c.isStale).padding(16).activityBackgroundTint(Color(red: 0.07, green: 0.1, blue: 0.15)).activitySystemActionForegroundColor(.white).widgetURL(URL(string: "khazna://home"))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { RideCard(a: c.attributes, s: c.state, done: c.isStale).padding(.horizontal, 8).padding(.bottom, 6) }
            } compactLeading: { RideMark(a: c.attributes, size: 13).padding(.leading, 3) } compactTrailing: {
                RideCount(goal: c.state.goal, done: c.isStale).font(.system(size: 14, weight: .semibold)).frame(maxWidth: 54).padding(.trailing, 3)
            } minimal: { RideMark(a: c.attributes, size: 11) }
            .widgetURL(URL(string: "khazna://home")).keylineTint(RideMark.ink(c.attributes.color))
        }
    }
}
private struct RideMark: View {
    let a: RideActivity
    var size: CGFloat = 17
    static func ink(_ h: String) -> Color { let v = Int(h.dropFirst(), radix: 16) ?? 0x2B7BFF; return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    var body: some View {
        HStack(spacing: 3) {
            if a.line.isEmpty { Image(systemName: a.rail ? "tram.fill" : "bus.fill") } else { Text(digits(a.line)).lineLimit(1).minimumScaleFactor(0.7) }
        }
        .font(.system(size: size, weight: .bold, design: .rounded)).foregroundStyle(.white)
        .padding(.horizontal, size * 0.5).frame(minWidth: size * 2.1, minHeight: size * 1.75)
        .background(Self.ink(a.color), in: RoundedRectangle(cornerRadius: size * 0.55, style: .continuous))
    }
}
private struct RideCount: View {
    let goal: Date
    let done: Bool
    var body: some View {
        if done || goal <= Date() { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        else { Text(timerInterval: Date()...goal, countsDown: true).monospacedDigit().multilineTextAlignment(.center).foregroundStyle(.white) }
    }
}
private struct RideCard: View {
    let a: RideActivity
    let s: RideActivity.ContentState
    let done: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 12) {
                RideMark(a: a)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.stop).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                    Text(done ? L("وصلت إلى محطتك") : L("%1$@، باتجاه %2$@", hourText(s.goal, nil), a.to)).font(.subheadline).opacity(0.75).lineLimit(1).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 4)
                RideCount(goal: s.goal, done: done).font(.title2.weight(.bold)).frame(maxWidth: 96)
            }
            if !done, s.goal > a.began { ProgressView(timerInterval: a.began...s.goal, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }.tint(RideMark.ink(a.color)) }
        }
        .foregroundStyle(.white)
        .environment(\.layoutDirection, Lingo.flow)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
