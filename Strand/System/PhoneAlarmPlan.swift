import Foundation

/// The iPhone alarms that mirror the smart alarm: one per distinct wake time, each with its weekdays.
/// Pure, so the per-day overrides are tested without AlarmKit. Weekdays use Calendar numbers (1 = Sunday).
enum PhoneAlarmPlan {
    struct Slot: Equatable, Codable {
        var minutes: Int
        /// The weekdays it repeats on. Empty for a one-time alarm.
        var weekdays: [Int]
        /// The one day (`AlarmExceptions.dayKey`) it rings on. Nil for a repeating alarm.
        var day: String?

        init(minutes: Int, weekdays: [Int], day: String? = nil) {
            self.minutes = minutes
            self.weekdays = weekdays
            self.day = day
        }

        /// The moment a one-time alarm rings.
        func fireDate(calendar: Calendar = .current) -> Date? {
            guard let day, let noon = AlarmExceptions.date(ofDay: day, calendar: calendar) else { return nil }
            return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: noon)
        }
    }

    /// How many weeks a weekday with an exception is planned ahead one by one.
    static let weeksAhead = 4

    /// iOS cannot leave out a single ring of a repeating alarm. So a weekday with an exception stops
    /// repeating and gets one alarm per date for the next weeks instead. Once the exception has lapsed the
    /// next plan has the weekday repeating again.
    static func slots(minutes: Int, weekdays: Set<Int>, overrides: [Int: Int],
                      exceptions: [String: Int] = [:], now: Date = Date(),
                      calendar: Calendar = .current) -> [Slot] {
        let days = weekdays.isEmpty ? Set(1...7) : weekdays.filter { (1...7).contains($0) }
        func regular(_ day: Int) -> Int {
            overrides[day].flatMap { (0..<24 * 60).contains($0) ? $0 : nil } ?? minutes
        }

        var single: [Slot] = []
        var split = Set<Int>()
        for (key, value) in exceptions.sorted(by: { $0.key < $1.key }) {
            guard let date = AlarmExceptions.date(ofDay: key, calendar: calendar) else { continue }
            if value != AlarmExceptions.skip { single.append(Slot(minutes: value, weekdays: [], day: key)) }
            let weekday = calendar.component(.weekday, from: date)
            guard days.contains(weekday), split.insert(weekday).inserted else { continue }
            for week in 1...weeksAhead {
                guard let later = calendar.date(byAdding: .day, value: 7 * week, to: date) else { continue }
                let laterKey = AlarmExceptions.dayKey(later, calendar: calendar)
                guard exceptions[laterKey] == nil else { continue }
                single.append(Slot(minutes: regular(weekday), weekdays: [], day: laterKey))
            }
        }

        var byTime: [Int: [Int]] = [:]
        for day in days.subtracting(split).sorted() { byTime[regular(day), default: []].append(day) }
        let repeating = byTime.keys.sorted().map { Slot(minutes: $0, weekdays: byTime[$0] ?? []) }
        let ahead = single.filter { ($0.fireDate(calendar: calendar) ?? .distantPast) > now }
        return repeating + ahead.sorted { ($0.day ?? "") < ($1.day ?? "") }
    }
}

/// How the iPhone will wake the user. Stored as a raw string so the alarm screen can observe it.
enum PhoneAlarmStatus: String {
    static let key = "alarm.phoneStatus"
    static let enabledKey = "alarm.phoneRings"
    /// A real system alarm: rings through silent mode and Focus.
    case systemAlarm
    /// Only a notification: silent mode or Focus can mute it.
    case notification
    /// Neither is allowed, so nothing on the iPhone will ring.
    case blocked
    case off

    /// Off unless switched on: the strap wakes silently, and the iPhone's own alarm is set in the Clock app.
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) }
}
