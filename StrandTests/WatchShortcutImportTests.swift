import XCTest
import WhoopStore
@testable import Strand

final class WatchShortcutImportTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let now = ISO8601DateFormatter().date(from: "2026-12-25T10:00:00Z")!
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "WatchShortcutImportTests")
        defaults.removePersistentDomain(forName: "WatchShortcutImportTests")
    }

    private func parse(_ text: String) -> WatchShortcutImport.Parsed {
        WatchShortcutImport.parse(text, now: now, timeZone: berlin)
    }

    func testReadsGermanAndEnglishLinesWithUnits() {
        let p = parse("""
        puls;62 Schläge/min;2026-12-25T06:10:00+01:00;2026-12-25T06:10:00+01:00
        HRV;48,5 ms;25.12.2026, 06:10;25.12.2026, 06:10
        steps;1.234;2026-12-24T10:00:00+01:00;2026-12-24T11:00:00+01:00
        Temperatur;34,512;2026-12-25T00:00:00+01:00;2026-12-25T06:00:00+01:00
        """)
        XCTAssertEqual(p.badLines, [])
        XCTAssertEqual(p.records.map(\.value), [62, 48.5, 1234, 34.512])
        XCTAssertEqual(p.records[0].start, p.records[1].start, "ISO and German dates name the same instant")
    }

    func testBadLinesAreNamedAndSkipped() {
        let p = parse("""
        puls;abc;2026-12-25T06:10:00+01:00;
        puls;900;2026-12-25T06:10:00+01:00;
        blutdruck;120;2026-12-25T06:10:00+01:00;
        puls;60;2027-12-25T06:10:00+01:00;
        schlaf;Im Bett;2026-12-25T00:00:00+01:00;2026-12-25T06:00:00+01:00
        puls;60;2026-12-25T06:10:00+01:00;
        """)
        XCTAssertEqual(p.badLines, [1, 2, 3, 4])
        XCTAssertEqual(p.records.count, 1, "in bed is understood, but it is not sleep")
    }

    private let night = """
    schlaf;Kern;2026-12-25T00:00:00+01:00;2026-12-25T01:00:00+01:00
    schlaf;Tief;2026-12-25T01:00:00+01:00;2026-12-25T02:00:00+01:00
    schlaf;Wach;2026-12-25T02:00:00+01:00;2026-12-25T02:10:00+01:00
    schlaf;REM;2026-12-25T02:10:00+01:00;2026-12-25T03:10:00+01:00
    """

    func testSendingTwiceStoresOneNightAndOneWorkout() async throws {
        let store = try await WhoopStore.inMemory()
        let text = night + "\nworkout;Laufen;2026-12-24T17:00:00+01:00;2026-12-24T17:45:00+01:00;410 kcal"
        for _ in 0..<2 { _ = try await WatchShortcutImport.run(text, store: store, defaults: defaults, now: now) }
        let nights = try await store.sleepSessions(deviceId: "apple-health", from: 0, to: 4_000_000_000, limit: 10)
        XCTAssertEqual(nights.count, 1)
        let days = try await store.dailyMetrics(deviceId: "apple-health", from: "0000", to: "9999")
        XCTAssertEqual(days.first { $0.totalSleepMin != nil }?.totalSleepMin, 180)
        XCTAssertEqual(days.first { $0.totalSleepMin != nil }?.deepMin, 60)
        let workouts = try await store.workouts(deviceId: "apple-health", from: 0, to: 4_000_000_000, limit: 10)
        XCTAssertEqual(workouts.map(\.sport), ["Running"])
        XCTAssertEqual(workouts.first?.energyKcal, 410)
    }

    func testPartialResendNeverShrinksAnything() async throws {
        let store = try await WhoopStore.inMemory()
        let full = night + """

        schritte;800;2026-12-25T07:00:00+01:00;2026-12-25T08:00:00+01:00
        schritte;700;2026-12-25T08:00:00+01:00;2026-12-25T09:00:00+01:00
        puls;60;2026-12-25T07:00:00+01:00;
        puls;80;2026-12-25T08:00:00+01:00;
        """
        let part = """
        schlaf;REM;2026-12-25T02:10:00+01:00;2026-12-25T03:10:00+01:00
        schritte;700;2026-12-25T08:00:00+01:00;2026-12-25T09:00:00+01:00
        puls;80;2026-12-25T08:00:00+01:00;
        """
        _ = try await WatchShortcutImport.run(full, store: store, defaults: defaults, now: now)
        _ = try await WatchShortcutImport.run(part, store: store, defaults: defaults, now: now)
        let nights = try await store.sleepSessions(deviceId: "apple-health", from: 0, to: 4_000_000_000, limit: 10)
        XCTAssertEqual(nights.count, 1)
        let apple = try await store.appleDaily(deviceId: "apple-health", from: "0000", to: "9999")
        XCTAssertEqual(apple.compactMap(\.steps).max(), 1500)
        XCTAssertEqual(apple.compactMap(\.avgHr).max(), 70)
        let days = try await store.dailyMetrics(deviceId: "apple-health", from: "0000", to: "9999")
        XCTAssertEqual(days.compactMap(\.totalSleepMin).max(), 180)
        let strap = try await store.dailyMetrics(deviceId: "my-whoop", from: "0000", to: "9999")
        XCTAssertTrue(strap.isEmpty, "Watch data must never land on the strap source")
    }

    /// What Shortcuts writes when lists of samples go straight into one text.
    func testBlocksOfColumnsReadLikeSingleLines() {
        let parsed = WatchShortcutImport.parse("""
        Schlaf
        Werte
        Kern
        Schlaf
        Start:
        2026-12-25T00:00:00+01:00
        2026-12-25T01:00:00+01:00
        Ende:
        2026-12-25T01:00:00+01:00
        2026-12-25T01:30:00+01:00

        ruhepuls
        werte
        ende
        start
        puls
        werte
        62
        start
        2026-12-25T06:00:00+01:00
        ende
        2026-12-25T07:00:00+01:00
        """, now: now)
        XCTAssertEqual(parsed.badLines, [])
        XCTAssertEqual(parsed.records.map(\.kind), [.sleep, .sleep, .heart])
        XCTAssertEqual(parsed.records.map(\.label), ["light", "light", ""])
        XCTAssertEqual(parsed.records.last?.value, 62)
    }

    func testAColumnOfADifferentLengthIsRefusedWhole() {
        let parsed = WatchShortcutImport.parse("""
        puls
        werte
        62
        64
        start
        2026-12-25T06:00:00+01:00
        ende
        2026-12-25T07:00:00+01:00
        2026-12-25T08:00:00+01:00
        schritte;800;2026-12-25T07:00:00+01:00;2026-12-25T08:00:00+01:00
        """, now: now)
        XCTAssertEqual(parsed.badLines, [1])
        XCTAssertEqual(parsed.records.map(\.kind), [.steps])
    }

    func testEmptyAndUnreadableInputExplainThemselves() async throws {
        let store = try await WhoopStore.inMemory()
        for text in ["", "hello"] {
            do {
                _ = try await WatchShortcutImport.run(text, store: store, defaults: defaults, now: now)
                XCTFail("expected an error for \(text)")
            } catch let error as WatchShortcutImport.ImportError {
                XCTAssertFalse(error.message.isEmpty)
            }
        }
        XCTAssertEqual(defaults.double(forKey: WatchShortcutImport.lastAtKey), 0, "a failed import is not a sync")
    }
}
