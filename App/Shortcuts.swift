import AppIntents

struct KhaznaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenPassportIntent(), phrases: ["افتح جوازي في \(.applicationName)", "\(.applicationName) الجواز"],
                    shortTitle: "افتح الجواز", systemImageName: "globe")
    }
}
