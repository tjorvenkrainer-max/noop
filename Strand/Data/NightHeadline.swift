import Foundation
import StrandAnalytics
import WhoopStore

/// The night the top of Today leads with: how long the wearer slept, when, and how that sits against the goal.
///
/// Two sources can describe the same night and they do not land together. The engine stores a night's sleep
/// blocks first and publishes the day's totals only at the end of the same pass, so right after opening the
/// app the Sleep tab already shows a night the daily row does not have yet. The daily total wins once it is
/// there (it carries hand edits); until then the blocks give the same figure the Sleep tab reads.
struct NightHeadline: Equatable {
    var asleepMin: Double
    /// Nil when only a total is known, which is all an Apple Watch row carries.
    var bedTs: Int?
    var wakeTs: Int?
    var goalMin: Int

    /// 0...1 of the goal, for the bar.
    var goalFraction: Double { goalMin > 0 ? min(1, max(0, asleepMin / Double(goalMin))) : 0 }

    /// Whole minutes still missing to the goal; 0 once it is reached.
    var shortfallMin: Int { max(0, goalMin - Int(asleepMin.rounded())) }

    /// - Parameters:
    ///   - blocks: every stored sleep block near `day`; only those that END on it are used, because a night
    ///     belongs to the day it ends on.
    ///   - strapMin: the day's own total. `watchMin`: the Apple Watch's, used only when the strap has nothing.
    static func make(day: String, blocks: [CachedSleepSession], strapMin: Double?, watchMin: Double?,
                     goalMin: Int, habitualMidsleepSec: Int?,
                     timeZone: TimeZone = .current) -> NightHeadline? {
        func offset(_ ts: Int) -> Int { timeZone.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(ts))) }
        let ending = blocks.filter { AnalyticsEngine.dayString($0.endTs, offsetSec: offset($0.endTs)) == day }
        let group = SleepStageTotals.mainNightGroupIndices(
            ending.map { SleepStageTotals.NightBlock(start: $0.effectiveStartTs, end: $0.endTs) },
            offsetSec: ending.first.map { offset($0.endTs) } ?? 0,
            habitualMidsleepSec: habitualMidsleepSec)
            .map { $0.map { ending[$0] }.sorted { $0.effectiveStartTs < $1.effectiveStartTs } } ?? []

        func measured(_ v: Double?) -> Double? { v.flatMap { $0 > 0 ? $0 : nil } }
        let fromBlocks = SleepStageTotals.dailyAggregate(group.map { $0.stagesJSON })?.totalSleepMin
        if let asleep = measured(strapMin) ?? measured(fromBlocks) {
            return NightHeadline(asleepMin: asleep, bedTs: group.first?.effectiveStartTs, wakeTs: group.last?.endTs,
                                 goalMin: goalMin)
        }
        // The Watch's total never borrows the strap's clock times: they may describe different stretches.
        return measured(watchMin).map { NightHeadline(asleepMin: $0, bedTs: nil, wakeTs: nil, goalMin: goalMin) }
    }
}
