import XCTest

final class Demo: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.leeo.ZodiacClock")
    let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    }

    func pause(_ s: Double) { Thread.sleep(forTimeInterval: s) }

    func allowIfAsked() {
        for name in ["Allow", "허용"] {
            let b = board.buttons[name]
            if b.waitForExistence(timeout: 2) { pause(1); b.tap(); return }
        }
    }

    /// The new routine is the last row; bring its controls on screen.
    func reveal(_ e: XCUIElement) {
        for _ in 0..<12 where !(e.exists && e.isHittable) { app.swipeUp(velocity: 900) }
        pause(0.8)
    }

    func test1Flow() throws {
        XCUIDevice.shared.press(.home)
        pause(1.5)
        app.launch()
        pause(3.5)

        // Exact time and back.
        let dial = app.buttons.matching(NSPredicate(format: "label CONTAINS 'time'")).firstMatch
        XCTAssertTrue(dial.waitForExistence(timeout: 5))
        dial.tap(); pause(3)
        dial.tap(); pause(2)

        // Visual timer.
        app.buttons["Timer"].tap(); pause(2)
        app.buttons.matching(NSPredicate(format: "label CONTAINS '10 min'")).firstMatch.tap()
        allowIfAsked(); pause(5)
        app.buttons["Close"].tap(); pause(2.5)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'min left'")).firstMatch.tap(); pause(2)
        app.buttons["Stop"].tap(); pause(1.5)
        app.buttons["Close"].tap(); pause(1.5)

        // Routines: reminder, then a new routine 25 minutes from now.
        app.buttons["Routines"].tap(); pause(2)
        let remind = app.switches["Notify when a routine starts"].firstMatch
        if (remind.value as? String) == "0" {
            remind.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
            allowIfAsked(); pause(1.5)
        }
        let add = app.buttons["Add routine"]
        reveal(add); add.tap(); pause(1.5)

        let named = app.textFields.matching(NSPredicate(format: "value == 'New routine'"))
        reveal(named.firstMatch)
        named.firstMatch.tap(); pause(1)
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "Piano practice\n"); pause(1.5)

        reveal(app.datePickers.element(boundBy: app.datePickers.count - 1))
        let picker = app.datePickers.element(boundBy: app.datePickers.count - 1)
        picker.buttons.firstMatch.tap(); pause(1.5)
        let target = Date().addingTimeInterval(25 * 60)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX")
        let wheels = app.pickerWheels
        f.dateFormat = "h"; wheels.element(boundBy: 0).adjust(toPickerWheelValue: f.string(from: target))
        f.dateFormat = "mm"; wheels.element(boundBy: 1).adjust(toPickerWheelValue: f.string(from: target))
        f.dateFormat = "a"; wheels.element(boundBy: 2).adjust(toPickerWheelValue: f.string(from: target))
        pause(1.5)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.09)).tap(); pause(1.5)

        app.buttons["Done"].firstMatch.tap(); pause(5)
        dial.tap(); pause(3); dial.tap(); pause(2)

        // Everything is still there after a relaunch.
        XCUIDevice.shared.press(.home); pause(1.5)
        app.terminate(); app.launch(); pause(4)
    }

    /// Puts the phone back as it was.
    func test2Cleanup() throws {
        app.launch(); pause(1)
        app.buttons["Routines"].tap(); pause(1)
        let mine = app.textFields.matching(NSPredicate(format: "value == 'Piano practice'")).firstMatch
        for _ in 0..<12 where !(mine.exists && mine.isHittable) { app.swipeUp() }
        mine.swipeLeft(); pause(1)
        app.buttons["Delete"].firstMatch.tap(); pause(1)
        XCTAssertFalse(mine.exists)
        let remind = app.switches["Notify when a routine starts"].firstMatch
        for _ in 0..<12 where !(remind.exists && remind.isHittable) { app.swipeDown() }
        if (remind.value as? String) == "1" { remind.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); pause(1) }
        app.buttons["Done"].firstMatch.tap(); pause(1)
    }
}
