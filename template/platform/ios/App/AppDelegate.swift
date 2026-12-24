import SwiftMultiplatform
import SharedApp
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds), controller = UIViewController()
        controller.view = ComposeView(frame: window.bounds) { App() }
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
