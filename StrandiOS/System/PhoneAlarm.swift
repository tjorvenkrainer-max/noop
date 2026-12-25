import Foundation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
#endif

/// The iPhone's own wake, independent of the strap: a system alarm (AlarmKit) from iOS 26, otherwise a
/// repeating notification. Both are held by iOS, so they fire with NOOP closed and no strap connected.
@MainActor
enum PhoneAlarm {
    private static let planKey = "alarm.phonePlan"
    private static var running: Task<Void, Never>?

    /// Bring the scheduled alarms in line with the settings. An empty plan clears everything.
    static func apply(slots: [PhoneAlarmPlan.Slot], scheduleNotification: @escaping () -> Void,
                      log: @escaping (String) -> Void) {
        let previous = running
        running = Task { @MainActor in
            await previous?.value   // in order, so a fast off/on cannot leave the older plan standing
            guard !slots.isEmpty else {
                clearSystemAlarms()
                AppModel.cancelSmartAlarmBackupNotification()
                setStatus(.off)
                return
            }
            if await scheduleSystemAlarms(slots, log: log) {
                AppModel.cancelSmartAlarmBackupNotification()
                setStatus(.systemAlarm)
                return
            }
            // Ask first, so the status below reflects the answer rather than the moment before it.
            let center = UNUserNotificationCenter.current()
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            scheduleNotification()
            let allowed = await center.notificationSettings().authorizationStatus == .authorized
            setStatus(allowed ? .notification : .blocked)
        }
    }

    private static func setStatus(_ status: PhoneAlarmStatus) {
        UserDefaults.standard.set(status.rawValue, forKey: PhoneAlarmStatus.key)
    }

    private static func clearSystemAlarms() {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            for alarm in (try? AlarmManager.shared.alarms) ?? [] { try? AlarmManager.shared.cancel(id: alarm.id) }
        }
        #endif
        UserDefaults.standard.removeObject(forKey: planKey)
    }

    /// True only when every slot is held by the system.
    private static func scheduleSystemAlarms(_ slots: [PhoneAlarmPlan.Slot],
                                             log: (String) -> Void) async -> Bool {
        #if canImport(AlarmKit)
        guard #available(iOS 26.0, *) else { return false }
        let manager = AlarmManager.shared
        do {
            guard try await manager.requestAuthorization() == .authorized else {
                log("iPhone alarm: permission not granted, using a notification instead")
                return false
            }
            // This runs on every strap connect. Never touch the plan while an alarm rings, because
            // re-planning cancels it, and leave a matching plan alone.
            if try manager.alarms.contains(where: { $0.state == .alerting }) { return true }
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys   // compared byte for byte across launches
            let plan = try encoder.encode(slots)
            if UserDefaults.standard.data(forKey: planKey) == plan, try manager.alarms.count == slots.count {
                return true
            }
            clearSystemAlarms()
            for slot in slots {
                let schedule: Alarm.Schedule
                if let once = slot.fireDate() {
                    schedule = .fixed(once)
                } else {
                    schedule = .relative(.init(time: .init(hour: slot.minutes / 60, minute: slot.minutes % 60),
                                               repeats: .weekly(slot.weekdays.compactMap(weekday))))
                }
                let stop = AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.circle")
                let alert = AlarmPresentation.Alert(title: "Smart alarm", stopButton: stop)
                let attributes = AlarmAttributes<PhoneAlarmMetadata>(
                    presentation: AlarmPresentation(alert: alert), metadata: PhoneAlarmMetadata(),
                    tintColor: .accentColor)
                _ = try await manager.schedule(id: UUID(), configuration: .alarm(schedule: schedule,
                                                                                attributes: attributes))
            }
            UserDefaults.standard.set(plan, forKey: planKey)
            log("iPhone alarm: \(slots.count) system alarm(s) scheduled")
            return true
        } catch {
            clearSystemAlarms()
            log("iPhone alarm: system alarm failed (\(error)), using a notification instead")
            return false
        }
        #else
        return false
        #endif
    }

    private nonisolated static func weekday(_ number: Int) -> Locale.Weekday? {
        let all: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        return (1...7).contains(number) ? all[number - 1] : nil
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct PhoneAlarmMetadata: AlarmMetadata {}
#endif
