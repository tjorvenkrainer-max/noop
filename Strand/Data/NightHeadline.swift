import Foundation
import StrandAnalytics
import StrandDesign
import WhoopStore

/// The night the top of Today leads with: how long the wearer slept, when, and how that sits against the goal.
///
/// Two sources can describe the same night and they do not land together. The engine stores a night's sleep
/// blocks first and publishes the day's totals only at the end of the same pass, so right after opening the
/// app the Sleep tab already shows a night the daily row does not have yet. The daily total wins once it is
/// there (it carries hand edits); until then the blocks give the same figure the Sleep tab reads.
struct NightHeadline: Equatable {
    var asleepMin: Double
    /// Nil when only a total is known.
    var bedTs: Int?
    var wakeTs: Int?
    var goalMin: Int
    /// The night's course in order, empty when only totals are stored.
    var course: [Span] = []
    /// The night comes from the Apple Watch, so the page can say so.
    var fromWatch = false

    struct Span: Equatable {
        var stage: SleepStage
        var seconds: Double
    }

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
                                 goalMin: goalMin, course: course(of: group),
                                 fromWatch: group.first?.deviceId == WorkoutSource.appleHealthSource)
        }
        // The Watch's total never borrows the strap's clock times: they may describe different stretches.
        return measured(watchMin).map { NightHeadline(asleepMin: $0, bedTs: nil, wakeTs: nil, goalMin: goalMin,
                                                              fromWatch: true) }
    }

    /// Spans below this are folded into their neighbour: at phone width they would be hairlines.
    private static let shortestSpan = 240.0

    /// The blocks laid end to end, with the time out of bed between them counted as awake.
    private static func course(of group: [CachedSleepSession]) -> [Span] {
        var spans: [Span] = []
        func add(_ stage: SleepStage, _ seconds: Double) {
            guard seconds > 0 else { return }
            if let last = spans.indices.last, spans[last].stage == stage || seconds < shortestSpan {
                spans[last].seconds += seconds
            } else {
                spans.append(Span(stage: stage, seconds: seconds))
            }
        }
        var previousEnd: Int?
        for block in group {
            guard let decoded = SleepView.decodeSegments(block.stagesJSON, sessionStart: block.effectiveStartTs)
            else { return [] }
            if let previousEnd { add(.awake, Double(block.effectiveStartTs - previousEnd)) }
            for i in decoded.intervals { add(i.stage, i.end - i.start) }
            previousEnd = block.endTs
        }
        return spans
    }
}
