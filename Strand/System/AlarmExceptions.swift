import Foundation

/// One-time changes to the regular alarm plan: "do not wake me tomorrow" or "tomorrow at another time".
///
/// Keyed by the calendar day they apply to, so each one lapses by itself and the regular plan is never
/// edited. The value is a minute of the day, or `skip`. Shared by the alarm that is armed and the screen
/// that describes it.
enum AlarmExceptions {
    static let key = "alarm.exceptions"
    static let skip = -1

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Noon of the day, which exists in every time zone and on every clock change.
    static func date(ofDay key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// The exceptions that still matter: today's and later ones.
    static func current(now: Date = Date(), calendar: Calendar = .current,
                        defaults: UserDefaults = .standard) -> [String: Int] {
        let stored = defaults.dictionary(forKey: key) as? [String: Int] ?? [:]
        let today = dayKey(now, calendar: calendar)
        return stored.filter { $0.key >= today && ($0.value == skip || (0..<24 * 60).contains($0.value)) }
    }

    /// Set the exception for one day, or clear it with nil. Lapsed days are dropped on the way.
    static func set(_ value: Int?, day: String, now: Date = Date(), calendar: Calendar = .current,
                    defaults: UserDefaults = .standard) {
        var all = current(now: now, calendar: calendar, defaults: defaults)
        all[day] = value
        defaults.set(all, forKey: key)
    }

    /// The day a one-time alarm set at `now` is meant for: tomorrow, or today while the morning is still ahead.
    static func oneOffDay(now: Date = Date(), next: Date?, calendar: Calendar = .current) -> Date {
        let morningAhead = calendar.component(.hour, from: now) < 5
        if morningAhead || next.map({ calendar.isDate($0, inSameDayAs: now) }) == true { return now }
        return calendar.date(byAdding: .day, value: 1, to: now) ?? now
    }

    static func clear(defaults: UserDefaults = .standard) { defaults.removeObject(forKey: key) }
}
