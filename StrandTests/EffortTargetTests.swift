import XCTest
@testable import Strand

final class EffortTargetTests: XCTestCase {
    func testBandFollowsTheChargeOnBothScales() throws {
        let cases: [(charge: Double, hundred: (Int, Int), whoop: (Int, Int))] = [
            (20, (19, 48), (4, 10)), (50, (48, 67), (10, 14)), (90, (67, 86), (14, 18)),
        ]
        for c in cases {
            let band = try XCTUnwrap(EffortTarget.band(recovery: c.charge))
            let hundred = EffortTarget.ends(band, scale: .hundred)
            XCTAssertEqual(hundred.low, c.hundred.0)
            XCTAssertEqual(hundred.high, c.hundred.1)
            let whoop = EffortTarget.ends(band, scale: .whoop)
            XCTAssertEqual(whoop.low, c.whoop.0)
            XCTAssertEqual(whoop.high, c.whoop.1)
        }
    }

    func testNoChargeMeansNoTarget() {
        XCTAssertNil(EffortTarget.band(recovery: nil))
    }
}
