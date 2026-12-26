import Foundation
import GRDB

/// Several registry rows that describe ONE physical strap, and how they become one row again.
///
/// Pairing a WHOOP a second time through the add-a-device wizard writes a new `whoop-<uuid>` row while the
/// seeded `my-whoop` row, which adopted the same Bluetooth address on its first connect, stays. Two rows
/// then answer for one strap. The link was attributed to the older row and the scoring read the active one,
/// so a day was scored from whatever few minutes had landed under the active id: every night went missing
/// while the strap streamed and synced normally.
///
/// [SourceIdentity] stops the attribution from splitting. This closes what is already split: the oldest
/// identity keeps the strap and the history recorded under the others moves onto it.
public enum SameStrapFold {

    /// Which row keeps the strap, and which rows are duplicates of it.
    public struct Plan: Equatable, Sendable {
        public let target: String
        public let sources: [String]

        public init(target: String, sources: [String]) {
            self.target = target
            self.sources = sources
        }
    }

    /// The id the seeded WHOOP row carries. Imports and computed days are keyed to it on every install, so it
    /// is the natural survivor whenever it is one of the duplicates.
    public static let canonicalId = "my-whoop"

    /// Seconds of recordings one step moves. Two hours is about 43,000 rows on a WHOOP 4.0, short enough that a
    /// live write waiting for the database is not held up past its busy timeout.
    public static let sliceSeconds = 7_200

    /// The fold the registry needs, or nil when there is nothing to do.
    ///
    /// Conservative by construction. It answers only when the ACTIVE row is a WHOOP that carries a Bluetooth
    /// address and at least one other WHOOP row carries the same one. Two straps never share an address, and
    /// a row without one is never assumed to be the active strap. With another device active nothing moves,
    /// because folding would have to promote a WHOOP over the device the wearer chose.
    ///
    /// `rows` in registry order (oldest first), which decides the survivor when the seeded row is not among
    /// the duplicates.
    public static func plan(rows: [PairedDevice]) -> Plan? {
        guard let active = rows.first(where: { $0.status == .active }),
              SourceIdentity.isWhoop(active),
              let address = address(of: active) else { return nil }
        let twins = rows.filter { SourceIdentity.isWhoop($0) && self.address(of: $0) == address }
        guard twins.count > 1 else { return nil }
        let target = twins.first(where: { $0.id == canonicalId })?.id ?? twins[0].id
        return Plan(target: target, sources: twins.map(\.id).filter { $0 != target })
    }

    private static func address(of row: PairedDevice) -> String? {
        guard let trimmed = row.peripheralId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed.uppercased()
    }
}

extension DeviceRegistryStore {

    /// Hand the strap to the surviving row: it becomes active and the duplicates are archived, in one
    /// transaction. Archived keeps every recording and keeps the row in the timeline's read union until its
    /// recordings have moved. The active row is always one of the plan's rows, so exactly one stays active.
    public func activateFoldTarget(_ plan: SameStrapFold.Plan) throws {
        try dbQueue.write { db in
            for id in plan.sources {
                try db.execute(sql: "UPDATE pairedDevice SET status = 'archived' WHERE id = ?", arguments: [id])
            }
            try db.execute(sql: "UPDATE pairedDevice SET status = 'active' WHERE id = ?", arguments: [plan.target])
        }
    }
}

extension WhoopStore {

    /// Move the oldest slice of `source`'s raw streams onto `target`. Returns the rows moved, or nil when
    /// `source` holds none, which is what ends the caller's loop.
    ///
    /// Sliced so no single transaction spans a whole history: each step commits on its own, an interrupted
    /// fold resumes at the first row that has not moved, and nothing has to remember how far it got. A second
    /// both rows recorded keeps the target's row, the rule every stream's insert already follows.
    public func moveOldestRawSlice(from source: String, to target: String,
                                   seconds: Int = SameStrapFold.sliceSeconds) async throws -> Int? {
        guard source != target, seconds > 0 else { return nil }
        return try syncWrite { db in
            var oldest: Int?
            for (_, table) in WhoopStore.rawTableKeys {
                guard let ts = try Int.fetchOne(db, sql: "SELECT MIN(ts) FROM \(table) WHERE deviceId = ?",
                                                arguments: [source]) else { continue }
                oldest = Swift.min(oldest ?? ts, ts)
            }
            guard let start = oldest else { return nil }
            let end = start + seconds
            var moved = 0
            for (_, table) in WhoopStore.rawTableKeys {
                try db.execute(sql: """
                    UPDATE OR IGNORE \(table) SET deviceId = ? WHERE deviceId = ? AND ts >= ? AND ts < ?
                    """, arguments: [target, source, start, end])
                moved += db.changesCount
                try db.execute(sql: "DELETE FROM \(table) WHERE deviceId = ? AND ts >= ? AND ts < ?",
                               arguments: [source, start, end])
            }
            return moved
        }
    }

    /// Finish a fold whose raw streams have moved: everything else keyed to `source`, its computed sibling
    /// included, follows, and the duplicate registry row goes. The same all-or-nothing re-key a serial
    /// adoption uses. Run on the store's executor because it touches every device-keyed table.
    public func finishSameStrapFold(from source: String, to target: String) async throws {
        try DeviceRegistryStore(dbQueue: dbWriter).adoptSerialIdentity(from: source, to: target)
    }
}
