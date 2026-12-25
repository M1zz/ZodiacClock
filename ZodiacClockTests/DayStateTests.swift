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
