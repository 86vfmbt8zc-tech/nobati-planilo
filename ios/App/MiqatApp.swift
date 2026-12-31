import BackgroundTasks
import SwiftUI
import UIKit

@main
struct MiqatApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var store = Store.shared
    @Environment(\.scenePhase) private var phase
    @AppStorage("lang") private var lang = Lang.ar.rawValue

    init() {
        Language.start()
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
                if ProcessInfo.processInfo.arguments.contains("-widgetLab") { WidgetLab() } else { HomeView() }
                #else
                HomeView()
                #endif
            }
                .environmentObject(store)
                .environment(\.layoutDirection, Lang.now.rtl ? .rightToLeft : .leftToRight)
                .environment(\.locale, Lang.now.locale)
                #if DEBUG
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-dark") ? .dark
                                      : ProcessInfo.processInfo.arguments.contains("-light") ? .light : nil)
                #endif
                .onOpenURL { u in if u.scheme == "miqat", let h = u.host() { Gate.shared.open(h) } }
                .task { store.ensureDays(); await store.refresh() }
                .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                    Task { await store.heartbeat() }
                }
                .onChange(of: phase) { _, p in
                    if p == .active { store.stopRungAlarm(); Task { await store.refresh() } }
                }
        }
    }
}

/// الباب يوضع قبل أول صورة من التطبيق، والضغط المطوّل على الأيقونة يفتح صفحة بعينها
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ app: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let i = options.shortcutItem { Gate.shared.open(i.type) }
        let c = UISceneConfiguration(name: nil, sessionRole: s.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ w: UIWindowScene, performActionFor i: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        Gate.shared.open(i.type)
        completionHandler(true)
    }
}
