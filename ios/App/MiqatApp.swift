import SwiftUI

@main
struct MiqatApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "en_US"))
                .task { await store.refresh() }
                .onChange(of: phase) { p in
                    if p == .active { Task { await store.refresh() } }
                }
        }
    }
}
