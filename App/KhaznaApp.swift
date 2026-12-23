import BackgroundTasks
import CoreSpotlight
import SwiftUI
import UIKit
import UserNotifications

@main
struct KhaznaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var vault = Vault.shared
    @StateObject private var router = Router.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            WalletView()
                .environmentObject(vault)
                .environmentObject(router)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(Demo.dark ? .dark : nil)
                .onOpenURL(perform: open)
                .onContinueUserActivity(CSSearchableItemActionType) { a in
                    if let s = a.userInfo?[CSSearchableItemActivityIdentifier] as? String, let id = UUID(uuidString: s) { router.target = .doc(id) }
                }
                .task { if Demo.on { await Demo.fill(vault) } else { vault.load() } }
                .onChange(of: phase) { _, p in
                    if p == .active, !Demo.on { vault.load() }
                    if p == .active { FlightDay.shared.appear() } else if p == .background { FlightDay.shared.vanish(); FlightDay.shared.schedule() }
                }
        }
    }

    private func open(_ u: URL) {
        if u.isFileURL { router.target = .file(u); return }
        guard u.scheme == "khazna" else { return }
        // khazna://link?https://… من اختصار أو من تطبيق آخر
        if u.host == "link", let l = u.query(percentEncoded: false).flatMap(Links.first) { router.target = .link(l); return }
        let id = UUID(uuidString: u.lastPathComponent)
        if u.host == "trip", let id { router.target = .trip(id) } else if u.host == "doc", let id { router.target = .doc(id) } else if u.host != "home" { router.target = u.host == "add" ? .add : .passport }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        RefreshFlight.run = { await FlightDay.shared.refresh(quiet: true) }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: FlightDay.task, using: nil) { t in
            let job = Task { @MainActor in
                FlightDay.shared.schedule()
                await FlightDay.shared.background()
                await Inbox.shared.background()
                t.setTaskCompleted(success: true)
            }
            t.expirationHandler = { job.cancel() }
        }
        ReadLive.clean()
        // قد يكون النظام أيقظنا لأنك دخلت المطار
        FlightDay.shared.wake()
        // بقايا مشاركة لم تكتمل
        let tmp = FileManager.default.temporaryDirectory
        for f in (try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
        return true
    }
    func application(_ app: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let i = options.shortcutItem { SceneDelegate.go(i) }
        let c = UISceneConfiguration(name: nil, sessionRole: s.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let i = r.notification.request.content.userInfo, d = i["doc"] as? String, t = i["trip"] as? String
        await MainActor.run {
            if let id = t.flatMap(UUID.init(uuidString:)) { Router.shared.target = .trip(id) } else if let id = d.flatMap(UUID.init(uuidString:)) { Router.shared.target = .doc(id) }
        }
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}

/// الضغط المطوّل على أيقونة التطبيق
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    @MainActor static func go(_ i: UIApplicationShortcutItem) { Router.shared.target = i.type == "add" ? .add : .passport }
    func windowScene(_ w: UIWindowScene, performActionFor i: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        SceneDelegate.go(i)
        completionHandler(true)
    }
}
