import SwiftUI
import UserNotifications

@main
struct ZodiacClockApp: App {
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
