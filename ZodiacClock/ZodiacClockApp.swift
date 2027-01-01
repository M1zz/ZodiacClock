import LeeoKit
import SwiftUI
import UserNotifications

@main
struct ZodiacClockApp: App {
    @UIApplicationDelegateAdaptor(Orientation.self) private var orientation

    init() {
        // First, so a scheduled restore finishes before the routines are read.
        LeeoKit.bootstrap(ClockSpec.self)
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
        WatchSync.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .leeoCelebrations(appName: ClockSpec.displayName)
                .leeoSatisfactionCheck(ClockSpec.self)
                .leeoFeedbackReplyNotice(ClockSpec.self)
        }
    }
}
