import AppIntents
import SwiftUI
import WidgetKit

@main
struct KhaznaWidgets: WidgetBundle {
    var body: some Widget {
        PassportWidget()
        if #available(iOS 18.0, *) { PassportControl() }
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
            .accessibilityLabel("افتح الجواز")
        }
        .configurationDisplayName("الجواز")
        .description("يفتح خزنة على جوازك مباشرة.")
        .supportedFamilies([.accessoryCircular])
    }
}

/// زر في مركز التحكم وعلى شاشة القفل وزر الإجراءات
@available(iOS 18.0, *)
struct PassportControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.dh4hr1.khazna.passport") {
            ControlWidgetButton(action: OpenPassportIntent()) { Label("افتح الجواز", systemImage: "globe") }
        }
        .displayName("افتح الجواز")
        .description("يفتح خزنة على جوازك مباشرة.")
    }
}
