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
            Group {
                #if DEBUG
                if #available(iOS 18.0, *) {
                    if ProcessInfo.processInfo.arguments.contains("-liquidLab") {
                        LabRootView()
                    } else {
                        RootView()
                    }
                } else {
                    RootView()
                }
                #else
                RootView()
                #endif
            }
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .task { await store.refresh() }
                .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                    store.heartbeat()
                }
                .onChange(of: phase) { p in
                    if p == .active { Task { await store.refresh() } }
                }
        }
    }
}
