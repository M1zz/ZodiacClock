import Foundation
import UserNotifications

/// Local notifications: one when the timer runs out, and one at the start of each routine.
enum Reminders {
    private static let timerID = "timer.done"
    private static let routinePrefix = "routine."

    static func requestPermission(_ completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    static func scheduleTimer(at date: Date) {
        requestPermission { granted in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "타이머")
            content.body = String(localized: "시간이 다 됐어요")
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(date.timeIntervalSinceNow, 1), repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: timerID, content: content, trigger: trigger))
        }
    }

    static func cancelTimer() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [timerID])
        center.removeDeliveredNotifications(withIdentifiers: [timerID])
    }

    /// One hour earlier, which is the day before for a routine just after midnight.
    static func hourBefore(_ minutes: Int, weekday: Int?) -> DateComponents {
        let early = (minutes + 1440 - 60) % 1440
        let day = weekday.map { minutes < 60 ? ($0 + 5) % 7 + 1 : $0 }
        return DateComponents(hour: early / 60, minute: early % 60, weekday: day)
    }

    /// Replaces every routine reminder with repeating notifications for the current list.
    static func syncRoutines(_ routines: [Routine], enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let old = requests.map(\.identifier).filter { $0.hasPrefix(routinePrefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            guard enabled else { return }

            for routine in routines {
                let content = UNMutableNotificationContent()
                content.title = routine.name
                content.body = String(localized: "지금 시작할 시간이에요")
                content.sound = .default

                // One daily notification when it happens every day, otherwise one for each weekday.
                let days: [Int?] = routine.weekdays == Routine.everyDay ? [nil] : routine.weekdays.sorted()
                for day in days {
                    let when = DateComponents(hour: routine.minutes / 60, minute: routine.minutes % 60, weekday: day)
                    let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
                    let id = routinePrefix + routine.id.uuidString + (day.map { ".\($0)" } ?? "")
                    center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))

                    if routine.hasCountdown {
                        let early = UNMutableNotificationContent()
                        early.title = routine.name
                        early.body = String(localized: "한 시간 남았어요")
                        early.sound = .default
                        let trigger = UNCalendarNotificationTrigger(dateMatching: hourBefore(routine.minutes, weekday: day), repeats: true)
                        center.add(UNNotificationRequest(identifier: id + ".early", content: early, trigger: trigger))
                    }
                }
            }
        }
    }
}

/// Lets notifications show while the app is open.
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
