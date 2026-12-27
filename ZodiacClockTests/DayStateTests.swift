import SwiftUI
import XCTest
@testable import ZodiacClock

private let calendar = Calendar(identifier: .gregorian)

/// A date in the week of Sunday 4 January 2026. `weekday` 1 = Sunday ... 7 = Saturday.
private func at(_ hour: Int, _ minute: Int = 0, weekday: Int = 2) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 1, day: 3 + weekday, hour: hour, minute: minute))!
}

private let wake = Routine(name: "wake", symbol: "sun.max.fill", minutes: 7 * 60)
private let leave = Routine(name: "leave", symbol: "backpack.fill", minutes: 8 * 60 + 30, weekdays: Routine.workdays)
private let lunch = Routine(name: "lunch", symbol: "fork.knife", minutes: 12 * 60)
private let sleep = Routine(name: "sleep", symbol: "moon.stars.fill", minutes: 23 * 60, isSleep: true)
private let day = [lunch, sleep, wake, leave]

private func state(_ date: Date, _ routines: [Routine] = day) -> DayState {
    DayState(routines: routines, date: date, calendar: calendar)
}

/// "Now" is only what is really happening now.
final class NowAndNextTests: XCTestCase {
    func testRoutineIsNowForAnHourThenOnlyNextRemains() {
        XCTAssertEqual(state(at(8, 30)).current, leave)
        XCTAssertEqual(state(at(9, 29)).current, leave)
        XCTAssertNil(state(at(9, 30)).current)
        XCTAssertEqual(state(at(9, 30)).next, lunch)
    }

    func testSleepLastsThroughMidnightUntilWaking() {
        XCTAssertTrue(state(at(23)).isSleeping)
        XCTAssertTrue(state(at(3)).isSleeping)
        XCTAssertFalse(state(at(7)).isSleeping)
    }

    func testSleepEndsEvenWithoutAWakingRoutine() {
        XCTAssertTrue(state(at(10, weekday: 3), [sleep]).isSleeping)
        XCTAssertFalse(state(at(11, weekday: 3), [sleep]).isSleeping)
    }

    func testNoRoutines() {
        let empty = state(at(9), [])
        XCTAssertNil(empty.current)
        XCTAssertNil(empty.next)
        XCTAssertNil(empty.lastHourMinutes)
    }
}

/// The wedge: a full circle is one hour, and it only appears in the last hour.
final class LastHourTests: XCTestCase {
    func testWedgeAppearsInTheLastHourAndShrinks() {
        XCTAssertNil(state(at(10, 59)).lastHourMinutes)
        XCTAssertEqual(state(at(11)).lastHourMinutes, 60)
        XCTAssertEqual(state(at(11, 45)).lastHourMinutes, 15)
        XCTAssertEqual(state(at(11, 59)).lastHourMinutes, 1)
        XCTAssertNil(state(at(12)).lastHourMinutes)
    }

    func testNoCountdownDuringSleep() {
        XCTAssertNil(state(at(6, 30)).lastHourMinutes)
    }
}

/// Only the routines that must not come as a surprise count down, and nothing smaller hides them.
final class CountdownChoiceTests: XCTestCase {
    private let teeth = Routine(name: "teeth", symbol: "star.fill", minutes: 8 * 60 + 10, hasCountdown: false)

    func testRoutineWithoutCountdownShowsNoWedge() {
        XCTAssertEqual(state(at(8), [teeth]).next, teeth)
        XCTAssertNil(state(at(8), [teeth]).lastHourMinutes)
    }

    func testLastHourBeforeLeavingIsNotHiddenByASmallerRoutine() {
        XCTAssertEqual(state(at(7, 20), [teeth, leave]).next, teeth)
        for minute in [30, 45] {
            XCTAssertEqual(state(at(7, minute), [teeth, leave]).next, leave)
            XCTAssertEqual(state(at(7, minute), [teeth, leave]).lastHourMinutes, 90 - minute)
        }
        XCTAssertEqual(state(at(8, 10), [teeth, leave]).current, teeth)
        XCTAssertEqual(state(at(8, 10), [teeth, leave]).lastHourMinutes, 20)
    }

