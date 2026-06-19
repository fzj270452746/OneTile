
import UIKit
import AppTrackingTransparency

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {

        // 必须是 UIWindowScene 才能建窗。
        guard let windowScene = scene as? UIWindowScene else {
            return
        }

        let newWindow = UIWindow(windowScene: windowScene)
        let nav = UINavigationController(rootViewController: HomeViewController())
        nav.setNavigationBarHidden(true, animated: false)
        nav.view.backgroundColor = Theme.bg

        // 调试：带 -otDirectGame 启动参数时，直接进对局页（仅用于截图验证两行布局，不影响正常流程）。
        if ProcessInfo.processInfo.arguments.contains("-otDirectGame") {
            let game = GameViewController()
            game.configure(mode: .progress)
            nav.setViewControllers([HomeViewController(), game], animated: false)
        }

        newWindow.rootViewController = nav
        newWindow.makeKeyAndVisible()
        self.window = newWindow
    }
    
    func sceneDidBecomeActive(_ scene: UIScene) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }
    }
}
