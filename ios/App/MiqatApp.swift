import BackgroundTasks
import SwiftUI

@main
struct MiqatApp: App {
    @ObservedObject private var store = Store.shared
    @Environment(\.scenePhase) private var phase

    init() {
        // تحديث تلقائي يومي في الخلفية بعد ما يخلّص البوت
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Store.refreshID, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            let work = Task { @MainActor in
                await Store.shared.refresh()
                task.setTaskCompleted(success: true)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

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
