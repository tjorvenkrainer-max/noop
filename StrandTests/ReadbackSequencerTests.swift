import XCTest
@testable import Strand

/// #2869: ordering, retry cap and termination of the strap clock / alarm read-back exchange.
final class ReadbackSequencerTests: XCTestCase {
    func testReadWaitsForAckOrOneSecond() {
        var q = ReadbackSequencer()
        XCTAssertEqual(q.start(now: 100), [.sendSet(attempt: 1)])
        XCTAssertEqual(q.tick(now: 100.9), [])
        XCTAssertEqual(q.tick(now: 101), [.sendGet(attempt: 1)])
        XCTAssertEqual(q.acked(now: 101.2), [], "a late ack must not send a second read")
    }

    func testAckReleasesReadAndMatchConfirms() {
        var q = ReadbackSequencer()
        _ = q.start(now: 0)
        XCTAssertEqual(q.acked(now: 0.2), [.sendGet(attempt: 1)])
        XCTAssertTrue(q.isBusy(now: 0.3))
        XCTAssertEqual(q.replied(matches: true, now: 0.4), [.finished(.confirmed)])
        XCTAssertFalse(q.isBusy(now: 0.4))
        XCTAssertEqual(q.replied(matches: true, now: 0.5), [], "a duplicate reply is ignored")
    }

    func testTwoFormsWaitForBothAcks() {
        var q = ReadbackSequencer()
        _ = q.start(now: 0)
        q.expectAcks(2)
        XCTAssertEqual(q.acked(now: 0.1), [])
        XCTAssertEqual(q.acked(now: 0.2), [.sendGet(attempt: 1)])
    }

    func testMismatchRetriesThenStops() {
        var q = ReadbackSequencer()
        _ = q.start(now: 0)
        for attempt in 1...ReadbackSequencer.maxAttempts {
            XCTAssertEqual(q.acked(now: 0), [.sendGet(attempt: attempt)])
            let next = q.replied(matches: false, now: 0)
            XCTAssertEqual(next, attempt < ReadbackSequencer.maxAttempts
                           ? [.sendSet(attempt: attempt + 1)] : [.finished(.mismatch)])
        }
    }

    func testSilentStrapTerminatesInsideHardLimit() {
        var q = ReadbackSequencer()
        _ = q.start(now: 0)
        var now = 0.0
        var outcome: ReadbackSequencer.Outcome?
        for _ in 0..<20 {
            guard let next = q.nextDeadline else { break }
            now = next
            for case .finished(let o) in q.tick(now: now) { outcome = o }
        }
        XCTAssertEqual(outcome, .noReply)
        XCTAssertLessThan(now, ReadbackSequencer.hardLimit)
    }

    func testBusyExpiresWithoutAnyTick() {
        var q = ReadbackSequencer()
        _ = q.start(now: 50)
        XCTAssertTrue(q.isBusy(now: 51))
        XCTAssertFalse(q.isBusy(now: 50 + ReadbackSequencer.hardLimit))
        XCTAssertFalse(q.isBusy(now: 10), "a phone clock that jumped back must not extend the wait")
    }

    func testClockStatus() {
        let at = Date(timeIntervalSince1970: 0)
        XCTAssertTrue(StrapClockStatus.isCorrect(delta: -5))
        XCTAssertFalse(StrapClockStatus.isCorrect(delta: 6))
        XCTAssertEqual(StrapClockStatus.make(outcome: .mismatch, delta: -90, at: at),
                       StrapClockStatus(state: .wrong, deltaSeconds: -90, checkedAt: at))
        XCTAssertNil(StrapClockStatus.make(outcome: .noReply, delta: 3, at: at).deltaSeconds)
    }

    func testClockPayloads() {
        let at = Date(timeIntervalSince1970: 1_700_000_000.5)
        XCTAssertEqual(ClockSetForm.short.payload(at: at), [0x00, 0xF1, 0x53, 0x65, 0, 0, 0, 0])
        XCTAssertEqual(ClockSetForm.legacy.payload(at: at), [0x00, 0xF1, 0x53, 0x65, 0, 0, 0, 0, 0])
        XCTAssertEqual(ClockSetForm.legacySubsec.payload(at: at), [0x00, 0xF1, 0x53, 0x65, 0x00, 0x40, 0, 0, 0])
        XCTAssertEqual(ClockSetForm.forms(attempt: 1, legacyOnly: true), [.legacy])
        XCTAssertEqual(ClockSetForm.forms(attempt: 3, legacyOnly: true), [.short, .legacy], "memory never outlives a failure")
        XCTAssertEqual(ClockSetForm.getPayload(attempt: 2, sawReply: false, legacyOnly: false), [])
        XCTAssertEqual(ClockSetForm.getPayload(attempt: 2, sawReply: true, legacyOnly: false), [0x00])
    }

    func testFormMemoryKeyedToFirmware() {
        XCTAssertTrue(ClockFormMemory.legacyOnly(storedFirmware: "41.17.4.0", currentFirmware: "41.17.4.0"))
        XCTAssertFalse(ClockFormMemory.legacyOnly(storedFirmware: "41.17.4.0", currentFirmware: "41.16.3.0"))
        XCTAssertFalse(ClockFormMemory.legacyOnly(storedFirmware: "41.17.4.0", currentFirmware: nil))
        XCTAssertFalse(ClockFormMemory.shouldRecord(confirmed: false, legacyAcked: true, shortFormAcked: false))
        XCTAssertFalse(ClockFormMemory.shouldRecord(confirmed: true, legacyAcked: true, shortFormAcked: true))
    }
}
