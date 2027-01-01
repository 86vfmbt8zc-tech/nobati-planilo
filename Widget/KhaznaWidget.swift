import AppIntents
import SwiftUI
import WidgetKit

@main
struct KhaznaWidgets: WidgetBundle {
    var body: some Widget {
        SummaryWidget()
        PassportWidget()
        TransitWidget()
        FlightIsland()
        NoteIsland()
        ReadIsland()
        RideIsland()
        if #available(iOS 18.0, *) { PassportControl(); TransitControl() }
    }
}

private struct Entry: TimelineEntry { let date = Date() }
private struct Provider: TimelineProvider {
    func placeholder(in c: Context) -> Entry { Entry() }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) { completion(Entry()) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [Entry()], policy: .never)) }
}

/// زر على شاشة القفل يفتح الجواز
struct PassportWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "passport", provider: Provider()) { _ in
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "globe").font(.system(size: 25, weight: .medium)).widgetAccentable()
            }
            .widgetURL(URL(string: "khazna://passport"))
            .containerBackground(.clear, for: .widget)
            .accessibilityLabel(L("افتح الجواز"))
        }
        .configurationDisplayName("الجواز")
        .description("يفتح خزنة على جوازك مباشرة.")
        .supportedFamilies([.accessoryCircular])
    }
}

/// زر على شاشة القفل يفتح بطاقة المواصلات
struct TransitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "transit", provider: Provider()) { _ in
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "tram.fill").font(.system(size: 25, weight: .medium)).widgetAccentable()
            }
            .widgetURL(URL(string: "khazna://transit"))
            .containerBackground(.clear, for: .widget)
            .accessibilityLabel(L("افتح بطاقة المواصلات"))
        }
        .configurationDisplayName("بطاقة المواصلات")
        .description("يفتح خزنة على بطاقة المواصلات مباشرة.")
        .supportedFamilies([.accessoryCircular])
    }
}

/// زرها في مركز التحكم وعلى شاشة القفل وزر الإجراءات
@available(iOS 18.0, *)
struct TransitControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.dh4hr1.khazna.transit") {
            ControlWidgetButton(action: OpenTransitIntent()) { Label(L("افتح بطاقة المواصلات"), systemImage: "tram.fill") }
        }
        .displayName("افتح بطاقة المواصلات")
        .description("يفتح خزنة على بطاقة المواصلات مباشرة.")
    }
}

/// زر في مركز التحكم وعلى شاشة القفل وزر الإجراءات
@available(iOS 18.0, *)
struct PassportControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.dh4hr1.khazna.passport") {
            ControlWidgetButton(action: OpenPassportIntent()) { Label(L("افتح الجواز"), systemImage: "globe") }
        }
        .displayName("افتح الجواز")
        .description("يفتح خزنة على جوازك مباشرة.")
    }
}

private struct SummaryEntry: TimelineEntry { let date: Date; let data: Summary? }
private struct SummaryProvider: TimelineProvider {
    func placeholder(in c: Context) -> SummaryEntry { SummaryEntry(date: Date(), data: Summary(items: [.init(name: L("جواز سفر"), icon: "globe", ends: Date().addingTimeInterval(86400 * 210))])) }
    func getSnapshot(in c: Context, completion: @escaping (SummaryEntry) -> Void) { Lingo.refresh(); completion(SummaryEntry(date: Date(), data: Summary.read())) }
    /// عدد الأيام يتغيّر عند منتصف الليل
    func getTimeline(in c: Context, completion: @escaping (Timeline<SummaryEntry>) -> Void) {
        Lingo.refresh()
        let d = Summary.read(), day = Calendar.current.startOfDay(for: Date())
        let l = [SummaryEntry(date: Date(), data: d)] + (1...7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: day) }.map { SummaryEntry(date: $0, data: d) }
        completion(Timeline(entries: l, policy: .atEnd))
    }
}

struct SummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Summary.kind, provider: SummaryProvider()) { SummaryBody(entry: $0) }
            .configurationDisplayName("خزنة")
            .description("رحلتك القادمة، وأقرب وثيقة تنتهي صلاحيتها.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}
private struct SummaryBody: View {
    @Environment(\.widgetFamily) private var family
    let entry: SummaryEntry
    var body: some View {
        switch family {
        case .systemLarge: SummaryLarge(data: entry.data, now: entry.date).containerBackground(for: .widget) { SummaryView.ground }
        case .accessoryRectangular: SummaryLockWide(data: entry.data, now: entry.date).containerBackground(.clear, for: .widget)
        case .accessoryCircular: ZStack { AccessoryWidgetBackground(); SummaryLockRound(data: entry.data, now: entry.date) }.containerBackground(.clear, for: .widget)
        case .accessoryInline:
            if let f = entry.data?.first(entry.date) { Label(L("%1$@، %2$@", f.name, Summary.span(f.days)), systemImage: f.icon).containerBackground(.clear, for: .widget) }
            else { Label(L("خزنة"), systemImage: "lock.fill").containerBackground(.clear, for: .widget) }
        default: SummaryView(data: entry.data, now: entry.date, wide: family == .systemMedium).containerBackground(for: .widget) { SummaryView.ground }
        }
    }
}