    func testEarlyReminderIsAnHourBeforeEvenAcrossMidnight() {
        XCTAssertEqual(Reminders.hourBefore(510, weekday: 2), DateComponents(hour: 7, minute: 30, weekday: 2))
        XCTAssertEqual(Reminders.hourBefore(30, weekday: 1), DateComponents(hour: 23, minute: 30, weekday: 7))
        XCTAssertEqual(Reminders.hourBefore(30, weekday: nil), DateComponents(hour: 23, minute: 30))
    }
}

/// The standing screen shows what is running out, stays on, and goes back to the clock by itself.
final class StandTests: XCTestCase {
    private var saved: Any?
    override func setUp() { saved = UserDefaults.standard.object(forKey: "timer.end") }
    override func tearDown() { UserDefaults.standard.set(saved, forKey: "timer.end") }

    private func timer(endingIn seconds: Double?, from now: Date) -> TimerStore {
        UserDefaults.standard.set(seconds.map { now.addingTimeInterval($0).timeIntervalSince1970 }, forKey: "timer.end")
        return TimerStore()
    }

    func testFaceFollowsWhatIsRunningOut() {
        let now = Date()
        let quiet = state(at(10)), soon = state(at(11, 45))
        let none = timer(endingIn: nil, from: now)
        XCTAssertEqual(StandFace(day: quiet, timer: none, now: now), .dial)
        XCTAssertEqual(StandFace(day: soon, timer: none, now: now), .lastHour(minutes: 15))

        let running = timer(endingIn: 300, from: now)
        XCTAssertEqual(StandFace(day: soon, timer: running, now: now), .timer)
        XCTAssertEqual(StandFace(day: soon, timer: running, now: now.addingTimeInterval(310)), .timerDone)
        XCTAssertEqual(StandFace(day: soon, timer: running, now: now.addingTimeInterval(400)), .lastHour(minutes: 15))
    }

    @MainActor
    func testScreenStaysOnOnlyWhileStanding() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: StandView(store: RoutineStore(), timer: TimerStore()))
        window.isHidden = false
        try await Task.sleep(for: .seconds(1))
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        window.rootViewController = UIViewController()
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        window.isHidden = true
    }
}

/// Routines only happen on their own weekdays.
final class WeekdayTests: XCTestCase {
    func testWorkdayRoutineIsSkippedOnSaturday() {
        XCTAssertEqual(state(at(8), day).next, leave)
        XCTAssertEqual(state(at(8, weekday: 7), day).next, lunch)
        XCTAssertNotEqual(state(at(8, 30, weekday: 7), day).current, leave)
    }

    func testWeekWrapsFromSaturdayToSunday() {
        XCTAssertEqual(state(at(23, 30, weekday: 7)).next, wake)
        XCTAssertTrue(state(at(1, weekday: 1)).isSleeping)
    }

    func testRoutineMoreThanADayAwayIsNotNext() {
        XCTAssertNil(state(at(9, 30, weekday: 6), [leave]).next)
    }
}

/// Routines survive saving, including lists from before weekdays existed.
final class RoutineStorageTests: XCTestCase {
    func testRoundTrip() throws {
        let data = try XCTUnwrap(RoutineStorage.encode(day))
        XCTAssertEqual(RoutineStorage.decode(data), day)
    }

    func testListWithoutWeekdaysHappensEveryDay() throws {
        let old = #"[{"id":"6B3F0C1E-3C0B-4B8E-9C53-0F7E5C2B1A10","name":"wake","symbol":"star.fill","minutes":420,"isSleep":false}]"#
        let routine = try XCTUnwrap(RoutineStorage.decode(Data(old.utf8))?.first)
        XCTAssertEqual(routine.weekdays, Routine.everyDay)
        XCTAssertEqual(routine.minutes, 420)
        XCTAssertTrue(routine.hasCountdown)
    }
}

/// The timer keeps its end time when the app is closed and opened again.
final class TimerTests: XCTestCase {
    func testTimerSurvivesRelaunchAndFinishes() throws {
        let key = "timer.end"
        let saved = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }

        let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded())
        UserDefaults.standard.set(now.addingTimeInterval(600).timeIntervalSince1970, forKey: key)
        let timer = TimerStore()
        XCTAssertTrue(timer.isRunning(at: now))
        XCTAssertEqual(timer.minutesLeft(at: now), 10)
        XCTAssertTrue(timer.isFinished(at: now.addingTimeInterval(601)))
    }
}
