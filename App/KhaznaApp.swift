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
                .overlay { if hidden { Shield() } }
                .onOpenURL(perform: open)
                .onContinueUserActivity(CSSearchableItemActionType) { a in
                    if let s = a.userInfo?[CSSearchableItemActivityIdentifier] as? String, let id = UUID(uuidString: s) { router.target = .doc(id) }
                }
                .task { if Demo.on { await Demo.fill(vault) } else { vault.load() } }
                .onChange(of: phase) { _, p in if p == .active, !Demo.on { vault.load() } }
        }
    }

    /// في مبدّل التطبيقات يظهر الختم فقط، لا وثائقك
    private var hidden: Bool { phase != .active && !FaceGate.busy }

    private func open(_ u: URL) {
        if u.isFileURL { router.target = .file(u) } else if u.scheme == "khazna" { router.target = u.host == "add" ? .add : .passport }
    }
}

private struct Shield: View {
    var body: some View {
        ZStack {
            Ink.royal.ignoresSafeArea()
            Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(Ink.gilt)
        }
        .accessibilityHidden(true)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func application(_ app: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let i = options.shortcutItem { SceneDelegate.go(i) }
        let c = UISceneConfiguration(name: nil, sessionRole: s.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let s = r.notification.request.content.userInfo["doc"] as? String
        await MainActor.run { if let id = s.flatMap(UUID.init(uuidString:)) { Router.shared.target = .doc(id) } }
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
