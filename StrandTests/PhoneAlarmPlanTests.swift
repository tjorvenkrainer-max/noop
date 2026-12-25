import XCTest
@testable import Strand

final class PhoneAlarmPlanTests: XCTestCase {
    func testEveryDayIsOneAlarm() {
        XCTAssertEqual(PhoneAlarmPlan.slots(minutes: 420, weekdays: [], overrides: [:]),
                       [.init(minutes: 420, weekdays: [1, 2, 3, 4, 5, 6, 7])])
    }

    func testOverrideSplitsItsDayOff() {
        XCTAssertEqual(PhoneAlarmPlan.slots(minutes: 420, weekdays: [2, 3, 7], overrides: [7: 600, 4: 300]),
                       [.init(minutes: 420, weekdays: [2, 3]), .init(minutes: 600, weekdays: [7])])
    }

    func testInvalidInputIsIgnored() {
        XCTAssertEqual(PhoneAlarmPlan.slots(minutes: 420, weekdays: [9], overrides: [:]), [])
        XCTAssertEqual(PhoneAlarmPlan.slots(minutes: 420, weekdays: [2], overrides: [2: 5000]),
                       [.init(minutes: 420, weekdays: [2])])
    }
}
