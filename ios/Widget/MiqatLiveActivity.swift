import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MiqatWidgetBundle: WidgetBundle {
    var body: some Widget { MiqatLiveActivity() }
}

private let accent = Color(red: 0.19, green: 0.82, blue: 0.40)
private let warn = Color.orange
private func alertColor(_ s: MiqatAttributes.ContentState) -> Color {
    switch s.style { case 1: return Color(red: 1.0, green: 0.27, blue: 0.23); case 2: return Color(red: 0.19, green: 0.82, blue: 0.40); case 3: return Color(red: 1.0, green: 0.80, blue: 0.0); case 4: return accent; default: return .orange }
}
private func alertIcon(_ s: MiqatAttributes.ContentState) -> String {
    switch s.style { case 0: return "exclamationmark.triangle.fill"; case 4: return "checkmark.circle.fill"; default: return "figure.walk" }
}
// رسائل الطريق فقط (1-3) فيها عدّاد لبداية النوبة
private func walking(_ s: MiqatAttributes.ContentState) -> Bool { (1...3).contains(s.style) }
private func shiftTimes(_ s: MiqatAttributes.ContentState) -> String { ltrd(s.shiftText ?? s.timeText, arab: s.arab) }

// المرحلة تُحسب من الوقت الحالي كل ما تُرسم الجزيرة، فما تبقى عالقة على نوبة انتهت
private func stage(_ s: MiqatAttributes.ContentState) -> String {
    let n = Date()
    // الرسالة تبقى لين وقتها يخلص، وبعدها الجزيرة ترجع للنوبة وحدها (ما تعلقش على «تصل قبل النوبة»)
    if s.phase == "alert", s.shiftText == nil || n < (s.noteUntil ?? .distantFuture) { return "alert" }
    if n >= s.end { return "done" }
    if n >= s.start { return "working" }
    return "before"
}
private func isDone(_ s: MiqatAttributes.ContentState) -> Bool { stage(s) == "done" }

// الهدف: بداية النوبة قبلها، ونهايتها وقت الشغل
private func target(_ s: MiqatAttributes.ContentState) -> Date { ["before", "alert"].contains(stage(s)) ? s.start : s.end }

// أصفر لما يبقى ٣ ساعات أو أقل، أحمر لما يبقى ساعتين أو أقل
private func urgency(_ s: MiqatAttributes.ContentState) -> Color {
    if isDone(s) { return accent }
    if stage(s) == "alert" { return alertColor(s) }
    let left = target(s).timeIntervalSinceNow
    if left <= 2 * 3600 { return Color(red: 1.0, green: 0.27, blue: 0.23) }
    if left <= 3 * 3600 { return Color(red: 1.0, green: 0.80, blue: 0.0) }
    return .white
}

private struct Count: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        let t = target(state)
        if isDone(state) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(accent)
        } else {
            Text(timerInterval: min(Date(), t)...t, pauseTime: nil, countsDown: true, showsHours: true)
                .monospacedDigit()
                .foregroundStyle(urgency(state))
                .multilineTextAlignment(.center)
                .environment(\.locale, Locale(identifier: state.arab ? "ar@numbers=arab" : "ar@numbers=latn"))
        }
    }
}

// أثناء النوبة: المبلغ الذي ربحته لحد الآن (يتحسب من الوقت الحالي)، قبلها وبعدها المبلغ الكامل
private func plus(_ s: MiqatAttributes.ContentState) -> String {
    guard stage(s) == "working" else { return "+" + digits("\(s.earn)", arab: s.arab) }
    let t = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), earnedSoFar(total: s.earn, start: s.start, end: s.end))
    return "+" + digits(s.arab ? t.replacingOccurrences(of: ".", with: "٫") : t, arab: s.arab)
}
private func clock(_ s: MiqatAttributes.ContentState) -> String {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Rome")!
    let p = c.dateComponents([.hour, .minute], from: Date())
    return ltrd(twelveHour("\(p.hour ?? 0):\(p.minute ?? 0)"), arab: s.arab)
}
private func head(_ s: MiqatAttributes.ContentState) -> String {
    switch stage(s) { case "done": return "انتهت نوبتك"; case "working": return "ينتهي بعد"; default: return "نوبتك بعد" }
}
private func earnLine(_ s: MiqatAttributes.ContentState) -> String {
    switch stage(s) {
    case "done": return "أنت في فترة راحة · ربحت"
    // نكتبو وقت الحساب: المبلغ يبقى صحيح حتى لو تأخر التجديد
    case "working": return "ربحت حتى \(clock(s)) من " + digits("\(s.earn)", arab: s.arab) + " €"
    default: return "راح تربح بعد الضرائب"
    }
}

// شريط يمتلئ لحاله كل ما قربت النوبة ويتغيّر لونه
private struct Bar: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        let t = target(state)
        let from = stage(state) == "before" ? t.addingTimeInterval(-3 * 3600) : state.start
        if isDone(state) {
            ProgressView(value: 1.0).progressViewStyle(.linear).tint(accent)
        } else {
            ProgressView(timerInterval: min(from, Date())...t, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.linear)
                .tint(urgency(state) == .white ? accent : urgency(state))
        }
    }
}

