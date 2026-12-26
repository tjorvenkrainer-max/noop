import XCTest
import GRDB
@testable import WhoopStore

/// One strap registered twice becomes one row again, and nothing it recorded is lost on the way.
final class SameStrapFoldTests: XCTestCase {

    private let address = "AA:BB:CC:DD:EE:02"

    private func row(_ id: String, _ status: DeviceStatus, address: String? = "AA:BB:CC:DD:EE:02",
                     brand: String = "WHOOP", addedAt: Int = 0) -> PairedDevice {
        PairedDevice(id: id, brand: brand, model: "WHOOP 4.0", peripheralId: address,
                     sourceKind: .liveBLE, capabilities: [.hr], status: status,
                     addedAt: addedAt, lastSeenAt: addedAt)
    }

    // MARK: Plan

    func testTheSeededRowKeepsTheStrapWhicheverRowIsActive() {
        let repaired = SameStrapFold.plan(rows: [row("my-whoop", .archived), row("whoop-2", .active)])
        XCTAssertEqual(repaired, .init(target: "my-whoop", sources: ["whoop-2"]))
        let seededActive = SameStrapFold.plan(rows: [row("my-whoop", .active), row("whoop-2", .paired)])
        XCTAssertEqual(seededActive, .init(target: "my-whoop", sources: ["whoop-2"]))
    }

    func testWithoutTheSeededRowTheOldestPairingKeepsTheStrap() {
        let plan = SameStrapFold.plan(rows: [row("whoop-1", .paired), row("whoop-2", .paired), row("whoop-3", .active)])
        XCTAssertEqual(plan, .init(target: "whoop-1", sources: ["whoop-2", "whoop-3"]))
    }

    func testTheAddressMatchesInAnyCase() {
        let rows = [row("my-whoop", .paired, address: address.lowercased()), row("whoop-2", .active)]
        XCTAssertEqual(SameStrapFold.plan(rows: rows)?.sources, ["whoop-2"])
    }

    /// Everything that is not provably one strap twice stays untouched.
    func testNothingFoldsWithoutProof() {
        XCTAssertNil(SameStrapFold.plan(rows: []))
        XCTAssertNil(SameStrapFold.plan(rows: [row("my-whoop", .active)]))
        // Two different straps.
        XCTAssertNil(SameStrapFold.plan(rows: [row("my-whoop", .paired, address: "11"), row("whoop-2", .active)]))
        // The seeded row never adopted an address, so nothing says it is this strap.
        XCTAssertNil(SameStrapFold.plan(rows: [row("my-whoop", .paired, address: nil), row("whoop-2", .active)]))
        XCTAssertNil(SameStrapFold.plan(rows: [row("my-whoop", .paired, address: " "), row("whoop-2", .active, address: " ")]))
        // Another device is active: promoting a WHOOP over it is not this function's decision.
        XCTAssertNil(SameStrapFold.plan(rows: [row("my-whoop", .paired), row("whoop-2", .paired),
                                               row("ring", .active, address: "33", brand: "Oura")]))
        // A non-WHOOP row on the same address is not a duplicate of the strap.
        XCTAssertNil(SameStrapFold.plan(rows: [row("ring", .paired, brand: "Oura"), row("whoop-2", .active)]))
    }

    // MARK: Registry

    func testTheTargetBecomesTheOneActiveRow() throws {
        let dbq = try DatabaseQueue()
        try WhoopStore.makeMigrator().migrate(dbq)
        let registry = DeviceRegistryStore(dbQueue: dbq)
        try registry.setPeripheralId("my-whoop", peripheralId: address)
        try registry.add(row("whoop-2", .paired, addedAt: Int(Date().timeIntervalSince1970) + 10))
        try registry.setActive("whoop-2")
        let plan = try XCTUnwrap(SameStrapFold.plan(rows: registry.all()))

        try registry.activateFoldTarget(plan)

        let status = Dictionary(uniqueKeysWithValues: try registry.all().map { ($0.id, $0.status) })
        XCTAssertEqual(status, ["my-whoop": .active, "whoop-2": .archived])
        XCTAssertEqual(SameStrapFold.plan(rows: try registry.all()), plan, "the fold is still owed until the rows have moved")
    }

    // MARK: Recordings

