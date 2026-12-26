import XCTest
import GRDB
@testable import WhoopStore

/// The "any WHOOP 5 beat at all" probe must be answered from the `srcChannel` index. Walking the device key
/// instead gives the same answer and reads a WHOOP 4.0's whole beat history to say no, once per scored day.
final class RrSourceProbePlanTests: XCTestCase {

    func testTheProbeUsesTheSourceIndex() async throws {
        let store = try await WhoopStore.inMemory()
        let plan = try await store.dbWriter.read { db in
            try Row.fetchAll(db, sql: "EXPLAIN QUERY PLAN SELECT \(WhoopStore.hasWhoop5RRSQL)",
                             arguments: ["d": "my-whoop"]).map { $0["detail"] as String }
        }
        XCTAssertTrue(plan.contains { $0.contains("rrInterval_source_suspect") }, "\(plan)")
        XCTAssertFalse(plan.contains { $0.contains("sqlite_autoindex_rrInterval") }, "\(plan)")
    }

    func testTheProbeStillAnswersPerDevice() async throws {
        let store = try await WhoopStore.inMemory()
        try await store.dbWriter.write { db in
            try db.execute(sql: """
                INSERT INTO rrInterval (deviceId, ts, rrMs, seq, srcChannel) VALUES
                ('four', 10, 800, 0, 8), ('four', 11, 810, 0, NULL), ('five', 10, 800, 0, 5)
                """)
        }
        let answers = try await store.dbWriter.read { db in
            try ["four", "five", "absent"].map {
                try Bool.fetchOne(db, sql: "SELECT \(WhoopStore.hasWhoop5RRSQL)", arguments: ["d": $0])
            }
        }
        XCTAssertEqual(answers, [false, true, false])
    }
}
