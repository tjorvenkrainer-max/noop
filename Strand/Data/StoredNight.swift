import Foundation
import StrandAnalytics
import WhoopStore

/// Keeps a night that is already stored when a later pass over the same day finds none.
///
/// Detection works on everything the day holds, so hours of daytime data arriving afterwards can change its
/// verdict. The stored sleep blocks stay (the Sleep tab reads them), but the day's row used to be written
/// again without any sleep: the page showed a night of 8 h 33 min while its chart, score and Charge had none.
enum StoredNight {
    /// The blocks that end on `day`, without the overlapping copies a shifted strap clock can leave behind.
    static func blocks(_ stored: [CachedSleepSession], endingOn day: String, offsetSec: Int) -> [CachedSleepSession] {
        SleepSessionDedup.dedupe(stored.filter {
            AnalyticsEngine.dayString($0.endTs, offsetSec: offsetSec) == day
        }).kept
    }

    /// `daily` with the main night of `blocks` as its sleep. Unchanged when it has sleep of its own or the
    /// blocks carry no usable stages. Charge is left for the caller to score from the restored vitals.
    static func restored(_ daily: DailyMetric, from blocks: [CachedSleepSession], offsetSec: Int,
                         habitualMidsleepSec: Int?) -> DailyMetric {
        guard (daily.totalSleepMin ?? 0) <= 0, !blocks.isEmpty else { return daily }
        let night = (SleepStageTotals.mainNightGroupIndices(
            blocks.map { SleepStageTotals.NightBlock(start: $0.effectiveStartTs, end: $0.endTs) },
            offsetSec: offsetSec, habitualMidsleepSec: habitualMidsleepSec) ?? []).map { blocks[$0] }
        let awakeBetween = SleepStageTotals.interFragmentAwakeSeconds(
            night.map { (start: $0.effectiveStartTs, end: $0.endTs) })
        guard let sleep = SleepStageTotals.dailyAggregate(night.map(\.stagesJSON),
                                                          interFragmentAwakeSeconds: awakeBetween),
              sleep.totalSleepMin > 0 else { return daily }
        // Resting HR and HRV come from the longest block, the one the night's vitals are read from.
        let longest = night.max { $0.endTs - $0.effectiveStartTs < $1.endTs - $1.effectiveStartTs }
        return DailyMetric(
            day: daily.day, totalSleepMin: sleep.totalSleepMin, efficiency: sleep.efficiency,
            deepMin: sleep.deepMin, remMin: sleep.remMin, lightMin: sleep.lightMin,
            disturbances: daily.disturbances,
            restingHr: daily.restingHr ?? longest?.restingHr, avgHrv: daily.avgHrv ?? longest?.avgHrv,
            recovery: daily.recovery, strain: daily.strain, exerciseCount: daily.exerciseCount,
            spo2Pct: daily.spo2Pct, skinTempDevC: daily.skinTempDevC, respRateBpm: daily.respRateBpm,
            steps: daily.steps, activeKcalEst: daily.activeKcalEst, spo2Red: daily.spo2Red,
            spo2Ir: daily.spo2Ir, avgSdnn: daily.avgSdnn, skinTempC: daily.skinTempC,
            sleepHrOnly: daily.sleepHrOnly)
    }
}