    private func ids(_ store: WhoopStore, _ table: String) async throws -> [String: Int] {
        try await store.dbWriter.read { db in
            Dictionary(uniqueKeysWithValues: try Row.fetchAll(
                db, sql: "SELECT deviceId, COUNT(*) AS n FROM \(table) GROUP BY deviceId")
                .map { ($0["deviceId"] as String, $0["n"] as Int) })
        }
    }

    func testEveryRecordingMovesSliceBySliceAndTheDuplicateGoes() async throws {
        let store = try await WhoopStore.inMemory()
        let registry = DeviceRegistryStore(dbQueue: store.registryWriter)
        try registry.setPeripheralId("my-whoop", peripheralId: address)
        try registry.add(row("whoop-2", .paired, addedAt: Int(Date().timeIntervalSince1970) + 10))
        try registry.setActive("whoop-2")
        try await store.dbWriter.write { db in
            // Three hours on the duplicate, the middle hour also on the seeded row with another value.
            for ts in stride(from: 0, to: 10_800, by: 60) {
                try db.execute(sql: "INSERT INTO hrSample (deviceId, ts, bpm) VALUES ('whoop-2', ?, 50)", arguments: [ts])
                try db.execute(sql: "INSERT INTO gravitySample (deviceId, ts, x, y, z) VALUES ('whoop-2', ?, 0, 0, 1)", arguments: [ts])
                try db.execute(sql: "INSERT INTO rrInterval (deviceId, ts, rrMs, seq) VALUES ('whoop-2', ?, 900, 0)", arguments: [ts])
            }
            for ts in stride(from: 3_600, to: 7_200, by: 60) {
                try db.execute(sql: "INSERT INTO hrSample (deviceId, ts, bpm) VALUES ('my-whoop', ?, 60)", arguments: [ts])
            }
            // A stream that starts long after the others, so the loop has to cross a gap.
            try db.execute(sql: "INSERT INTO event (deviceId, ts, kind, payloadJSON) VALUES ('whoop-2', 900000, 'WRIST_ON', '{}')")
            // Keyed by day, not by second: moved by the finishing step, computed sibling included.
            try db.execute(sql: "INSERT INTO dayOwnership (day, deviceId, locked) VALUES ('2026-12-26', 'whoop-2', 1)")
            try db.execute(sql: "INSERT INTO hrSample (deviceId, ts, bpm) VALUES ('whoop-2-noop', 5, 55)")
        }
        let plan = try XCTUnwrap(SameStrapFold.plan(rows: registry.all()))
        try registry.activateFoldTarget(plan)

        var steps: [Int] = []
        while let moved = try await store.moveOldestRawSlice(from: "whoop-2", to: plan.target) { steps.append(moved) }

        // 120 minutes of three streams less the 60 seconds the target already held, then 60 of three, then the event.
        XCTAssertEqual(steps, [300, 180, 1])
        let raw = try await ids(store, "hrSample")
        XCTAssertEqual(raw, ["my-whoop": 180, "whoop-2-noop": 1])
        let kept = try await store.hrSamples(deviceId: "my-whoop", from: 3_600, to: 7_199, limit: 1_000)
        XCTAssertEqual(Set(kept.map(\.bpm)), [60], "a second both rows recorded keeps the surviving row's value")

        try await store.finishSameStrapFold(from: "whoop-2", to: plan.target)

        for table in ["hrSample", "gravitySample", "rrInterval", "event"] {
            let left = try await ids(store, table).keys.filter { $0.hasPrefix("whoop-2") }
            XCTAssertTrue(left.isEmpty, "\(table) still holds \(left)")
        }
        XCTAssertEqual(try registry.dayOwner("2026-12-26")?.deviceId, "my-whoop")
        XCTAssertEqual(try registry.all().map(\.id), ["my-whoop"])
        XCTAssertEqual(try registry.activeDeviceId(), "my-whoop")
        XCTAssertNil(SameStrapFold.plan(rows: try registry.all()))
    }

    func testMovingNothingEndsTheLoop() async throws {
        let store = try await WhoopStore.inMemory()
        let none = try await store.moveOldestRawSlice(from: "whoop-2", to: "my-whoop")
        XCTAssertNil(none)
        let same = try await store.moveOldestRawSlice(from: "my-whoop", to: "my-whoop")
        XCTAssertNil(same)
    }
}
