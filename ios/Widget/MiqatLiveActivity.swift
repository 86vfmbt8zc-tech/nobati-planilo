import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MiqatWidgetBundle: WidgetBundle {
    var body: some Widget { MiqatLiveActivity() }
}

private let accent = Color(red: 0.19, green: 0.82, blue: 0.40)
private let warn = Color.orange

// الهدف: بداية النوبة قبلها، ونهايتها وقت الشغل
private func target(_ s: MiqatAttributes.ContentState) -> Date { s.phase == "working" ? s.end : s.start }

// أصفر لما يبقى ٣ ساعات أو أقل، أحمر لما يبقى ساعتين أو أقل
private func urgency(_ s: MiqatAttributes.ContentState) -> Color {
    let left = target(s).timeIntervalSinceNow
    if left <= 2 * 3600 { return Color(red: 1.0, green: 0.27, blue: 0.23) }
    if left <= 3 * 3600 { return Color(red: 1.0, green: 0.80, blue: 0.0) }
    return .white
}

private struct Count: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        let t = target(state)
        Text(timerInterval: min(Date(), t)...t, pauseTime: nil, countsDown: true, showsHours: true)
            .monospacedDigit()
            .foregroundStyle(urgency(state))
            .multilineTextAlignment(.center)
    }
}

// حلقة تقدّم حتى الهدف
private struct Ring: View {
    let state: MiqatAttributes.ContentState
    var size: CGFloat = 44
    var body: some View {
        let t = target(state)
        let from = state.phase == "working" ? state.start : t.addingTimeInterval(-3 * 3600)
        ZStack {
            ProgressView(timerInterval: min(from, Date())...t, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.circular)
                .tint(accent)
            Image(systemName: state.phase == "working" ? "figure.walk" : "bell.fill")
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

private func money(_ s: MiqatAttributes.ContentState) -> String { loc("\(s.earn)") + " يورو" }
private func head(_ s: MiqatAttributes.ContentState) -> String { s.phase == "working" ? "ينتهي بعد" : "نوبتك بعد" }

// بطاقة شاشة القفل
private struct LockCard: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        Group {
            if state.phase == "alert" {
                HStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 30, weight: .bold)).foregroundStyle(warn)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ميقات يحتاجك").font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                        Text(state.timeText).font(.system(size: 19, weight: .heavy)).foregroundStyle(.white)
                    }
                    Spacer()
                }
            } else {
                switch state.style {
                case 1:
                    HStack(spacing: 16) {
                        Ring(state: state, size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(head(state)).font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                            Count(state: state).font(.system(size: 32, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        }
                        Spacer()
                        Text(ltr(state.timeText)).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                    }
                case 2:
                    VStack(spacing: 4) {
                        Text(head(state)).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6))
                        Count(state: state).font(.system(size: 46, weight: .thin, design: .rounded)).foregroundStyle(.white)
                    }.frame(maxWidth: .infinity)
                case 3:
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("تكسب اليوم").font(.system(size: 13)).foregroundStyle(.white.opacity(0.65))
                            Text(money(state)).font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(ltr(state.timeText)).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                            Count(state: state).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                        }
                    }
                default:
                    HStack(spacing: 14) {
                        Image(systemName: state.phase == "working" ? "figure.walk" : "alarm.fill")
                            .font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 52, height: 52).background(Circle().fill(accent.opacity(0.35)))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(head(state)).font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                            Count(state: state).font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(ltr(state.timeText)).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                            Text(money(state)).font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 10).padding(.vertical, 3)
                                .background(Capsule().fill(accent)).foregroundStyle(.black)
                        }
                    }
                }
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
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let st = context.state
            let alert = st.phase == "alert"
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if alert {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 26, weight: .bold)).foregroundStyle(warn).padding(.leading, 4)
                    } else if st.style == 1 {
                        Ring(state: st, size: 46).padding(.leading, 4)
                    } else if st.style == 3 {
                        Image(systemName: "eurosign.circle.fill").font(.system(size: 30)).foregroundStyle(accent).padding(.leading, 4)
                    } else {
                        Image(systemName: st.phase == "working" ? "figure.walk" : "alarm.fill")
                            .font(.system(size: 20, weight: .bold)).foregroundStyle(.black)
                            .frame(width: 42, height: 42).background(Circle().fill(accent)).padding(.leading, 4)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if !alert {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(money(st)).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                            Text("بعد الضرائب").font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                        }.padding(.trailing, 4)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    if alert {
                        Text(st.timeText).font(.system(size: 16, weight: .heavy)).multilineTextAlignment(.center).foregroundStyle(.white)
                    } else {
                        VStack(spacing: 0) {
                            Text(head(st)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                            Count(state: st).font(.system(size: st.style == 2 ? 34 : 28, weight: st.style == 2 ? .thin : .heavy, design: .rounded)).foregroundStyle(.white)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if alert {
                        Text("ميقات").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                    } else {
                        HStack {
                            Image(systemName: "clock.fill").foregroundStyle(accent)
                            Text(ltr(st.timeText)).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
                            Spacer()
                            Text("ميقات").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.55))
                        }.padding(.horizontal, 6).padding(.top, 2)
                    }
                }
            } compactLeading: {
                if alert { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(warn) }
                else if st.style == 1 { Ring(state: st, size: 20) }
                else if st.style == 3 { Image(systemName: "eurosign.circle.fill").foregroundStyle(accent) }
                else { Image(systemName: st.phase == "working" ? "figure.walk" : "alarm.fill").foregroundStyle(accent) }
            } compactTrailing: {
                if alert {
                    Text("!").font(.system(size: 15, weight: .heavy)).foregroundStyle(warn)
                } else if st.style == 3 {
                    Text(loc("\(st.earn)") + "€").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(accent)
                } else {
                    Count(state: st)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5).lineLimit(1)
                        .frame(width: 58)
                }
            } minimal: {
                if alert { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(warn) }
                else if st.style == 1 { Ring(state: st, size: 20) }
                else { Image(systemName: st.phase == "working" ? "figure.walk" : "alarm.fill").foregroundStyle(accent) }
            }
            .keylineTint(alert ? warn : accent)
        }
    }
}
