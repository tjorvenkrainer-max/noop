import XCTest
import WhoopStore
@testable import Strand

final class WatchNightTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    private func day(_ key: String, sleep: Double?, hrv: Double? = nil) -> DailyMetric {
        DailyMetric(day: key, totalSleepMin: sleep, efficiency: nil, deepMin: nil, remMin: nil, lightMin: nil,
                    disturbances: nil, restingHr: nil, avgHrv: hrv, recovery: nil, strain: nil, exerciseCount: nil)
    }

    private func night(_ end: String, minutes: Int, edited: Bool = false) -> CachedSleepSession {
        let e = Int(ISO8601DateFormatter().date(from: end)!.timeIntervalSince1970)
        return CachedSleepSession(startTs: e - minutes * 60, endTs: e, efficiency: nil, restingHr: nil, avgHrv: nil,
                                  stagesJSON: "[{\"start\":\(e - minutes * 60),\"end\":\(e),\"stage\":\"light\"}]",
                                  userEdited: edited)
    }

    func testTheWatchLeadsOnlyWhereTheStrapMissedSleep() {
        XCTAssertTrue(WatchNight.watchLeads(strapMin: nil, watchMin: 400))
        XCTAssertTrue(WatchNight.watchLeads(strapMin: 120, watchMin: 400))
        XCTAssertFalse(WatchNight.watchLeads(strapMin: 400, watchMin: 430), "ordinary disagreement")
        XCTAssertFalse(WatchNight.watchLeads(strapMin: 400, watchMin: 120))
        XCTAssertFalse(WatchNight.watchLeads(strapMin: nil, watchMin: nil))
    }

    func testAStoredStrapNightCountsBeforeItsDailyTotal() {
        let watch = [day("2026-12-25", sleep: 420)]
        XCTAssertEqual(WatchNight.days(strap: [], strapSleeps: [night("2026-12-25T07:00:00Z", minutes: 430)],
                                       watch: watch, timeZone: utc), [])
        XCTAssertEqual(WatchNight.days(strap: [], strapSleeps: [night("2026-12-24T07:00:00Z", minutes: 430)],
                                       watch: watch, timeZone: utc), ["2026-12-25"])
    }

    func testANightCorrectedByHandStands() {
        XCTAssertEqual(WatchNight.days(strap: [day("2026-12-25", sleep: 200)],
                                       strapSleeps: [night("2026-12-25T07:00:00Z", minutes: 200, edited: true)],
                                       watch: [day("2026-12-25", sleep: 420)], timeZone: utc), [])
    }

    func testFillingMovesSleepAndNothingElse() {
        let filled = WatchNight.fill([day("2026-12-24", sleep: 100, hrv: 60)],
                                     from: [day("2026-12-24", sleep: 420, hrv: 99), day("2026-12-25", sleep: 400, hrv: 99)],
                                     days: ["2026-12-24", "2026-12-25"])
        XCTAssertEqual(filled.map(\.totalSleepMin), [420, 400])
        XCTAssertEqual(filled.map(\.avgHrv), [60, nil], "SDNN never enters the RMSSD column")
    }

    func testBlocksComeFromOneSourcePerNight() {
        let strap = [night("2026-12-24T07:00:00Z", minutes: 400), night("2026-12-25T07:00:00Z", minutes: 90)]
        let watch = [night("2026-12-24T07:05:00Z", minutes: 380), night("2026-12-25T07:05:00Z", minutes: 420)]
        XCTAssertEqual(WatchNight.fill(strap, from: watch, days: ["2026-12-25"], timeZone: utc), [strap[0], watch[1]])
    }
}
