import BackgroundTasks
import UIKit
import UserNotifications
import YearsAgoCore

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        BackgroundRefresh.register()
        // A copy left from sharing when the app was quit; no share sheet can be open yet.
        AssetExporter.removeSharedFiles()
        NotificationCenter.default.addObserver(
            forName: AppSettings.didChangeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { NotificationScheduler.shared.reschedule() }
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    // MARK: UNUserNotificationCenterDelegate

    // The system calls these on the main thread, and UIKit requires the completion handlers to be called there too.
    // The async variants must not be used: they report completion from a background thread, which makes UIKit
    // terminate the app ("Call must be made on main thread") when a notification is tapped.

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        NotificationCenter.default.post(name: .showToday, object: nil)
        completionHandler()
    }
}

extension Notification.Name {
    /// Asks every scene to show the year list, for example after a reminder was tapped.
    static let showToday = Notification.Name("ShowToday")
}
