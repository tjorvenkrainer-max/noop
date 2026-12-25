import XCTest
@testable import Strand

/// "Skip tomorrow" and "tomorrow at another time": one day changes, the regular plan does not.
final class AlarmExceptionsTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Vienna")!
        return c
    }()
    private let weekdays: Set<Int> = [2, 3, 4, 5, 6]
    private let wake = 6 * 60 + 50

    /// 2026-12-27 is a Sunday.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private func next(_ exceptions: [String: Int], from now: Date) -> Date? {
        AppModel.nextSmartAlarmDate(minutes: wake, weekdays: weekdays, exceptions: exceptions, from: now, calendar: cal)
    }

    func testASkippedMorningGivesWayToTheNextRegularOne() {
        let sunday = at(27, 21)
        XCTAssertEqual(next([:], from: sunday), at(28, 6, 50))
        XCTAssertEqual(next(["2026-12-28": AlarmExceptions.skip], from: sunday), at(29, 6, 50))
        // The day after, the lapsed exception changes nothing.
        XCTAssertEqual(next(["2026-12-28": AlarmExceptions.skip], from: at(28, 21)), at(29, 6, 50))
    }

    func testASkippedWeeklyAlarmFindsTheWeekAfter() {
        let found = AppModel.nextSmartAlarmDate(minutes: wake, weekdays: [2],
                                                exceptions: ["2026-12-21": AlarmExceptions.skip],
                                                from: at(14, 8), calendar: cal)
        XCTAssertEqual(found, at(28, 6, 50))
    }

    func testAOneTimeAlarmRingsOnAFreeDayAndReplacesTheRegularTime() {
        let friday = at(25, 22)
        XCTAssertEqual(next(["2026-12-26": 9 * 60], from: friday), at(26, 9))
        XCTAssertEqual(next(["2026-12-28": 8 * 60], from: at(27, 21)), at(28, 8))
    }

    func testASkippedDayIsLeftOutOfTheIPhonePlanAndOnlyThatDay() {
        let slots = PhoneAlarmPlan.slots(minutes: wake, weekdays: weekdays, overrides: [:],
                                         exceptions: ["2026-12-07": AlarmExceptions.skip], now: at(6, 21), calendar: cal)
        XCTAssertEqual(slots.first, .init(minutes: wake, weekdays: [3, 4, 5, 6]), "the other days still repeat")
        XCTAssertEqual(slots.dropFirst().map(\.day), ["2026-12-14", "2026-12-21", "2026-12-28", "2027-01-04"])
        XCTAssertEqual(slots.last?.fireDate(calendar: cal), cal.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 6, minute: 50)))
    }

    func testAOneTimeAlarmIsPlannedUntilItHasRung() {
        let exceptions = ["2026-12-26": 9 * 60]
        func slots(_ now: Date) -> [PhoneAlarmPlan.Slot] {
            PhoneAlarmPlan.slots(minutes: wake, weekdays: weekdays, overrides: [:], exceptions: exceptions, now: now, calendar: cal)
        }
        let regular = PhoneAlarmPlan.Slot(minutes: wake, weekdays: [2, 3, 4, 5, 6])
        XCTAssertEqual(slots(at(25, 22)), [regular, .init(minutes: 9 * 60, weekdays: [], day: "2026-12-26")])
        XCTAssertEqual(slots(at(26, 9, 1)), [regular])
    }

    /// The strap and the iPhone are armed from two functions. They must name the same moment.
    func testStrapAndIPhoneAgreeOnTheNextAlarm() {
        let cases: [[String: Int]] = [[:], ["2026-12-28": -1], ["2026-12-26": 540], ["2026-12-28": 480, "2026-12-29": -1]]
        for exceptions in cases {
            for hour in stride(from: 0, to: 24 * 7, by: 5) {
                let now = cal.date(byAdding: .hour, value: hour, to: at(25, 0))!
                let live = exceptions.filter { $0.key >= AlarmExceptions.dayKey(now, calendar: cal) }
                let slots = PhoneAlarmPlan.slots(minutes: wake, weekdays: weekdays, overrides: [6: 420],
                                                 exceptions: live, now: now, calendar: cal)
                let phone = slots.compactMap { slot -> Date? in
                    if let once = slot.fireDate(calendar: cal) { return once }
                    return slot.weekdays.compactMap {
                        cal.nextDate(after: now, matching: DateComponents(hour: slot.minutes / 60, minute: slot.minutes % 60, second: 0, weekday: $0),
                                     matchingPolicy: .nextTime)
                    }.min()
                }.min()
                let strap = AppModel.nextSmartAlarmDate(minutes: wake, weekdays: weekdays, overrides: [6: 420],
                                                        exceptions: live, from: now, calendar: cal)
                XCTAssertEqual(phone, strap, "\(exceptions) at \(now)")
            }
        }
    }

    func testLapsedDaysAreDropped() throws {
        let d = try XCTUnwrap(UserDefaults(suiteName: "AlarmExceptionsTests"))
        d.removePersistentDomain(forName: "AlarmExceptionsTests")
        AlarmExceptions.set(AlarmExceptions.skip, day: "2026-12-26", now: at(25, 22), calendar: cal, defaults: d)
        XCTAssertEqual(AlarmExceptions.current(now: at(26, 20), calendar: cal, defaults: d), ["2026-12-26": -1])
        XCTAssertEqual(AlarmExceptions.current(now: at(27, 0), calendar: cal, defaults: d), [:])
        AlarmExceptions.set(nil, day: "2026-12-26", now: at(25, 22), calendar: cal, defaults: d)
        XCTAssertEqual(AlarmExceptions.current(now: at(25, 22), calendar: cal, defaults: d), [:])
    }

    func testAOneTimeAlarmIsForTomorrowUnlessThisMorningIsStillAhead() {
        func day(_ now: Date, _ next: Date?) -> String {
            AlarmExceptions.dayKey(AlarmExceptions.oneOffDay(now: now, next: next, calendar: cal), calendar: cal)
        }
        XCTAssertEqual(day(at(25, 22), at(28, 6, 50)), "2026-12-26")
        XCTAssertEqual(day(at(26, 0, 30), at(28, 6, 50)), "2026-12-26")
        XCTAssertEqual(day(at(28, 6), at(28, 6, 50)), "2026-12-28")
    }

    // MARK: Bedtime signal

    func testTheBedtimeBuzzComesOnceInItsWindow() {
        let nine = 21 * 60
        func due(_ now: Date, _ last: String?) -> Bool {
            BedtimeSignal.isDue(now: now, minutes: nine, lastDay: last, calendar: cal)
        }
        XCTAssertFalse(due(at(26, 20, 59), nil))
        XCTAssertTrue(due(at(26, 21), nil))
        XCTAssertTrue(due(at(26, 21, 29), "2026-12-25"))
        XCTAssertFalse(due(at(26, 21, 30), nil), "too late to be a bedtime signal")
        XCTAssertFalse(due(at(26, 21, 5), "2026-12-26"), "already buzzed today")
    }

    // MARK: Short journal

    func testTheShortJournalComparesOnlyWithEnoughNights() {
        var answers: [String: Bool] = [:], charge: [String: Double] = [:]
        for i in 0..<4 { answers["y\(i)"] = true; charge["y\(i)"] = 50 }
        for i in 0..<6 { answers["n\(i)"] = false; charge["n\(i)"] = 62 }
        answers["noCharge"] = true
        XCTAssertEqual(QuickJournal.effect(answers: answers, charge: charge),
                       .init(withDays: 4, withoutDays: 6, difference: nil))
        answers["y4"] = true; charge["y4"] = 50
        XCTAssertEqual(QuickJournal.effect(answers: answers, charge: charge).difference, -12)
    }

    func testTheShortJournalUsesTheFullJournalsQuestions() {
        XCTAssertEqual(QuickJournal.allCases.count, 5)
        XCTAssertEqual(QuickJournal.allCases.filter { !JournalCatalogStore.starterQuestions.contains($0.question) }, [.lateWorkout])
        XCTAssertEqual(QuickJournal.daysAhead(now: at(26, 8), calendar: cal), 0)
        XCTAssertEqual(QuickJournal.daysAhead(now: at(26, 21), calendar: cal), 1)
    }
}
