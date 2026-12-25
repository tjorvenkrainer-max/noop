import Foundation
import UserNotifications

/// A fixed evening signal, every day of the week: the strap buzzes and the iPhone shows a short
/// notification. It has nothing to do with the wake alarm.
///
/// The notification is held by iOS and arrives with the app closed. The buzz is a live command, so it
/// needs a connected strap and a running app. The strap has one alarm slot and that belongs to the wake
/// alarm, so the buzz is never stored on the strap.
enum BedtimeSignal {
    static let enabledKey = "bedtime.enabled"
    static let minutesKey = "bedtime.minutes"
    static let defaultMinutes = 21 * 60
    private static let lastBuzzKey = "bedtime.lastBuzzDay"
    private static let requestId = "bedtime-signal"

    /// How late the buzz may still come, for a strap that connects after the set time.
    static let window: TimeInterval = 30 * 60

    static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    static var minutes: Int {
        let stored = UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
        return (0..<24 * 60).contains(stored) ? stored : defaultMinutes
    }

    /// Whether the buzz is due: the set time has come, less than `window` ago, and today had none yet.
    static func isDue(now: Date, minutes: Int, lastDay: String?, calendar: Calendar = .current) -> Bool {
        guard let at = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: now)
        else { return false }
        let late = now.timeIntervalSince(at)
        return late >= 0 && late < window && lastDay != AlarmExceptions.dayKey(now, calendar: calendar)
    }

    static func buzzIsDue(now: Date = Date()) -> Bool {
        isEnabled && isDue(now: now, minutes: minutes, lastDay: UserDefaults.standard.string(forKey: lastBuzzKey))
    }

    static func markBuzzed(now: Date = Date()) {
        UserDefaults.standard.set(AlarmExceptions.dayKey(now), forKey: lastBuzzKey)
    }

    /// Store the setting and re-plan. A new time later today counts as a new signal.
    static func update(enabled: Bool, minutes: Int, now: Date = Date()) {
        let d = UserDefaults.standard
        if minutes != self.minutes,
           let at = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: now),
           at > now {
            d.removeObject(forKey: lastBuzzKey)
        }
        d.set(enabled, forKey: enabledKey)
        d.set(minutes, forKey: minutesKey)
        schedule()
    }

    /// Bring the daily notification in line with the setting. Adding it again under the same id replaces it.
    static func schedule() {
        let center = UNUserNotificationCenter.current()
        guard isEnabled else {
            center.removePendingNotificationRequests(withIdentifiers: [requestId])
            return
        }
        let time = minutes
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: time / 60, minute: time % 60), repeats: true)
        center.add(UNNotificationRequest(identifier: requestId, content: content, trigger: trigger))
    }

    /// Show the notification right away, to try it out.
    static func notifyNow() {
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: requestId + "-test", content: content, trigger: nil))
    }

    private static var content: UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time for bed")
        content.body = String(localized: "Put the phone away and wind down.")
        content.sound = .default
        return content
    }

    /// Ask for permission when it was never asked. Returns whether notifications will arrive.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }
}
