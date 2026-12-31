import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MiqatWidgetBundle: WidgetBundle {
    var body: some Widget {
        MiqatLiveActivity()
        ShiftWidget()
    }
}

private let accent = Ink.cash
private let caution = Color(red: 1.0, green: 0.80, blue: 0.0), alarm = Color(red: 1.0, green: 0.27, blue: 0.23)
private func alertColor(_ s: MiqatAttributes.ContentState) -> Color {
    switch s.style { case 1: return alarm; case 2, 4: return accent; default: return caution }
}
private func alertIcon(_ s: MiqatAttributes.ContentState) -> String {
    switch s.style { case 0: return "exclamationmark.triangle.fill"; case 4: return "checkmark.circle.fill"; default: return "figure.walk" }
}
// رسائل الطريق فقط (1-3) فيها عدّاد لبداية النوبة
private func walking(_ s: MiqatAttributes.ContentState) -> Bool { (1...3).contains(s.style) }
private func shiftTimes(_ s: MiqatAttributes.ContentState) -> String { ltrd(s.shiftText ?? s.timeText, arab: s.arab) }

// لغة الجزيرة تأتي مع كل تحديث: الأداة عملية أخرى لا تعرف إعداد التطبيق
private func lang(_ s: MiqatAttributes.ContentState) -> Lang { s.lang.flatMap(Lang.init) ?? .ar }
private func say(_ s: MiqatAttributes.ContentState, _ ar: @autoclosure () -> String, _ en: @autoclosure () -> String,
                 _ de: @autoclosure () -> String, _ it: @autoclosure () -> String) -> String {
    tr(ar(), en(), de(), it(), in: lang(s))
}
private func title(_ s: MiqatAttributes.ContentState) -> String { say(s, "ميقات", "Miqat", "Miqat", "Miqat") }
private func way(_ s: MiqatAttributes.ContentState) -> LayoutDirection { lang(s).rtl ? .rightToLeft : .leftToRight }

private func mates(_ s: MiqatAttributes.ContentState) -> String? {
    guard !isDone(s), let m = s.mates else { return nil }
    return say(s, "معك ", "With ", "Mit ", "Con ") + digits(m, arab: s.arab)
}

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
    if left <= 2 * 3600 { return alarm }
    if left <= 3 * 3600 { return caution }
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
                .environment(\.locale, Locale(identifier: lang(state) != .ar ? lang(state).rawValue : state.arab ? "ar@numbers=arab" : "ar@numbers=latn"))
        }
    }
}

// أثناء النوبة: المبلغ الذي ربحته لحد الآن (يتحسب من الوقت الحالي)، قبلها وبعدها المبلغ الكامل
private func plus(_ s: MiqatAttributes.ContentState) -> String {
    guard stage(s) == "working" else { return "+" + digits("\(s.earn)", arab: s.arab) }
    let t = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), earnedSoFar(total: s.earn, start: s.start, end: s.end))
    let mark = s.arab ? "٫" : [.de, .it].contains(lang(s)) ? "," : "."
    return "+" + digits(t.replacingOccurrences(of: ".", with: mark), arab: s.arab)
}
private func clock(_ s: MiqatAttributes.ContentState) -> String {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Rome")!
    let p = c.dateComponents([.hour, .minute], from: Date())
    return ltrd(twelveHour("\(p.hour ?? 0):\(p.minute ?? 0)"), arab: s.arab)
}
private func head(_ s: MiqatAttributes.ContentState) -> String {
    switch stage(s) {
    case "done": return say(s, "انتهت نوبتك", "Shift done", "Schicht vorbei", "Turno finito")
    case "working": return say(s, "ينتهي بعد", "Ends in", "Endet in", "Finisce tra")
    default: return say(s, "نوبتك بعد", "Starts in", "Beginnt in", "Inizia tra")
    }
}
private func earnLine(_ s: MiqatAttributes.ContentState) -> String {
    switch stage(s) {
    case "done": return say(s, "أنت في فترة راحة · ربحت", "Time off · you earned", "Pause · verdient", "In pausa · guadagnati")
    // نكتبو وقت الحساب: المبلغ يبقى صحيح حتى لو تأخر التجديد
    case "working":
        let all = digits("\(s.earn)", arab: s.arab) + " €", at = clock(s)
        return say(s, "ربحت حتى \(at) من \(all)", "Earned by \(at) of \(all)", "Stand \(at), von \(all)", "Alle \(at), su \(all)")
    default: return say(s, "ستربح بعد الضرائب", "You'll earn, after tax", "Verdienst netto", "Guadagno netto")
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
                .tint(urgency(state))
        }
    }
}

// أوقات يوم كامل: كل نوبة قطعة مستقلة، فلا ينقلب ترتيب الساعات عندما تجتمع نوبتان
private struct Times: View {
    let text: String
    let arab: Bool
    let rtl: Bool
    var body: some View {
        let parts = text.components(separatedBy: " و ")
        if rtl {
            HStack(spacing: 5) {
                ForEach(Array(parts.enumerated()), id: \.offset) { i, t in
                    if i > 0 { Text("و").fontWeight(.regular).foregroundStyle(.white.opacity(0.6)) }
                    Text(ltrd(t, arab: arab)).monospacedDigit()
                }
            }
        } else {
            // سطر واحد يصغر كله معًا إذا ضاق المكان، فلا تُقطع ساعة
            Text(parts.joined(separator: "  ·  ")).monospacedDigit()
        }
    }
}