// بعد انتهاء النوبة: غدوة والنوبة الجاية ومجموع الأسبوع
private struct DoneInfo: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Text("غدوة").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                Text(state.tomorrow.isEmpty ? "راحة" : ltrd(state.tomorrow, arab: state.arab)).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                Spacer()
                Text("الأسبوع").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                Text(digits("\(state.week)", arab: state.arab) + " €").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(accent)
            }
            if !state.next.isEmpty {
                HStack {
                    Text("الجاية").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    Text(state.nextDay).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                    Text(ltrd(state.next, arab: state.arab)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                    Spacer()
                }
            }
        }
    }
}

// شارة اليورو الخضراء
private struct EuroBadge: View {
    var size: CGFloat = 38
    var body: some View {
        Image(systemName: "eurosign")
            .font(.system(size: size * 0.5, weight: .heavy))
            .foregroundStyle(.black)
            .frame(width: size, height: size)
            .background(Circle().fill(accent))
    }
}

// المبلغ: علامة زائد وأخضر
private struct Money: View {
    let state: MiqatAttributes.ContentState
    var size: CGFloat = 34
    var body: some View {
        HStack(spacing: 4) {
            Text(plus(state)).font(.system(size: size, weight: .heavy, design: .rounded)).foregroundStyle(accent)
            Text("€").font(.system(size: size * 0.7, weight: .bold, design: .rounded)).foregroundStyle(accent)
        }
        .minimumScaleFactor(0.6).lineLimit(1)
    }
}

// بطاقة شاشة القفل
private struct LockCard: View {
    let state: MiqatAttributes.ContentState
    var body: some View {
        Group {
            if stage(state) == "alert" {
                HStack(spacing: 14) {
                    Image(systemName: alertIcon(state)).font(.system(size: 30, weight: .bold)).foregroundStyle(alertColor(state))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ميقات").font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                        Text(state.timeText).font(.system(size: 19, weight: .heavy)).foregroundStyle(.white)
                    }
                    Spacer()
                }
            } else {
                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        EuroBadge(size: 46)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(earnLine(state)).font(.system(size: 12)).foregroundStyle(.white.opacity(0.65))
                            Money(state: state, size: 34)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(head(state)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                            Count(state: state).font(.system(size: 22, weight: .bold, design: .rounded))
                            Text(shiftTimes(state)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    if isDone(state) { DoneInfo(state: state) } else { Bar(state: state) }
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
                .activityBackgroundTint(Color.white.opacity(0.12))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let st = context.state
            let alert = stage(st) == "alert"
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if alert {
                        Image(systemName: alertIcon(st)).font(.system(size: 26, weight: .bold)).foregroundStyle(alertColor(st)).padding(.leading, 4)
                    } else {
                        EuroBadge(size: 40).padding(.leading, 4)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if !alert {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(head(st)).font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                            Count(state: st).font(.system(size: 17, weight: .bold, design: .rounded))
                        }.padding(.trailing, 4)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    if alert {
                        VStack(spacing: 2) {
                            Text(st.timeText).font(.system(size: 16, weight: .heavy)).multilineTextAlignment(.center).foregroundStyle(alertColor(st))
                            if walking(st) { Count(state: st).font(.system(size: 22, weight: .bold, design: .rounded)) }
                        }
                    } else {
                        VStack(spacing: 0) {
                            Text(earnLine(st)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                            Money(state: st, size: 34)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if alert {
                        Text("ميقات").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                    } else {
                        VStack(spacing: 6) {
                            if isDone(st) { DoneInfo(state: st) } else { Bar(state: st) }
                            HStack {
                                Image(systemName: "clock.fill").foregroundStyle(accent)
                                Text(shiftTimes(st)).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white)
                                Spacer()
                                Text("ميقات").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.55))
                            }
                        }.padding(.horizontal, 6).padding(.top, 2)
                    }
                }
            } compactLeading: {
                if alert { Image(systemName: alertIcon(st)).foregroundStyle(alertColor(st)) }
                else { EuroBadge(size: 22) }
            } compactTrailing: {
                if alert {
                    if walking(st) { Count(state: st).font(.system(size: 12, weight: .bold, design: .rounded)).frame(width: 54) } else if st.style == 4 { Text("وصلت").font(.system(size: 13, weight: .heavy)).foregroundStyle(accent) } else { Text("!").font(.system(size: 15, weight: .heavy)).foregroundStyle(warn) }
                } else {
                    Text(plus(st) + "€").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                        .minimumScaleFactor(0.6).lineLimit(1)
                }
            } minimal: {
                if alert { Image(systemName: alertIcon(st)).foregroundStyle(alertColor(st)) }
                else { EuroBadge(size: 20) }
            }
            .keylineTint(alert ? alertColor(st) : accent)
        }
    }
}
