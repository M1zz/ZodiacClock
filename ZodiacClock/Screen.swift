import SwiftUI

/// The phone is portrait only, except while the clock is standing. The iPad turns freely.
final class Orientation: NSObject, UIApplicationDelegate {
    private static var landscapeAllowed = false

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .pad { return .all }
        return Self.landscapeAllowed ? .allButUpsideDown : .portrait
    }

    static func allowLandscape(_ allowed: Bool) {
        landscapeAllowed = allowed
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            if !allowed, UIDevice.current.userInterfaceIdiom == .phone {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
            }
        }
    }
}

extension View {
    /// Stops the device from locking itself while this view is on screen and `active`.
    func keepsScreenOn(_ active: Bool = true) -> some View {
        onChange(of: active, initial: true) { _, on in
            UIApplication.shared.isIdleTimerDisabled = on
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}
