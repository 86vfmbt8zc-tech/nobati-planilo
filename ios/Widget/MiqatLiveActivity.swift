import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MiqatWidgetBundle: WidgetBundle {
    var body: some Widget { MiqatLiveActivity() }
}

private let enLocale = Locale(identifier: "en_US")

// عدّاد تنازلي حتى بداية النوبة، أو حتى نهايتها وقت الشغل
private struct CountText: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        let target = state.phase == "working" ? state.end : state.start
        let from = min(Date(), target)
        Text(timerInterval: from...target, pauseTime: nil, countsDown: true, showsHours: true)
            .environment(\.locale, enLocale)
            .monospacedDigit()
    }
}

private struct LockCard: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        if state.phase == "alert" {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text("ميقات يحتاجك")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                    Text(state.timeText)
                        .font(.system(size: 19, weight: .heavy))
                        .foregroundStyle(.white)
                }
                Spacer()
            }
            .padding(16)
            .environment(\.layoutDirection, .rightToLeft)
        } else { normal }
    }
    var normal: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(MiqatColor.green.opacity(0.25)).frame(width: 52, height: 52)
                Image(systemName: state.phase == "working" ? "figure.walk" : "alarm.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(state.phase == "working" ? "أنت في النوبة" : "نوبتك بعد")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                CountText(state: state)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(state.timeText)
                    .font(.system(size: 17, weight: .bold))
                    .environment(\.locale, enLocale)
                    .foregroundStyle(.white)
                Text("\(state.earn) يورو")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(Capsule().fill(MiqatColor.green))
                    .foregroundStyle(.white)
            }
        }
        .padding(16)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct MiqatLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MiqatAttributes.self) { context in
            LockCard(state: context.state)
                .activityBackgroundTint(MiqatColor.ink)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if context.state.phase == "alert" {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.orange)
                            .padding(.leading, 4)
                    } else {
                    ZStack {
                        Circle().fill(MiqatColor.green).frame(width: 44, height: 44)
                        Image(systemName: context.state.phase == "working" ? "figure.walk" : "alarm.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.leading, 4)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.phase != "alert" {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("\(context.state.earn) يورو")
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(MiqatColor.mint)
                        Text("بعد الضرائب")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.trailing, 4)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    if context.state.phase == "alert" {
                        Text(context.state.timeText)
                            .font(.system(size: 17, weight: .heavy))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                    } else {
                    VStack(spacing: 1) {
                        Text(context.state.phase == "working" ? "ينتهي بعد" : "نوبتك بعد")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                        CountText(state: context.state)
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.state.phase == "alert" {
                        Text("افتح ميقات وحدّث كلمة السر")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.orange)
                    } else {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.fill")
                            .foregroundStyle(MiqatColor.green)
                        Text(context.state.timeText)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .environment(\.locale, enLocale)
                            .foregroundStyle(.white)
                        Spacer()
                        Text("ميقات")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(MiqatColor.mint.opacity(0.8))
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 4)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.phase == "alert" ? "exclamationmark.triangle.fill" : "alarm.fill")
                    .foregroundStyle(context.state.phase == "alert" ? Color.orange : MiqatColor.green)
            } compactTrailing: {
                if context.state.phase == "alert" {
                    Text("!").font(.system(size: 15, weight: .heavy)).foregroundStyle(.orange)
                } else {
                CountText(state: context.state)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(MiqatColor.mint)
                    .frame(maxWidth: 52)
                }
            } minimal: {
                Image(systemName: context.state.phase == "alert" ? "exclamationmark.triangle.fill" : "alarm.fill")
                    .foregroundStyle(context.state.phase == "alert" ? Color.orange : MiqatColor.green)
            }
            .keylineTint(MiqatColor.green)
        }
    }
}
