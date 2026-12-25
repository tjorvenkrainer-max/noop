import XCTest
import WhoopStore
@testable import Strand

final class MorningSummaryTests: XCTestCase {
    private func row(_ day: String, _ source: DailyMetricSource, sleep: Double? = nil, hrv: Double? = nil,
                     rhr: Int? = nil, recovery: Double? = nil) -> SourcedDailyMetric {
        SourcedDailyMetric(metric: DailyMetric(day: day, totalSleepMin: sleep, efficiency: nil, deepMin: nil,
                                               remMin: nil, lightMin: nil, disturbances: nil, restingHr: rhr,
                                               avgHrv: hrv, recovery: recovery, strain: nil, exerciseCount: nil),
                           source: source)
    }

    private func history(_ source: DailyMetricSource, hrv: Double) -> [SourcedDailyMetric] {
        (10...16).map { row("2026-12-\($0)", source, hrv: hrv) }
    }

    func testEachDeviceIsComparedOnlyWithItself() {
        let past = history(.noopComputed, hrv: 50) + history(.appleHealth, hrv: 120)
        let strap = MorningSummary.make(rows: past + [row("2026-12-17", .noopComputed, hrv: 55),
                                                      row("2026-12-17", .appleHealth, hrv: 130)],
                                        day: "2026-12-17", goalMin: 540)
        XCTAssertEqual(strap.hrv, .init(value: 55, average: 50, fromWatch: false))
        let watch = MorningSummary.make(rows: past + [row("2026-12-17", .appleHealth, hrv: 130)],
                                        day: "2026-12-17", goalMin: 540)
        XCTAssertEqual(watch.hrv, .init(value: 130, average: 120, fromWatch: true))
    }

    func testMissingStaysMissing() {
        let s = MorningSummary.make(rows: history(.noopComputed, hrv: 50), day: "2026-12-17", goalMin: 540)
        XCTAssertNil(s.hrv)
        XCTAssertNil(s.sleepMin)
        XCTAssertEqual(s.tip, .noData)
    }

    func testAverageNeedsEnoughNightsAndIgnoresOldOnes() {
        let rows = (1...4).map { row("2026-12-0\($0)", .noopComputed, hrv: 50) }
            + [row("2026-09-01", .noopComputed, hrv: 90), row("2026-12-17", .noopComputed, hrv: 50)]
        XCTAssertEqual(MorningSummary.make(rows: rows, day: "2026-12-17", goalMin: 540).hrv?.average, nil)
    }

    func testTips() {
        func tip(_ sleep: Double?, _ recovery: Double?) -> MorningSummary.Tip {
            MorningSummary.make(rows: [row("2026-12-17", .noopComputed, sleep: sleep, recovery: recovery)],
                                day: "2026-12-17", goalMin: 540).tip
        }
        XCTAssertEqual(tip(560, 20), .recover)
        XCTAssertEqual(tip(400, 80), .sleepMore)
        XCTAssertEqual(tip(545, 80), .ready)
        XCTAssertEqual(tip(545, 50), .steady)
        XCTAssertEqual(tip(nil, 80), .steady, "no claim of being ready without the night behind it")
    }

    func testWatchWorkoutInsideAStrapWorkoutCountsOnce() {
        func workout(_ start: Int, _ end: Int, _ sport: String, _ source: String) -> WorkoutRow {
            WorkoutRow(startTs: start, endTs: end, sport: sport, source: source, durationS: Double(end - start),
                       energyKcal: nil, avgHr: nil, maxHr: nil, strain: nil, distanceM: nil, zonesJSON: nil,
                       notes: nil, steps: nil)
        }
        let strap = workout(1000, 4000, "Functional Fitness", "my-whoop")
        let same = workout(1200, 3900, "Strength Training", "apple-health")
        let later = workout(9000, 9900, "Running", "apple-health")
        XCTAssertEqual(WorkoutSource.dropWatchShadows([strap, same, later]), [strap, later])
        XCTAssertEqual(WorkoutSource.dropWatchShadows([same, later]), [same, later])
    }
}