// بعد انتهاء النوبة: ما ينتظرك ومجموع الأسبوع. سطران على الأكثر، فارتفاع الجزيرة محدود
private struct DoneInfo: View {
    let state: MiqatAttributes.ContentState
    private var today: String { say(state, "اليوم", "today", "heute", "oggi") }
    private var laterToday: Bool { state.nextDay == today && !state.next.isEmpty }
    private var rest: Bool { state.tomorrow.isEmpty }

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 8) {
                if laterToday { row(today, state.next) } else { tomorrow }
                Spacer(minLength: 6)
                label(say(state, "الأسبوع", "Week", "Woche", "Sett."))
                Text(digits("\(state.week)", arab: state.arab) + " €")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(accent)
            }
            // السطر الثاني فقط إذا أضاف جديدًا: غدًا بعد نوبة المساء، أو أول نوبة بعد يوم الراحة
            if laterToday {
                HStack(spacing: 8) { tomorrow; Spacer(minLength: 0) }
            } else if rest, !state.next.isEmpty {
                HStack(spacing: 8) { row(state.nextDay, state.next); Spacer(minLength: 0) }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .environment(\.layoutDirection, way(state))
    }

    @ViewBuilder private var tomorrow: some View {
        let day = say(state, "غدًا", "tomorrow", "morgen", "domani")
        if rest {
            label(day)
            Text(say(state, "راحة", "Day off", "Frei", "Riposo")).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
        } else {
            row(day, state.tomorrow)
        }
    }

    @ViewBuilder private func row(_ day: String, _ times: String) -> some View {
        label(day)
        Times(text: times, arab: state.arab, rtl: lang(state).rtl)
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
    }

    private func label(_ t: String) -> some View {
        Text(t.firstUp).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).fixedSize()
    }
}

// وردة العروة: برعم قبل النوبة، وتتفتح معها كلما تجدّدت الجزيرة
private struct Buttonhole: View {
    let state: MiqatAttributes.ContentState
    var size: CGFloat = 38
    var body: some View {
        let part: Double = {
            switch stage(state) {
            case "done": return 1
            case "working": return 0.25 + 0.75 * Date().timeIntervalSince(state.start) / max(1, state.end.timeIntervalSince(state.start))
            default: return 0.15
            }
        }()
        Image("Rose/\(min(4, max(0, Int((part * 4).rounded()))))").resizable().frame(width: size, height: size)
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
                        Text(title(state)).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                        Text(state.timeText).font(.system(size: 19, weight: .heavy)).foregroundStyle(.white)
                    }
                    Spacer()
                }
            } else {
                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        Buttonhole(state: state, size: 54)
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
                    if let m = mates(state) {
                        Text(m).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(16)
        .environment(\.layoutDirection, way(state))
    }
}

struct MiqatLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MiqatAttributes.self) { context in
            LockCard(state: context.state)
                .activityBackgroundTint(Color(hex: 0x111114).opacity(0.94))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let st = context.state
            let alert = stage(st) == "alert"
            // الأداة في نفس الملحق: تأخذ اللغة من هنا إذا لم يسمح التوقيع بسلسلة المفاتيح
            let _ = UserDefaults.standard.set(lang(st).rawValue, forKey: "lang")
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if alert {
                        Image(systemName: alertIcon(st)).font(.system(size: 26, weight: .bold)).foregroundStyle(alertColor(st)).padding(.leading, 4)
                    } else {
                        Buttonhole(state: st, size: 46).padding(.leading, 2)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if !alert {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(head(st)).font(.system(size: 10)).foregroundStyle(.white.opacity(0.6)).fixedSize()
                            Count(state: st).font(.system(size: 17, weight: .bold, design: .rounded))
                        }.padding(.trailing, 8).padding(.top, 3)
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
                        Text(title(st)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                    } else if isDone(st) {
                        DoneInfo(state: st).padding(.horizontal, 8)
                    } else {
                        VStack(spacing: 6) {
                            Bar(state: st)
                            HStack {
                                Image(systemName: "clock.fill").foregroundStyle(.white.opacity(0.7))
                                Text(shiftTimes(st)).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white)
                                Spacer(minLength: 8)
                                Text(mates(st) ?? title(st)).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }.padding(.horizontal, 6).padding(.top, 2)
                    }
                }
            } compactLeading: {
                if alert { Image(systemName: alertIcon(st)).foregroundStyle(alertColor(st)) }
                else { Buttonhole(state: st, size: 27) }
            } compactTrailing: {
                if alert {
                    if walking(st) { Count(state: st).font(.system(size: 12, weight: .bold, design: .rounded)).frame(width: 54) } else if st.style == 4 { Text(say(st, "وصلت", "Arrived", "Da", "Arrivato")).font(.system(size: 13, weight: .heavy)).foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.7) } else { Text("!").font(.system(size: 15, weight: .heavy)).foregroundStyle(caution) }
                } else {
                    Text(plus(st) + "€").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                        .minimumScaleFactor(0.6).lineLimit(1)
                }
            } minimal: {
                if alert { Image(systemName: alertIcon(st)).foregroundStyle(alertColor(st)) }
                else { Buttonhole(state: st, size: 25) }
            }
            .keylineTint(.clear)      // بلا خط ملوّن حول الجزيرة
        }
    }
}
