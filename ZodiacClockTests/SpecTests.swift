import LeeoKit
import XCTest
@testable import ZodiacClock

final class SpecTests: XCTestCase {
    func testSpecIsReleasable() {
        let errors = LeeoPreflight.audit(ClockSpec.self).filter { $0.severity == .error }
        XCTAssertTrue(errors.isEmpty, "\(errors)")
    }
}
