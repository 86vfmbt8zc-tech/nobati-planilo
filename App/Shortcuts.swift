import AppIntents

struct KhaznaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenPassportIntent(), phrases: ["افتح جوازي في \(.applicationName)", "\(.applicationName) الجواز"],
                    shortTitle: "افتح الجواز", systemImageName: "globe")
        AppShortcut(intent: OpenTransitIntent(), phrases: ["افتح بطاقة المواصلات في \(.applicationName)", "\(.applicationName) المواصلات"],
                    shortTitle: "افتح بطاقة المواصلات", systemImageName: "tram.fill")
    }
}
