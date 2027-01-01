import BackgroundTasks
import SwiftUI
import UIKit
import UserNotifications

@main
struct MiqatApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var store = Store.shared
    @Environment(\.scenePhase) private var phase
    @AppStorage("lang") private var lang = Lang.ar.rawValue

    init() {
        Language.start()
        Store.shared.ensureDays()          // آخر جدول محفوظ، قبل أول رسم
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
                .onOpenURL { u in if u.scheme == "miqat", let h = u.host() { Gate.shared.open(h) } }
                .task { Attires.shared.share(); await store.refresh() }
                .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                    Task { await store.heartbeat() }
                }
                .onChange(of: phase) { _, p in
                    if p == .active { store.stopRungAlarm(); Task { await store.refresh() } }
                }
        }
    }
}

/// الضغط المطوّل على الأيقونة يفتح صفحة بعينها
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    /// جواب السؤال من الإشعار نفسه، إذا لم تكن الجزيرة متاحة. ولمس الإشعار وحده يفتح التطبيق وفيه السؤال
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        guard let what = EndIntent.What(rawValue: r.actionIdentifier), let at = r.notification.request.content.userInfo["shift"] as? Double else { return done() }
        Task { @MainActor in
            await Overtime.shared.answer(what, Date(timeIntervalSince1970: at))
            done()
        }
    }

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
