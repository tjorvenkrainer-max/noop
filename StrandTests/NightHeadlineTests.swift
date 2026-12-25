import XCTest
import WhoopStore
@testable import Strand

final class NightHeadlineTests: XCTestCase {
    private let vienna = TimeZone(identifier: "Europe/Vienna")!

    private func ts(_ iso: String) -> Int { Int(ISO8601DateFormatter().date(from: iso)!.timeIntervalSince1970) }

    private func block(_ start: String, _ end: String, asleep: Double) -> CachedSleepSession {
        CachedSleepSession(startTs: ts(start), endTs: ts(end), efficiency: nil, restingHr: nil, avgHrv: nil,
                           stagesJSON: "{\"light\":\(asleep),\"deep\":0,\"rem\":0,\"awake\":10}")
    }

    private func make(_ blocks: [CachedSleepSession], strap: Double? = nil, watch: Double? = nil) -> NightHeadline? {
        NightHeadline.make(day: "2026-12-25", blocks: blocks, strapMin: strap, watchMin: watch, goalMin: 540,
                           habitualMidsleepSec: nil, timeZone: vienna)
    }

    /// The reported case: the night is stored, the day's totals are not published yet.
    func testAStoredNightShowsBeforeTheDailyTotal() {
        let night = block("2026-12-25T02:15:00+01:00", "2026-12-25T11:12:00+01:00", asleep: 515)
        let h = make([night])
        XCTAssertEqual(h, NightHeadline(asleepMin: 515, bedTs: night.startTs, wakeTs: night.endTs, goalMin: 540))
        XCTAssertEqual(h?.shortfallMin, 25)
    }

    func testTheDailyTotalWinsAndTheGoalCaps() {
        let night = block("2026-12-24T22:30:00+01:00", "2026-12-25T08:30:00+01:00", asleep: 500)
        let h = make([night], strap: 560, watch: 300)
        XCTAssertEqual(h?.asleepMin, 560)
        XCTAssertEqual(h?.shortfallMin, 0)
    }

    func testAnotherDaysNightNeverStandsInForThisOne() {
        XCTAssertNil(make([block("2026-12-23T23:00:00+01:00", "2026-12-24T07:00:00+01:00", asleep: 450)]))
        XCTAssertNil(make([], strap: 0, watch: 0))
    }

    /// Two fragments with half an hour out of bed between them; the one-minute light span folds away.
    func testTheCourseJoinsFragmentsAndDropsHairlines() {
        let bed = ts("2026-12-25T01:00:00+01:00")
        func part(_ from: Int, _ spans: [(String, Int)]) -> CachedSleepSession {
            var at = bed + from
            let json = spans.map { stage, seconds -> String in
                defer { at += seconds }
                return "{\"start\":\(at),\"end\":\(at + seconds),\"stage\":\"\(stage)\"}"
            }
            return CachedSleepSession(startTs: bed + from, endTs: at, efficiency: nil, restingHr: nil, avgHrv: nil,
                                      stagesJSON: "[" + json.joined(separator: ",") + "]")
        }
        let h = make([part(0, [("light", 3600), ("deep", 7200), ("light", 60)]), part(12_660, [("rem", 7200)])])
        XCTAssertEqual(h?.course, [.init(stage: .light, seconds: 3600), .init(stage: .deep, seconds: 7260),
                                   .init(stage: .awake, seconds: 1800), .init(stage: .rem, seconds: 7200)])
        XCTAssertEqual(h?.asleepMin, 301)
    }

    func testTheWatchFillsInWithoutClockTimes() {
        XCTAssertEqual(make([], watch: 420), NightHeadline(asleepMin: 420, bedTs: nil, wakeTs: nil, goalMin: 540,
                                                              fromWatch: true))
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
