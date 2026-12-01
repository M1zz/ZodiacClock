import SwiftUI
import WidgetKit

final class RoutineStore: ObservableObject {
    @Published var routines: [Routine] {
        didSet { RoutineStorage.save(routines) }
    }

    /// Notify at the start of every routine.
    @Published private(set) var remindersOn: Bool {
        didSet {
            UserDefaults.standard.set(remindersOn, forKey: remindersKey)
            Reminders.syncRoutines(routines, enabled: remindersOn)
        }
    }

    private let remindersKey = "routines.reminders"

    init() {
        routines = RoutineStorage.load()
        remindersOn = UserDefaults.standard.bool(forKey: remindersKey)
        WatchSync.shared.send(routines)
    }

    func state(at minutes: Int) -> DayState {
        DayState(routines: routines, minutes: minutes)
    }

    func add() {
        routines.append(Routine(name: String(localized: "새 일과"), symbol: "star.fill", minutes: 12 * 60))
    }

    func reset() {
        routines = Routine.defaults
    }

    /// Turns reminders on after asking for permission; stays off if the user declines.
    func setReminders(_ on: Bool) {
        guard on else {
            remindersOn = false
            return
        }
        Reminders.requestPermission { [weak self] granted in
            self?.remindersOn = granted
        }
    }

    /// Call when editing is finished: tidy the order and push the list to reminders, widgets and the watch.
    func commit() {
        routines.sort { $0.minutes < $1.minutes }
        Reminders.syncRoutines(routines, enabled: remindersOn)
        WidgetCenter.shared.reloadAllTimelines()
        WatchSync.shared.send(routines)
    }
}
