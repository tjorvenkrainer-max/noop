import Foundation

/// The iPhone alarms that mirror the smart alarm: one per distinct wake time, each with its weekdays.
/// Pure, so the per-day overrides are tested without AlarmKit. Weekdays use Calendar numbers (1 = Sunday).
enum PhoneAlarmPlan {
    struct Slot: Equatable, Codable {
        var minutes: Int
        var weekdays: [Int]
    }

    static func slots(minutes: Int, weekdays: Set<Int>, overrides: [Int: Int]) -> [Slot] {
        let days = weekdays.isEmpty ? Set(1...7) : weekdays.filter { (1...7).contains($0) }
        var byTime: [Int: [Int]] = [:]
        for day in days.sorted() {
            let own = overrides[day].flatMap { (0..<24 * 60).contains($0) ? $0 : nil }
            byTime[own ?? minutes, default: []].append(day)
        }
        return byTime.keys.sorted().map { Slot(minutes: $0, weekdays: byTime[$0] ?? []) }
    }
}

/// How the iPhone will wake the user. Stored as a raw string so the alarm screen can observe it.
enum PhoneAlarmStatus: String {
    static let key = "alarm.phoneStatus"
    static let enabledKey = "alarm.phoneBackup"
    /// A real system alarm: rings through silent mode and Focus.
    case systemAlarm
    /// Only a notification: silent mode or Focus can mute it.
    case notification
    /// Neither is allowed, so nothing on the iPhone will ring.
    case blocked
    case off

    /// On unless the user switched it off.
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
}
