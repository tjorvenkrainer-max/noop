import Foundation
import StrandAnalytics
import WhoopStore

/// Apple Watch data handed over by a hand-built Shortcut, for installs that cannot carry the HealthKit
/// entitlement. One sample per line, fields separated by semicolons:
///
///     puls;62;2026-12-25T06:10:00+01:00;2026-12-25T06:10:00+01:00
///     schlaf;Tief;2026-12-25T01:00:00+01:00;2026-12-25T01:40:00+01:00
///     workout;Laufen;2026-12-24T17:00:00+01:00;2026-12-24T17:45:00+01:00;410
///
/// Or one block per kind, which needs no loop in the shortcut: the kind alone on a line, then the columns
/// `werte`, `start` and `ende`, each followed by one entry per line. Shortcuts writes a list of samples
/// inserted into a text exactly that way.
///
/// The kind is accepted in German or English, values with units and decimal commas are accepted, and dates
/// may be ISO 8601 or the phone's own style. Everything lands under `apple-health`, never the strap source.
///
/// Sending the same data twice changes nothing: day totals only grow, averages are replaced only by at least
/// as many samples, and a night is merged into the night it overlaps.
enum WatchShortcutImport {
    static let source = WorkoutSource.appleHealthSource
    static let lastAtKey = "watchImport.lastAt"
    static let lastSummaryKey = "watchImport.lastSummary"
    private static let countsKey = "watchImport.counts"

    enum Kind: String { case heart, restingHr, hrv, steps, sleep, wristTemp, workout }

    struct Record: Equatable {
        var kind: Kind
        var value: Double?
        var label: String = ""     // sleep stage ("deep") or sport
        var start: Date
        var end: Date
        var energyKcal: Double?
    }

    struct Parsed: Equatable {
        var records: [Record] = []
        var badLines: [Int] = []
    }

    struct ImportError: LocalizedError, Equatable {
        var message: String
        var errorDescription: String? { message }
    }

    // MARK: - Parse

    static func parse(_ text: String, now: Date = Date(), timeZone: TimeZone = .current) -> Parsed {
        var out = Parsed()
        var seen = Set<String>()
        let dates = DateReader(timeZone: timeZone)
        let input = Self.rows(text)
        out.badLines = input.bad
        for (number, line) in input.lines where seen.insert(line).inserted {
            if let understood = parseLine(line, dates: dates, now: now) {
                if let record = understood { out.records.append(record) }
            } else {
                out.badLines.append(number)
            }
        }
        out.badLines.sort()
        return out
    }

