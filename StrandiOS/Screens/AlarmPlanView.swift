import SwiftUI
import StrandDesign

/// The iPhone's alarm screen: when it rings next, the regular week, and the evening signal.
///
/// Every line about the next alarm comes from `AppModel.nextAlarm(from:)`, the same answer the strap and the
/// iPhone alarm are armed with, resolved against one clock per render.
struct AlarmPlanView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var behavior: BehaviorStore

    @State private var overrides = WindDownNudge.perDayWakeOverrides
    @State private var exceptions = AlarmExceptions.current()
    @State private var pickingOnce = false
    @State private var onceMinutes = 8 * 60

    @State private var bedtimeOn = BedtimeSignal.isEnabled
    @State private var bedtimeMinutes = BedtimeSignal.minutes
    @State private var sleepGoal = WindDownNudge.sleepNeedMinutes
    @State private var notificationsBlocked = false

    /// Calendar weekday numbers, Monday first.
    private static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        ScreenScaffold(title: "Alarms", subtitle: "Waking up and going to bed.",
                       topBackground: liquidScaffoldSky()) {
            VStack(alignment: .leading, spacing: NoopMetrics.sectionGap) {
                nextCard
                if behavior.smartAlarmEnabled { planCard }
                bedtimeCard
                if behavior.smartAlarmEnabled { strapCard }
                PhoneAlarmCard()
            }
        }
        .onChange(of: behavior.smartAlarmEnabled) { _, on in
            if !on { AlarmExceptions.clear(); exceptions = [:]; pickingOnce = false }
            model.applySmartAlarm()
        }
        .onChange(of: behavior.smartAlarmMinutes) { _, _ in model.applySmartAlarm() }
        .onChange(of: behavior.smartAlarmWeekdays) { _, _ in model.applySmartAlarm() }
        .onChange(of: bedtimeOn) { _, _ in applyBedtime() }
        .onChange(of: bedtimeMinutes) { _, _ in applyBedtime() }
        .onChange(of: sleepGoal) { _, goal in WindDownNudge.setSleepNeedMinutes(goal) }
        .task { applyBedtime() }
    }

    // MARK: - Next alarm

    private var nextCard: some View {
        NoopCard(tint: behavior.smartAlarmEnabled ? StrandPalette.accent : nil) {
            VStack(alignment: .leading, spacing: NoopMetrics.space4) {
                Toggle(isOn: $behavior.smartAlarmEnabled) {
                    Text("Wake me")
                        .font(StrandFont.headline)
                        .foregroundStyle(StrandPalette.textPrimary)
                }
                .tint(StrandPalette.accent)
                if behavior.smartAlarmEnabled {
                    TimelineView(.periodic(from: .now, by: 30)) { tick in nextContent(tick.date) }
                } else {
                    Text("The alarm is off. Your plan is kept.")
                        .font(StrandFont.subhead)
                        .foregroundStyle(StrandPalette.textSecondary)
                }
            }
        }
    }

    private func nextContent(_ now: Date) -> some View {
        let next = model.nextAlarm(from: now)
        return VStack(alignment: .leading, spacing: NoopMetrics.space4) {
            if let next {
                VStack(alignment: .leading, spacing: NoopMetrics.space1) {
                    Text(clock(next))
                        .font(StrandFont.number(52))
                        .foregroundStyle(StrandPalette.textPrimary)
                    Text(dayName(next, now: now))
                        .font(StrandFont.subhead)
                        .foregroundStyle(StrandPalette.textSecondary)
                }
                .accessibilityElement(children: .combine)
            } else {
                Text("No alarm in the next days.")
                    .font(StrandFont.subhead)
                    .foregroundStyle(StrandPalette.textSecondary)
            }
            ForEach(pending(now), id: \.day) { exceptionRow($0, now: now) }
            if let next, canSkip(next, now: now) {
                Button { set(AlarmExceptions.skip, on: next) } label: { Text(skipLabel(next, now: now)) }
                    .buttonStyle(NoopButtonStyle(.primary, fullWidth: true))
            }
            onceSection(now: now, next: next)
            Text("This only changes this app. An alarm in the Clock app rings anyway.")
                .font(StrandFont.footnote)
                .foregroundStyle(StrandPalette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A skip can only be planned for the coming week, so the plan never runs out of alarms.
    private func canSkip(_ next: Date, now: Date) -> Bool {
        let week = Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now
        return next <= week && exceptions[AlarmExceptions.dayKey(next)] == nil
    }

    private func skipLabel(_ date: Date, now: Date) -> String {
        switch daysUntil(date, now: now) {
        case 0:  return String(localized: "Skip today")
        case 1:  return String(localized: "Skip tomorrow")
        default: return String(localized: "Skip \(weekdayName(date))")
        }
    }

    // MARK: One-time changes

    private struct Pending { var day: String; var fires: Date; var skipped: Bool }

    /// The one-time changes still ahead. A skipped day counts until its regular time has passed.
    private func pending(_ now: Date) -> [Pending] {
        exceptions.keys.sorted().compactMap { key in
            guard let value = exceptions[key], let noon = AlarmExceptions.date(ofDay: key) else { return nil }
            let skipped = value == AlarmExceptions.skip
            let minutes = skipped ? regularMinutes(on: noon) : value
            guard let fires = at(minutes, on: noon), fires > now else { return nil }
            return Pending(day: key, fires: fires, skipped: skipped)
        }
    }

    private func exceptionRow(_ item: Pending, now: Date) -> some View {
        HStack(spacing: NoopMetrics.space3) {
            Image(systemName: item.skipped ? "bell.slash.fill" : "clock.fill")
                .foregroundStyle(StrandPalette.accent)
                .accessibilityHidden(true)
            Text(item.skipped ? String(localized: "\(dayName(item.fires, now: now)): no alarm")
                              : String(localized: "\(dayName(item.fires, now: now)): once at \(clock(item.fires))"))
                .font(StrandFont.subhead)
                .foregroundStyle(StrandPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Back to plan") { set(nil, on: item.fires) }
                .font(StrandFont.subhead)
                .foregroundStyle(StrandPalette.accent)
        }
        .frame(minHeight: 44)
    }

    @ViewBuilder private func onceSection(now: Date, next: Date?) -> some View {
        let day = AlarmExceptions.oneOffDay(now: now, next: next)
        let isToday = Calendar.current.isDate(day, inSameDayAs: now)
        Button {
            onceMinutes = regularMinutes(on: day)
            pickingOnce.toggle()
        } label: {
            Text(isToday ? "Different time today only" : "Different time tomorrow only")
        }
        .buttonStyle(NoopButtonStyle(.secondary, fullWidth: true))
        if pickingOnce {
            HStack(spacing: NoopMetrics.space3) {
                DatePicker(isToday ? "Today" : "Tomorrow", selection: time($onceMinutes),
                           displayedComponents: .hourAndMinute)
                    .font(StrandFont.body)
                Button {
                    set(onceMinutes, on: day)
                    pickingOnce = false
                } label: { Text("Set alarm") }
                    .buttonStyle(NoopButtonStyle(.primary))
                    .disabled((at(onceMinutes, on: day) ?? .distantPast) <= now)
            }
        }
    }

    private func set(_ value: Int?, on day: Date) {
        AlarmExceptions.set(value, day: AlarmExceptions.dayKey(day))
        exceptions = AlarmExceptions.current()
        model.applySmartAlarm()
    }

    // MARK: - Weekly plan

    private var planCard: some View {
        NoopCard {
            VStack(alignment: .leading, spacing: NoopMetrics.space3) {
                Text("Regular plan")
                    .font(StrandFont.headline)
                    .foregroundStyle(StrandPalette.textPrimary)
                DatePicker("Wake time", selection: time($behavior.smartAlarmMinutes),
                           displayedComponents: .hourAndMinute)
                    .font(StrandFont.body)
                    .foregroundStyle(StrandPalette.textPrimary)
                ForEach(Self.weekdayOrder, id: \.self) { day in
                    Divider().overlay(StrandPalette.hairline)
                    dayRow(day)
                }
                Text("A day with a time of its own keeps it when you change the wake time above.")
                    .font(StrandFont.footnote)
                    .foregroundStyle(StrandPalette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func dayRow(_ day: Int) -> some View {
        let on = SmartAlarmView.alarmWeekdayIsSelected(day, in: behavior.smartAlarmWeekdays)
        let name = Self.weekdayName(day)
        return HStack(spacing: NoopMetrics.space3) {
            Text(name)
                .font(StrandFont.body)
                .foregroundStyle(on ? StrandPalette.textPrimary : StrandPalette.textTertiary)
            Spacer(minLength: 0)
            if on {
                if overrides[day] != nil {
                    Button { setOwnTime(nil, day: day) } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .foregroundStyle(StrandPalette.textSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(name): use the regular time")
                }
                DatePicker(name, selection: ownTime(day), displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
            Toggle(name, isOn: dayBinding(day))
                .labelsHidden()
                .tint(StrandPalette.accent)
        }
        .frame(minHeight: 44)
    }

    private func dayBinding(_ day: Int) -> Binding<Bool> {
        Binding(
            get: { SmartAlarmView.alarmWeekdayIsSelected(day, in: behavior.smartAlarmWeekdays) },
            set: { on in
                // An empty set means every day, so the last day cannot be taken out: the alarm goes off instead.
                if !on, behavior.smartAlarmWeekdays == [day] {
                    behavior.smartAlarmEnabled = false
                } else {
                    behavior.smartAlarmWeekdays = SmartAlarmView.alarmToggledWeekday(day, in: behavior.smartAlarmWeekdays)
                }
            })
    }

    private func ownTime(_ day: Int) -> Binding<Date> {
        time(Binding(get: { overrides[day] ?? behavior.smartAlarmMinutes }, set: { setOwnTime($0, day: day) }))
    }

    private func setOwnTime(_ minutes: Int?, day: Int) {
        WindDownNudge.setWakeOverride(weekday: day, minutes: minutes == behavior.smartAlarmMinutes ? nil : minutes)
        overrides = WindDownNudge.perDayWakeOverrides
        model.applySmartAlarm()
    }

    // MARK: - Bedtime signal

    private var bedtimeCard: some View {
        NoopCard(tint: bedtimeOn ? StrandPalette.restColor : nil) {
            VStack(alignment: .leading, spacing: NoopMetrics.space3) {
                Toggle(isOn: $bedtimeOn) {
                    Text("Bedtime signal")
                        .font(StrandFont.headline)
                        .foregroundStyle(StrandPalette.textPrimary)
                }
                .tint(StrandPalette.accent)
                Text("Every day, weekends too: the strap buzzes and this iPhone shows a short message.")
                    .font(StrandFont.subhead)
                    .foregroundStyle(StrandPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if bedtimeOn {
                    DatePicker("Time", selection: time($bedtimeMinutes), displayedComponents: .hourAndMinute)
                        .font(StrandFont.body)
                        .foregroundStyle(StrandPalette.textPrimary)
                    if notificationsBlocked { blockedNotice }
                    Button {
                        model.buzzBedtimeSignal()
                        BedtimeSignal.notifyNow()
                    } label: { Text("Try the signal") }
                        .buttonStyle(NoopButtonStyle(.secondary, fullWidth: true))
                    Text("The buzz needs the strap connected and the app running in the background. Do not swipe the app away.")
                        .font(StrandFont.footnote)
                        .foregroundStyle(StrandPalette.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Divider().overlay(StrandPalette.hairline)
                Stepper(value: $sleepGoal, in: 300...660, step: 15) {
                    Text("Sleep goal: \(NightHeadlineView.short(sleepGoal))")
                        .font(StrandFont.body)
                        .foregroundStyle(StrandPalette.textPrimary)
                }
                TimelineView(.periodic(from: .now, by: 60)) { tick in
                    if let asleep = asleepBy(tick.date) {
                        Text("For that you should be asleep at \(clock(asleep)).")
                            .font(StrandFont.subhead)
                            .foregroundStyle(StrandPalette.textSecondary)
                    }
                }
            }
        }
    }

    private var blockedNotice: some View {
        HStack(spacing: NoopMetrics.space3) {
            Text("Notifications are off for this app.")
                .font(StrandFont.subhead)
                .foregroundStyle(StrandPalette.statusWarning)
            Spacer(minLength: 0)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(StrandFont.subhead)
            .foregroundStyle(StrandPalette.accent)
        }
    }

    /// When to be asleep for the sleep goal, counted back from the next alarm. Only for the coming night.
    private func asleepBy(_ now: Date) -> Date? {
        guard let next = model.nextAlarm(from: now), next.timeIntervalSince(now) < 24 * 3600 else { return nil }
        let asleep = next.addingTimeInterval(-Double(sleepGoal) * 60)
        return asleep > now ? asleep : nil
    }

    private func applyBedtime() {
        BedtimeSignal.update(enabled: bedtimeOn, minutes: bedtimeMinutes)
        guard bedtimeOn else { return }
        Task {
            notificationsBlocked = !(await BedtimeSignal.requestPermission())
            BedtimeSignal.schedule()   // iOS drops what was planned before it was allowed
        }
    }

    // MARK: - Strap

    private var strapCard: some View {
        NoopCard {
            VStack(alignment: .leading, spacing: NoopMetrics.space3) {
                Text("Strap")
                    .font(StrandFont.headline)
                    .foregroundStyle(StrandPalette.textPrimary)
                StrapAlarmStatusRow()
                Text("At the wake time the strap buzzes again and again until you quickly tap it twice, for 10 minutes at most. It has to be connected for that.")
                    .font(StrandFont.footnote)
                    .foregroundStyle(StrandPalette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                WakeBuzzButton()
            }
        }
    }

    // MARK: - Helpers

    /// The regular wake time of a day, whether or not its alarm is on.
    private func regularMinutes(on day: Date) -> Int {
        overrides[Calendar.current.component(.weekday, from: day)] ?? behavior.smartAlarmMinutes
    }

    private func at(_ minutes: Int, on day: Date) -> Date? {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }

    /// Bridges minutes since midnight to a time picker.
    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: { at(minutes.wrappedValue, on: Date()) ?? Date() },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
    }

    private func daysUntil(_ date: Date, now: Date) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
    }

    private func dayName(_ date: Date, now: Date) -> String {
        switch daysUntil(date, now: now) {
        case 0:  return String(localized: "Today")
        case 1:  return String(localized: "Tomorrow")
        default: return formatted(date, "EEEE d MMMM")
        }
    }

    private func weekdayName(_ date: Date) -> String { formatted(date, "EEEE") }

    private func clock(_ date: Date) -> String { formatted(date, "jj:mm") }

    private func formatted(_ date: Date, _ template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.activeLocale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    private static func weekdayName(_ day: Int) -> String {
        var calendar = Calendar.current
        calendar.locale = AppLanguage.activeLocale
        return calendar.standaloneWeekdaySymbols[day - 1]
    }
}

/// Starts the wake buzz on the spot, so the double tap can be tried by day, and stops one that is running.
/// A view of its own: the live state changes every second and must not redraw the page.
private struct WakeBuzzButton: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var live: LiveState

    var body: some View {
        Button {
            if !model.stopWakeBuzz() { model.startWakeBuzz() }
        } label: {
            Text(model.wakeBuzzRunning ? "Stop buzzing" : "Try the alarm")
        }
        .buttonStyle(NoopButtonStyle(model.wakeBuzzRunning ? .primary : .secondary, fullWidth: true))
        .disabled(!live.connected && !model.wakeBuzzRunning)
    }
}
