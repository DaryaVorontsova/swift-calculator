import UIKit

protocol LongPressGestureAdder: UIGestureRecognizerDelegate {
    func addGestureRecognizer()
}

@main
class AppDelegate: UIResponder, UIApplicationDelegate, LongPressGestureAdder {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func addGestureRecognizer() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            guard
                let window = scene.windows.first(where: { $0.isKeyWindow }),
                let navigation = window.rootViewController as? UINavigationController,
                let controller = navigation.viewControllers.first as? ViewController,
                let view = controller.viewIfLoaded,
                view.gestureRecognizers?.contains(where: { $0 is UILongPressGestureRecognizer }) != true
            else { continue }

            let recognizer = UILongPressGestureRecognizer(target: controller, action: #selector(ViewController.handleLongPress(_:)))
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var touchedView = touch.view
        while let view = touchedView {
            if view is UIControl { return false }
            touchedView = view.superview
        }
        return true
    }
}
