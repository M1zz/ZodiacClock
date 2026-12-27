import SwiftUI
import UserNotifications

@main
struct ZodiacClockApp: App {
    @UIApplicationDelegateAdaptor(Orientation.self) private var orientation

    init() {
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
        WatchSync.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
