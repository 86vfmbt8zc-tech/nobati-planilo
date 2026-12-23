import AppIntents
import SwiftUI

enum Gold {
    static let ink = Color(red: 0.96, green: 0.89, blue: 0.68)
    static let ground = Color(red: 0.05, green: 0.08, blue: 0.32)
}
private let gilt = Gold.ink
private let ground = Gold.ground

/// رقم البوابة كما على لافتات المطار
struct GateMark: View {
    let gate: String
    let size: CGFloat
    var body: some View {
        Text(digits(gate)).font(.system(size: size, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1)
            .foregroundStyle(ground).padding(.horizontal, size * 0.42).frame(minWidth: size * 1.7, minHeight: size * 1.5)
            .background(gilt, in: RoundedRectangle(cornerRadius: size * 0.4, style: .continuous))
            .accessibilityLabel("البوابة " + gate)
    }
}

/// العدّ يمشي وحده بلا تحديث
struct FlightCount: View {
    let s: FlightState
    let now: FlightNow
    var body: some View {
        if let g = now.goal(s) {
            Text(timerInterval: min(Date(), g)...max(g, Date().addingTimeInterval(1)), countsDown: true).monospacedDigit().multilineTextAlignment(.center).foregroundStyle(gilt)
        } else { Image(systemName: now == .off ? "xmark" : "checkmark").foregroundStyle(gilt) }
    }
}

struct FlightCard: View {
    let a: FlightFacts
    let s: FlightState
    var t = Date()
    var island = false          // حواف الجزيرة مستديرة، فنبتعد عنها
    private var now: FlightNow { FlightNow(s, t) }

    var body: some View {
        VStack(spacing: island ? 9 : 11) {
            HStack(alignment: .center, spacing: 12) {
                if now.showsGate, !s.gate.isEmpty { GateMark(gate: s.gate, size: 24) }
                else { Image(systemName: now.icon).font(.system(size: 20, weight: .semibold)).frame(width: 42, height: 42).background(gilt.opacity(0.16), in: Circle()) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(now.title(a, s, t)).font(.headline).lineLimit(1).minimumScaleFactor(0.72)
                    Text(now.line(a, s)).font(.subheadline).opacity(0.85).lineLimit(1).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 4)
                if now.goal(s) != nil {
                    VStack(spacing: 0) {
                        FlightCount(s: s, now: now).font(.title3.weight(.bold)).frame(maxWidth: 92)
                        Text(now.goalText).font(.caption2).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            road.padding(.horizontal, island ? 10 : 0)
            if !island, a.live, now.showsGate, let t = s.at { source(t) }
        }
        .foregroundStyle(gilt)
        .environment(\.layoutDirection, .rightToLeft)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// المدينتان والطريق بينهما. الخط يمتلئ وحده في الجو
    private var road: some View {
        HStack(spacing: 10) {
            end(a.from, s.depart, a.fromZone)
            Group {
                if now == .air { ProgressView(timerInterval: s.depart...max(s.depart.addingTimeInterval(60), s.arrive), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() } }
                else { ProgressView(value: now == .landed ? 1 : 0) }
            }
            .progressViewStyle(.linear).tint(gilt)
            end(a.to, s.arrive, a.toZone)
        }
    }
    private func end(_ city: String, _ d: Date, _ z: String) -> some View {
        VStack(spacing: 0) {
            Text(city).font(.footnote.weight(.semibold)).lineLimit(1)
            Text(hourText(d, TimeZone(identifier: z))).font(.caption).opacity(0.8).monospacedDigit()
        }
        .fixedSize()
    }
    /// من أين عرفنا ومتى، وزر يسأل المطار الآن
    private func source(_ t: Date) -> some View {
        HStack(spacing: 6) {
            Text("من لوحة المطار " + hourText(t, nil)).font(.caption2).opacity(0.75)
            Spacer(minLength: 4)
            RefreshButton()
        }
    }
}

/// يسأل المطار الآن
struct RefreshButton: View {
    var body: some View {
        Button(intent: RefreshFlight()) { Label("حدّث", systemImage: "arrow.clockwise").font(.caption.weight(.semibold)).lineLimit(1).fixedSize().padding(.horizontal, 10).padding(.vertical, 4).background(gilt.opacity(0.16), in: Capsule()) }
            .buttonStyle(.plain)
    }
}
