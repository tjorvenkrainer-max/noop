import XCTest
import WhoopStore
@testable import Strand

final class StoredNightTests: XCTestCase {
    private let offset = 3_600

    private func ts(_ iso: String) -> Int { Int(ISO8601DateFormatter().date(from: iso)!.timeIntervalSince1970) }

    private func block(_ start: String, _ end: String, asleep: Double) -> CachedSleepSession {
        CachedSleepSession(startTs: ts(start), endTs: ts(end), efficiency: nil, restingHr: 48, avgHrv: 71,
                           stagesJSON: "{\"light\":\(asleep - 100),\"deep\":60,\"rem\":40,\"awake\":24}")
    }

    private func day(sleep: Double?) -> DailyMetric {
        DailyMetric(day: "2026-12-25", totalSleepMin: sleep, efficiency: nil, deepMin: nil, remMin: nil,
                    lightMin: nil, disturbances: nil, restingHr: nil, avgHrv: nil, recovery: nil,
                    strain: 29.2, exerciseCount: 0, steps: 4_000)
    }

    /// The reported case: the night was stored in the morning, a later pass wrote the day without sleep.
    func testAStoredNightIsKeptWhenALaterPassFindsNone() {
        let stored = [block("2026-12-25T02:15:00+01:00", "2026-12-25T11:12:00+01:00", asleep: 513),
                      block("2026-12-22T23:30:00+01:00", "2026-12-23T05:30:00+01:00", asleep: 340)]
        let blocks = StoredNight.blocks(stored, endingOn: "2026-12-25", offsetSec: offset)
        XCTAssertEqual(blocks.count, 1)
        let kept = StoredNight.restored(day(sleep: nil), from: blocks, offsetSec: offset, habitualMidsleepSec: nil)
        XCTAssertEqual(kept.totalSleepMin ?? 0, 513, accuracy: 0.01)
        XCTAssertEqual(kept.efficiency ?? 0, 513.0 / 537.0, accuracy: 0.001)
        XCTAssertEqual(kept.deepMin, 60)
        XCTAssertEqual(kept.restingHr, 48)
        XCTAssertEqual(kept.avgHrv, 71)
        XCTAssertEqual(kept.strain, 29.2)
        XCTAssertEqual(kept.steps, 4_000)
    }

    func testFreshSleepAndEmptyDaysStayAsTheyAre() {
        let blocks = [block("2026-12-25T02:15:00+01:00", "2026-12-25T11:12:00+01:00", asleep: 513)]
        let fresh = day(sleep: 400)
        XCTAssertEqual(StoredNight.restored(fresh, from: blocks, offsetSec: offset, habitualMidsleepSec: nil), fresh)
        let empty = day(sleep: nil)
        XCTAssertEqual(StoredNight.restored(empty, from: [], offsetSec: offset, habitualMidsleepSec: nil), empty)
        XCTAssertTrue(StoredNight.blocks(blocks, endingOn: "2026-12-26", offsetSec: offset).isEmpty)
    }
}