    /// Every sample as one `type;value;start;end` line with the line it came from. A block whose columns
    /// differ in length is refused whole: pairing them anyway would put values on the wrong times.
    private static func rows(_ text: String) -> (lines: [(Int, String)], bad: [Int]) {
        var lines: [(Int, String)] = [], bad: [Int] = []
        var name: String?, header = 0, column: Int?
        var columns: [[(Int, String)]] = [[], [], []]
        func close() {
            defer { name = nil; column = nil; columns = [[], [], []] }
            guard let type = name, columns.contains(where: { !$0.isEmpty }) else { return }
            guard columns[0].count == columns[1].count, columns[1].count == columns[2].count else {
                bad.append(header)
                return
            }
            for i in columns[0].indices {
                lines.append((columns[0][i].0, [type, columns[0][i].1, columns[1][i].1, columns[2][i].1].joined(separator: ";")))
            }
        }
        for (index, raw) in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let word = line.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ": "))
            if line.contains(";") {
                close()
                lines.append((index + 1, line))
            } else if name != nil, let next = ["werte": 0, "values": 0, "start": 1, "ende": 2, "end": 2][word] {
                column = next
            } else if kind(word) != nil, column == nil || column == 2 {
                // Not while values are being read: "Schlaf" is also a sleep stage's name.
                close()
                name = word; header = index + 1
            } else if name != nil, let column {
                columns[column].append((index + 1, line))
            } else {
                bad.append(index + 1)
            }
        }
        close()
        return (lines, bad)
    }

    /// nil = unreadable; `.some(nil)` = understood but deliberately not used ("in bed" is not sleep).
    private static func parseLine(_ line: String, dates: DateReader, now: Date) -> Record?? {
        let f = line.components(separatedBy: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        guard f.count >= 4, let kind = Self.kind(f[0]), let start = dates.read(f[2]),
              let end = f[3].isEmpty ? start : dates.read(f[3]), end >= start,
              start.timeIntervalSince1970 > 1_400_000_000 else { return nil }
        // Grouped samples (steps per day) end with their group, so only the start has to lie in the past there.
        let latest = kind == .sleep || kind == .workout ? end : start
        guard latest <= now.addingTimeInterval(3600) else { return nil }
        var r = Record(kind: kind, value: nil, start: start, end: end)
        switch kind {
        case .sleep:
            guard end > start, let stage = Self.stage(f[1]) else { return nil }
            guard stage != "inBed" else { return .some(nil) }
            r.label = stage
        case .workout:
            guard end > start, !f[1].isEmpty else { return nil }
            r.label = sport(f[1])
            r.energyKcal = f.count > 4 ? number(f[4], whole: false).flatMap { (0...20_000).contains($0) ? $0 : nil } : nil
        default:
            guard let v = number(f[1], whole: kind == .steps), plausible(kind).contains(v) else { return nil }
            r.value = v
        }
        return .some(r)
    }

    private static func kind(_ s: String) -> Kind? {
        switch s.lowercased() {
        case "puls", "herzfrequenz", "heart", "hr":            return .heart
        case "ruhepuls", "resting", "rhr":                     return .restingHr
        case "hrv":                                            return .hrv
        case "schritte", "steps":                              return .steps
        case "schlaf", "sleep":                                return .sleep
        case "temperatur", "temperature", "temp":              return .wristTemp
        case "workout", "training":                            return .workout
        default:                                               return nil
        }
    }

    private static func plausible(_ kind: Kind) -> ClosedRange<Double> {
        switch kind {
        case .heart:     return 25...250
        case .restingHr: return 25...150
        case .hrv:       return 1...400
        case .steps:     return 0...100_000
        case .wristTemp: return 20...45
        case .sleep, .workout: return 0...0
        }
    }

    private static func stage(_ s: String) -> String? {
        let t = s.lowercased()
        func has(_ words: String...) -> Bool { words.contains { t.contains($0) } }
        if has("bett", "bed") { return "inBed" }
        if has("wach", "awake") { return "wake" }
        if has("rem") { return "rem" }
        if has("tief", "deep") { return "deep" }
        if has("kern", "core", "leicht", "light", "schlaf", "asleep") { return "light" }
        return nil
    }

    /// Fold the common German names onto the ones the rest of the app uses, so the cross-source duplicate
    /// check recognises the same activity. Anything else keeps its own name.
    private static func sport(_ s: String) -> String {
        let t = s.lowercased()
        let names = [("lauf", "Running"), ("run", "Running"), ("geh", "Walking"), ("spazier", "Walking"),
                     ("walk", "Walking"), ("wander", "Hiking"), ("hik", "Hiking"), ("rad", "Cycling"),
                     ("cycl", "Cycling"), ("schwimm", "Swimming"), ("swim", "Swimming"),
                     ("kraft", "Strength Training"), ("strength", "Strength Training"), ("yoga", "Yoga"),
                     ("ruder", "Rowing"), ("row", "Rowing")]
        return names.first { t.contains($0.0) }?.1 ?? s
    }

    /// The first number in the field, so "62 Schläge/min" works. `whole` marks a count, where a separator
    /// followed by exactly three digits groups thousands ("1.234"); elsewhere it is a decimal separator.
    static func number(_ s: String, whole: Bool) -> Double? {
        guard let first = s.firstIndex(where: { $0.isNumber }) else { return nil }
        if first > s.startIndex, s[s.index(before: first)] == "-" { return nil }
        var t = String(s[first...].prefix { ("0"..."9").contains($0) || $0 == "." || $0 == "," })
        while let last = t.last, !last.isNumber { t.removeLast() }
        if whole, t.range(of: "^[0-9]{1,3}([.,][0-9]{3})+$", options: .regularExpression) != nil {
            return Double(t.filter(\.isNumber))
        }
        if let decimal = t.lastIndex(where: { $0 == "." || $0 == "," }) {
            let head = t[..<decimal].filter(\.isNumber), tail = t[t.index(after: decimal)...]
            return Double("\(head).\(tail)")
        }
        return Double(t)
    }

    /// ISO 8601 first, then the styles a German or English iPhone inserts when the format was left alone.
    private struct DateReader {
        private let iso = ISO8601DateFormatter()
        private let isoFraction: ISO8601DateFormatter
        private let styles: [DateFormatter]

        init(timeZone: TimeZone) {
            isoFraction = ISO8601DateFormatter()
            isoFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let formats = [("de_DE", ["dd.MM.yyyy, HH:mm", "dd.MM.yy, HH:mm", "d. MMM yyyy 'um' HH:mm",
                                      "d. MMMM yyyy 'um' HH:mm", "d. MMM yyyy, HH:mm", "dd.MM.yyyy HH:mm"]),
                           ("en_US_POSIX", ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm",
                                            "MMM d, yyyy 'at' h:mm a", "d MMM yyyy 'at' HH:mm"])]
            styles = formats.flatMap { locale, patterns in
                patterns.map { pattern in
                    let f = DateFormatter()
                    f.locale = Locale(identifier: locale)
                    f.timeZone = timeZone
                    f.dateFormat = pattern
                    f.isLenient = false
                    return f
                }
            }
        }

        func read(_ s: String) -> Date? {
            // Newer systems put a narrow no-break space before AM/PM.
            let t = s.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
            if let d = iso.date(from: t) ?? isoFraction.date(from: t) { return d }
            for f in styles { if let d = f.date(from: t) { return d } }
            return nil
        }
    }

    // MARK: - Aggregate

    /// One day's figures out of the samples received, with the sample count that backs each average.
    struct DayValues: Equatable {
        var steps: Int?
        var avgHr: Int?, maxHr: Int?, hrCount = 0
        var restingHr: Int?, restingCount = 0
        var hrvMs: Double?, hrvCount = 0
        var wristTempC: Double?, tempCount = 0
    }

    static func dayValues(_ records: [Record], timeZone: TimeZone = .current) -> [String: DayValues] {
        func mean(_ rs: [Record]) -> Double? {
            let v = rs.compactMap(\.value)
            return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
        }
        // A night's temperature belongs to the morning it ends on, like the sleep itself.
        let byDay = Dictionary(grouping: records.filter { $0.kind != .sleep && $0.kind != .workout }) {
            day($0.kind == .wristTemp ? $0.end : $0.start, timeZone)
        }
        return byDay.mapValues { rs in
            func of(_ k: Kind) -> [Record] { rs.filter { $0.kind == k } }
            var d = DayValues()
            let steps = of(.steps), hr = of(.heart), rest = of(.restingHr), hrv = of(.hrv), temp = of(.wristTemp)
            if !steps.isEmpty { d.steps = Int(steps.compactMap(\.value).reduce(0, +).rounded()) }
            d.avgHr = mean(hr).map { Int($0.rounded()) }
            d.maxHr = hr.compactMap(\.value).max().map { Int($0.rounded()) }
            d.hrCount = hr.count
            d.restingHr = mean(rest).map { Int($0.rounded()) }; d.restingCount = rest.count
            d.hrvMs = mean(hrv); d.hrvCount = hrv.count
            d.wristTempC = mean(temp); d.tempCount = temp.count
            return d
        }
    }

    static func day(_ date: Date, _ timeZone: TimeZone = .current) -> String {
        AnalyticsEngine.dayString(Int(date.timeIntervalSince1970), offsetSec: timeZone.secondsFromGMT(for: date))
    }

    /// Sorted, non-overlapping segments. Where two sources overlap, the earlier-starting one keeps the time.
    static func flatten(_ segments: [StageSegment]) -> [StageSegment] {
        var out: [StageSegment] = []
        for s in segments.sorted(by: { ($0.start, $0.end) < ($1.start, $1.end) }) {
            let start = max(s.start, out.last?.end ?? s.start)
            guard s.end > start else { continue }
            if let last = out.last, last.stage == s.stage, last.end == start {
                out[out.count - 1].end = s.end
            } else {
                out.append(StageSegment(start: start, end: s.end, stage: s.stage))
            }
        }
        return out
    }

    /// Nights and naps: a gap of more than an hour starts a new one.
    static func nights(_ segments: [StageSegment]) -> [[StageSegment]] {
        var out: [[StageSegment]] = []
        for s in flatten(segments) {
            if let end = out.last?.last?.end, s.start - end <= 3600 { out[out.count - 1].append(s) }
            else { out.append([s]) }
        }
        return out.filter { minutes($0) { $0 != "wake" } >= 10 }
    }

    static func minutes(_ segments: [StageSegment], _ include: (String) -> Bool) -> Double {
        Double(segments.filter { include($0.stage) }.reduce(0) { $0 + $1.end - $1.start }) / 60
    }

    // MARK: - Store

    /// Parse and store. Returns a short summary, or throws a message a person can act on.
    static func run(_ text: String, store: WhoopStore, defaults: UserDefaults = .standard,
                    now: Date = Date()) async throws -> String {
        let parsed = parse(text, now: now)
        guard !parsed.records.isEmpty else {
            throw ImportError(message: parsed.badLines.isEmpty
                ? String(localized: "No Watch data received. Check that the shortcut may read Apple Health and that the iPhone is unlocked.")
                : String(localized: "None of the \(parsed.badLines.count) lines could be read. Expected: type;value;start;end"))
        }
        let nightCount = try await storeSleep(parsed.records, store: store)
        let dayCount = try await storeDays(dayValues(parsed.records), store: store, defaults: defaults)
        let workouts = parsed.records.filter { $0.kind == .workout }.map(workoutRow)
        if !workouts.isEmpty { try await store.upsertWorkouts(workouts, deviceId: source) }

        var summary = String(localized: "\(dayCount) days, \(nightCount) nights, \(workouts.count) workouts")
        if let first = parsed.badLines.first {
            summary += " · " + String(localized: "\(parsed.badLines.count) lines skipped, first: line \(first)")
        }
        defaults.set(now.timeIntervalSince1970, forKey: lastAtKey)
        defaults.set(summary, forKey: lastSummaryKey)
        return summary
    }

    private static func workoutRow(_ r: Record) -> WorkoutRow {
        WorkoutRow(startTs: Int(r.start.timeIntervalSince1970), endTs: Int(r.end.timeIntervalSince1970),
                   sport: r.label, source: source, durationS: r.end.timeIntervalSince(r.start),
                   energyKcal: r.energyKcal, avgHr: nil, maxHr: nil, strain: nil, distanceM: nil,
                   zonesJSON: nil, notes: nil, steps: nil)
    }

    private static func storeDays(_ values: [String: DayValues], store: WhoopStore,
                                  defaults: UserDefaults) async throws -> Int {
        guard let from = values.keys.min(), let to = values.keys.max() else { return 0 }
        let daily = try await store.appleDaily(deviceId: source, from: from, to: to)
        let metrics = try await store.dailyMetrics(deviceId: source, from: from, to: to)
        var counts = defaults.dictionary(forKey: countsKey) as? [String: Int] ?? [:]
        /// A later, partial send must not replace an average built from more samples.
        func accept(_ day: String, _ key: String, _ count: Int, stored: Bool) -> Bool {
            guard count > 0, !stored || count >= counts["\(day)|\(key)"] ?? 0 else { return false }
            counts["\(day)|\(key)"] = count
            return true
        }
        var appleRows: [AppleDaily] = [], metricRows: [DailyMetric] = [], points: [MetricPoint] = []
        for (day, v) in values {
            let a = daily.first { $0.day == day }, m = metrics.first { $0.day == day }
            let steps = v.steps.map { max($0, a?.steps ?? 0) }
            let hr = accept(day, "hr", v.hrCount, stored: a?.avgHr != nil)
            let rest = accept(day, "rest", v.restingCount, stored: m?.restingHr != nil)
            let hrv = accept(day, "hrv", v.hrvCount, stored: m?.avgHrv != nil)
            let temp = accept(day, "temp", v.tempCount, stored: m?.skinTempC != nil)
            appleRows.append(AppleDaily(
                day: day, steps: steps ?? a?.steps, activeKcal: a?.activeKcal, basalKcal: a?.basalKcal,
                vo2max: a?.vo2max, avgHr: hr ? v.avgHr : a?.avgHr,
                maxHr: [v.maxHr, a?.maxHr].compactMap { $0 }.max(), walkingHr: a?.walkingHr, weightKg: a?.weightKg))
            metricRows.append(merged(m, day: day, restingHr: rest ? v.restingHr : nil, hrv: hrv ? v.hrvMs : nil,
                                     skinTempC: temp ? v.wristTempC : nil))
            func add(_ key: String, _ value: Double?) {
                if let value { points.append(MetricPoint(day: day, key: key, value: value)) }
            }
            add("steps", steps.map(Double.init))
            if hr { add("avg_hr", v.avgHr.map(Double.init)) }
            add("max_hr", [v.maxHr, a?.maxHr].compactMap { $0 }.max().map(Double.init))
            if rest { add("resting_hr", v.restingHr.map(Double.init)) }
            if hrv { add("hrv", v.hrvMs) }
            if temp { add("wrist_temp", v.wristTempC) }
        }
        try await store.upsertAppleDaily(appleRows, deviceId: source)
        try await store.upsertDailyMetrics(metricRows, deviceId: source)
        try await store.upsertMetricSeries(points, deviceId: source)
        // Only recent days can be sent again, so the ledger stays small.
        let keep = Set(Set(counts.keys.map { String($0.prefix(10)) }).sorted().suffix(60))
        defaults.set(counts.filter { keep.contains(String($0.key.prefix(10))) }, forKey: countsKey)
        return values.count
    }

    private static func storeSleep(_ records: [Record], store: WhoopStore) async throws -> Int {
        let segments = records.filter { $0.kind == .sleep }.map {
            StageSegment(start: Int($0.start.timeIntervalSince1970), end: Int($0.end.timeIntervalSince1970),
                         stage: $0.label)
        }
        let nights = Self.nights(segments)
        guard let first = nights.first?.first?.start, let last = nights.last?.last?.end else { return 0 }
        var stored = try await store.sleepSessions(deviceId: source, from: first - 86_400, to: last + 86_400, limit: 500)
        for night in nights {
            guard let start = night.first?.start, let end = night.last?.end else { continue }
            // The same night sent again, or a longer part of it, joins the row already stored.
            let old = stored.first { $0.effectiveStartTs < end && start < $0.endTs }
            if old?.userEdited == true { continue }
            let all = flatten(night + (old.map(decode) ?? []))
            guard let from = all.first?.start, let to = all.last?.end,
                  let json = String(data: try JSONEncoder().encode(all), encoding: .utf8) else { continue }
            let asleep = minutes(all) { $0 != "wake" }
            let key = old?.startTs ?? from
            let row = CachedSleepSession(startTs: key, endTs: to, efficiency: asleep * 60 / Double(to - from),
                                         restingHr: old?.restingHr, avgHrv: old?.avgHrv, stagesJSON: json,
                                         startTsAdjusted: from == key ? nil : from)
            try await store.upsertSleepSessions([row], deviceId: source)
            stored.removeAll { $0.startTs == key }
            stored.append(row)
        }
        // Day totals come from the stored nights, so a partial send cannot shrink them.
        let days = Set(nights.compactMap { $0.last?.end }.map { day(Date(timeIntervalSince1970: Double($0))) })
        var rows: [DailyMetric] = [], points: [MetricPoint] = []
        for d in days {
            let all = stored.filter { day(Date(timeIntervalSince1970: Double($0.endTs))) == d }.flatMap(decode)
            let total = minutes(all) { $0 != "wake" }
            guard total > 0 else { continue }
            let deep = minutes(all) { $0 == "deep" }, rem = minutes(all) { $0 == "rem" }
            let light = minutes(all) { $0 == "light" }, wake = minutes(all) { $0 == "wake" }
            let old = try await store.dailyMetrics(deviceId: source, from: d, to: d).first
            rows.append(merged(old, day: d, sleep: (total, total / (total + wake), deep, rem, light)))
            points += [("asleep_min", total), ("deep_min", deep), ("rem_min", rem), ("core_min", light)]
                .map { MetricPoint(day: d, key: $0.0, value: $0.1) }
        }
        try await store.upsertDailyMetrics(rows, deviceId: source)
        try await store.upsertMetricSeries(points, deviceId: source)
        return nights.count
    }

    private static func decode(_ s: CachedSleepSession) -> [StageSegment] {
        guard let data = s.stagesJSON?.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([StageSegment].self, from: data)) ?? []
    }

    /// The stored day with only the fields this import knows replaced.
    private static func merged(_ m: DailyMetric?, day: String, restingHr: Int? = nil, hrv: Double? = nil,
                               skinTempC: Double? = nil,
                               sleep: (total: Double, efficiency: Double, deep: Double, rem: Double, light: Double)? = nil)
        -> DailyMetric {
        DailyMetric(day: day, totalSleepMin: sleep?.total ?? m?.totalSleepMin,
                    efficiency: sleep?.efficiency ?? m?.efficiency, deepMin: sleep?.deep ?? m?.deepMin,
                    remMin: sleep?.rem ?? m?.remMin, lightMin: sleep?.light ?? m?.lightMin,
                    disturbances: m?.disturbances, restingHr: restingHr ?? m?.restingHr, avgHrv: hrv ?? m?.avgHrv,
                    recovery: m?.recovery, strain: m?.strain, exerciseCount: m?.exerciseCount,
                    spo2Pct: m?.spo2Pct, skinTempDevC: m?.skinTempDevC, respRateBpm: m?.respRateBpm,
                    steps: m?.steps, activeKcalEst: m?.activeKcalEst, spo2Red: m?.spo2Red, spo2Ir: m?.spo2Ir,
                    avgSdnn: hrv ?? m?.avgSdnn, skinTempC: skinTempC ?? m?.skinTempC, sleepHrOnly: m?.sleepHrOnly)
    }
}
