import Foundation
import StrandAnalytics
import WhoopStore

/// Which source tells a night when both the strap and the Apple Watch have something to say.
///
/// The strap leads. The Watch takes a night over only where the strap has none, or caught so much less of it
/// that it was clearly off the wrist or out of range for a stretch. Never blended: one night, one source.
enum WatchNight {
    /// Two trackers on one arm routinely disagree by half an hour, so only a larger gap counts as missing sleep.
    static let clearlyMoreMin = 60.0

    static func watchLeads(strapMin: Double?, watchMin: Double?) -> Bool {
        guard let watchMin, watchMin > 0 else { return false }
        guard let strapMin, strapMin > 0 else { return true }
        return watchMin - strapMin >= clearlyMoreMin
    }

    /// The local day a night belongs to: the one it ends on.
    static func day(of session: CachedSleepSession, timeZone: TimeZone = .current) -> String {
        let end = Date(timeIntervalSince1970: TimeInterval(session.endTs))
        return AnalyticsEngine.dayString(session.endTs, offsetSec: timeZone.secondsFromGMT(for: end))
    }

    /// The days whose night the Watch tells. `strapSleeps` covers the moment after an offload when a night is
    /// stored but its daily total is not. A night the wearer corrected by hand always stands.
    static func days(strap: [DailyMetric], strapSleeps: [CachedSleepSession], watch: [DailyMetric],
                     timeZone: TimeZone = .current) -> Set<String> {
        var strapMin: [String: Double] = [:]
        var edited = Set<String>()
        for (key, sessions) in Dictionary(grouping: strapSleeps, by: { day(of: $0, timeZone: timeZone) }) {
            strapMin[key] = SleepStageTotals.dailyAggregate(sessions.map(\.stagesJSON))?.totalSleepMin
            if sessions.contains(where: \.userEdited) { edited.insert(key) }
        }
        for d in strap { if let total = d.totalSleepMin, total > 0 { strapMin[d.day] = total } }
        return Set(watch.filter {
            !edited.contains($0.day) && watchLeads(strapMin: strapMin[$0.day], watchMin: $0.totalSleepMin)
        }.map(\.day))
    }

    /// Only the sleep columns move. HRV stays out on purpose: the Watch measures SDNN, the strap RMSSD.
    static func fill(_ base: [DailyMetric], from watch: [DailyMetric], days: Set<String>) -> [DailyMetric] {
        guard !days.isEmpty else { return base }
        var byDay = Dictionary(base.map { ($0.day, $0) }, uniquingKeysWith: { _, last in last })
        for w in watch where days.contains(w.day) {
            let row = byDay[w.day] ?? DailyMetric(
                day: w.day, totalSleepMin: nil, efficiency: nil, deepMin: nil, remMin: nil, lightMin: nil,
                disturbances: nil, restingHr: nil, avgHrv: nil, recovery: nil, strain: nil, exerciseCount: nil)
            byDay[w.day] = row.takingSleepFields(from: w)
        }
        return byDay.values.sorted { $0.day < $1.day }
    }

    static func fill(_ strap: [CachedSleepSession], from watch: [CachedSleepSession], days: Set<String>,
                     timeZone: TimeZone = .current) -> [CachedSleepSession] {
        guard !days.isEmpty else { return strap }
        return (strap.filter { !days.contains(day(of: $0, timeZone: timeZone)) }
            + watch.filter { days.contains(day(of: $0, timeZone: timeZone)) })
            .sorted { $0.effectiveStartTs < $1.effectiveStartTs }
    }
}
