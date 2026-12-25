import BackgroundTasks
import SwiftUI

@main
struct MiqatApp: App {
    @ObservedObject private var store = Store.shared
    @Environment(\.scenePhase) private var phase

    init() {
        // لازم يكون حاضر من أول لحظة: النظام يفتح التطبيق في الخلفية وقت تخرج من البيت أو تدخل للشغل
        Task { @MainActor in _ = Commute.shared }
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
                    } else if ProcessInfo.processInfo.arguments.contains("-widgetLab") {
                        WidgetLab()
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
                #if DEBUG
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-dark") ? .dark
                                      : ProcessInfo.processInfo.arguments.contains("-light") ? .light : nil)
                #endif
                .task { await store.refresh() }
                .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                    Task { await store.heartbeat() }
                }
                .onChange(of: phase) { p in
                    if p == .active { store.stopRungAlarm(); Task { await store.refresh() } }
                }
        }
    }
}
