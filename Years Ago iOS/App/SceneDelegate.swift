import UIKit
import YearsAgoCore

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private var navigationController: UINavigationController?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let navigationController = UINavigationController(rootViewController: YearListViewController())
        navigationController.navigationBar.prefersLargeTitles = true
        self.navigationController = navigationController

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = navigationController
        window.makeKeyAndVisible()
        self.window = window

        NotificationCenter.default.addObserver(self, selector: #selector(showToday), name: .showToday, object: nil)
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        NotificationScheduler.shared.reschedule()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        BackgroundRefresh.schedule()
    }

    /// Closes everything on top of the year list.
    @objc private func showToday() {
        guard let navigationController else { return }
        navigationController.dismiss(animated: false)
        navigationController.popToRootViewController(animated: false)
    }
}
