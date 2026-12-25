import Foundation
import WhoopStore

/// The morning read-out on Today: last night against the wearer's own goal and own averages.
///
/// Two rules carry it. A figure and the average beside it always come from the same kind of device, because
/// the strap reports HRV as RMSSD and Apple as SDNN and the two are not comparable. And a figure that was not
/// measured stays missing: nothing here is estimated or carried over from an earlier day.
struct MorningSummary: Equatable {
    struct Reading: Equatable {
        var value: Double
        /// Mean of the same device's previous 30 days, or nil below `minNights` of them.
        var average: Double?
        var fromWatch: Bool
    }

    enum Tip: Equatable { case noData, recover, sleepMore, steady, ready }

    static let windowDays = 30
    static let minNights = 5

    var sleepMin: Reading?
    var recovery: Reading?
    var hrv: Reading?
    var restingHr: Reading?
    var goalMin: Int
    var tip: Tip

    static func make(rows: [SourcedDailyMetric], day: String, goalMin: Int) -> MorningSummary {
        let sleep = reading(rows, day) { $0.totalSleepMin }
        let recovery = reading(rows, day) { $0.recovery }
        let hrv = reading(rows, day) { $0.avgHrv }
        let rhr = reading(rows, day) { $0.restingHr.map(Double.init) }
        return MorningSummary(sleepMin: sleep, recovery: recovery, hrv: hrv, restingHr: rhr, goalMin: goalMin,
                              tip: tip(sleep: sleep, recovery: recovery, hrv: hrv, restingHr: rhr, goalMin: goalMin))
    }

    static func reading(_ rows: [SourcedDailyMetric], _ day: String,
                        _ value: (DailyMetric) -> Double?) -> Reading? {
        func measured(_ row: SourcedDailyMetric) -> Double? { value(row.metric).flatMap { $0 > 0 ? $0 : nil } }
        let ranked = rows.sorted { $0.source.vitalPriority < $1.source.vitalPriority }
        guard let winner = ranked.first(where: { $0.metric.day == day && measured($0) != nil }),
              let now = measured(winner) else { return nil }
        let fromWatch = winner.source == .appleHealth
        guard let from = dayKey(day, minus: windowDays) else { return Reading(value: now, average: nil, fromWatch: fromWatch) }
        var byDay: [String: Double] = [:]
        for row in ranked where (row.source == .appleHealth) == fromWatch
            && row.metric.day >= from && row.metric.day < day && byDay[row.metric.day] == nil {
            byDay[row.metric.day] = measured(row)
        }
        let average = byDay.count >= minNights ? byDay.values.reduce(0, +) / Double(byDay.count) : nil
        return Reading(value: now, average: average, fromWatch: fromWatch)
    }

    static func tip(sleep: Reading?, recovery: Reading?, hrv: Reading?, restingHr: Reading?, goalMin: Int) -> Tip {
        guard sleep != nil || recovery != nil || hrv != nil || restingHr != nil else { return .noData }
        let lowHrv = hrv.flatMap { r in r.average.map { r.value < $0 * 0.85 } } ?? false
        let highRhr = restingHr.flatMap { r in r.average.map { r.value > $0 + 5 } } ?? false
        if recovery.map({ $0.value < 34 }) ?? false || (lowHrv && highRhr) { return .recover }
        if let sleep, sleep.value < Double(goalMin) - 60 { return .sleepMore }
        // "Ready" is a claim, so it needs both the night and the recovery score behind it.
        if sleep != nil, let recovery, recovery.value >= 67, !lowHrv, !highRhr { return .ready }
        return .steady
    }

    private static func dayKey(_ day: String, minus days: Int) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let date = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])),
              let back = cal.date(byAdding: .day, value: -days, to: date) else { return nil }
        let c = cal.dateComponents([.year, .month, .day], from: back)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
