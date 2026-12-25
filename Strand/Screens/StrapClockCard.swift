import SwiftUI
import StrandDesign

/// #2869: is the strap's own clock right, and is it handing over what it saved?
///
/// A WHOOP 4.0 with an invalid clock keeps streaming live heart rate and saves nothing, so the failure is
/// invisible until a night is missing. This states only what a read-back proved: correct, wrong, or unknown.
struct StrapClockCard: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var live: LiveState
    @AppStorage("sync.lastFetchedAt") private var fetchedAt: Double = 0
    @AppStorage("sync.lastFetchedRows") private var fetchedRows: Int = 0
    @AppStorage("noop.lastFirmware") private var lastFirmware: String = ""
    @State private var preparingLog = false
    @State private var logFailed = false

    var body: some View {
        NoopCard(tint: tint) {
            VStack(alignment: .leading, spacing: NoopMetrics.space3) {
                HStack(spacing: NoopMetrics.space3) {
                    Image(systemName: icon)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: NoopMetrics.space1) {
                        Text("Strap clock")
                            .font(StrandFont.headline)
                            .foregroundStyle(StrandPalette.textPrimary)
                        Text(stateText)
                            .font(StrandFont.subhead)
                            .foregroundStyle(StrandPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                row(String(localized: "Difference to iPhone"), differenceText)
                row(String(localized: "Last checked"), checkedText)
                row(String(localized: "Firmware"), firmwareText)
                row(String(localized: "Last history fetched"), fetchedText)
                Button { model.ble.recheckStrapClock() } label: { Text("Set clock again") }
                    .buttonStyle(NoopButtonStyle(.secondary, fullWidth: true))
                    .disabled(!live.connected || live.strapClockChecking)
                Button { shareLog() } label: {
                    Text(preparingLog ? "Preparing…" : "Share troubleshooting log")
                }
                .buttonStyle(NoopButtonStyle(.secondary, fullWidth: true))
                .disabled(preparingLog)
                if logFailed {
                    Text("The log could not be shared. Close other open windows of the app and try again.")
                        .font(StrandFont.footnote)
                        .foregroundStyle(StrandPalette.statusWarning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(StrandPalette.textSecondary)
            Spacer(minLength: NoopMetrics.space3)
            Text(value)
                .foregroundStyle(StrandPalette.textPrimary)
                .multilineTextAlignment(.trailing)
        }
        .font(StrandFont.footnote)
        .accessibilityElement(children: .combine)
    }

    /// The verdict belongs to the link it was read on, so without a link the clock is not known to be right.
    private var state: StrapClockStatus.State {
        live.connected ? (live.strapClock?.state ?? .unknown) : .unknown
    }

    private var tint: Color {
        switch state {
        case .correct: return StrandPalette.statusPositive
        case .wrong:   return StrandPalette.statusWarning
        case .unknown: return StrandPalette.textSecondary
        }
    }

    private var icon: String {
        switch state {
        case .correct: return "checkmark.circle.fill"
        case .wrong:   return "exclamationmark.triangle.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    private var stateText: String {
        if !live.connected { return String(localized: "Unknown: the strap is not connected.") }
        if live.strapClockChecking { return String(localized: "Checking the clock…") }
        switch state {
        case .correct: return String(localized: "Clock is correct.")
        case .wrong:   return String(localized: "Clock is wrong. The strap may not save data while it is disconnected.")
        case .unknown: return String(localized: "Unknown: the strap did not answer the clock check.")
        }
    }

    private var differenceText: String {
        guard let delta = live.strapClock?.deltaSeconds else { return "–" }
        return String(localized: "\(delta) s")
    }

    private var checkedText: String {
        live.strapClock.map { $0.checkedAt.formatted(date: .abbreviated, time: .shortened) } ?? "–"
    }

    private var firmwareText: String {
        live.strapFirmware ?? (lastFirmware.isEmpty ? "–" : lastFirmware)
    }

    private var fetchedText: String {
        guard fetchedAt > 0 else { return String(localized: "Nothing yet") }
        let when = Date(timeIntervalSince1970: fetchedAt).formatted(date: .abbreviated, time: .shortened)
        return String(localized: "\(when), \(fetchedRows) records")
    }

    private func shareLog() {
        preparingLog = true
        logFailed = false
        Task {
            let extra = await DebugDataDiagnostics.dynamicLines(repo: model.repo, within: 5)
            logFailed = !FileExport.exportText(live.exportableLogText(extraHeaderLines: extra),
                                               suggestedName: FileExport.timestampedName("noop-strap-log", ext: "txt"))
            preparingLog = false
        }
    }
}

/// The strap's own answer about the alarm written to it. Its own view so only this row observes `LiveState`;
/// the alarm screen around it stays clear of the 1 Hz heart-rate updates.
struct StrapAlarmStatusRow: View {
    @EnvironmentObject private var live: LiveState

    var body: some View {
        HStack(alignment: .top, spacing: NoopMetrics.space3) {
            Image(systemName: confirmed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(confirmed ? StrandPalette.statusPositive : StrandPalette.statusWarning)
                .accessibilityHidden(true)
            Text(text)
                .font(StrandFont.subhead)
                .foregroundStyle(StrandPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var confirmed: Bool {
        if case .confirmed = live.strapAlarm { return true }
        return false
    }

    private var text: String {
        switch live.strapAlarm {
        case .confirmed(let epoch):
            let when = Date(timeIntervalSince1970: TimeInterval(epoch))
                .formatted(.dateTime.weekday(.wide).hour().minute())
            return String(localized: "Alarm confirmed: the strap has stored \(when).")
        case .clockNotConfirmed:
            return String(localized: "Alarm NOT set on the strap: its clock could not be confirmed. Rely on the iPhone alarm.")
        case .rejected:
            return String(localized: "Alarm NOT confirmed: the strap has stored a different time or none. Rely on the iPhone alarm.")
        case .noReply:
            return String(localized: "Alarm NOT confirmed: the strap did not answer. Rely on the iPhone alarm.")
        case .pending where live.connected:
            return String(localized: "Setting the alarm on the strap…")
        case .pending, .none:
            return String(localized: "Alarm not confirmed yet. Connect the strap so it can be set and checked.")
        }
    }
}

#if os(iOS)
/// The iPhone's own alarm beside the strap buzz, and an honest line on how loud it can be.
struct PhoneAlarmCard: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var behavior: BehaviorStore
    @AppStorage(PhoneAlarmStatus.enabledKey) private var enabled = false
    @AppStorage(PhoneAlarmStatus.key) private var statusRaw = PhoneAlarmStatus.off.rawValue

    var body: some View {
        NoopCard {
            VStack(alignment: .leading, spacing: NoopMetrics.space3) {
                Toggle(isOn: $enabled) {
                    Text("Also ring on this iPhone")
                        .font(StrandFont.headline)
                        .foregroundStyle(StrandPalette.textPrimary)
                }
                .tint(StrandPalette.accent)
                Text(detail)
                    .font(StrandFont.footnote)
                    .foregroundStyle(warns ? StrandPalette.statusWarning : StrandPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChangeCompat(of: enabled) { _ in model.applySmartAlarm() }
    }

    private var status: PhoneAlarmStatus { PhoneAlarmStatus(rawValue: statusRaw) ?? .off }

    private var warns: Bool {
        behavior.smartAlarmEnabled && enabled && (status == .notification || status == .blocked)
    }

    private var detail: String {
        guard behavior.smartAlarmEnabled, enabled else {
            return String(localized: "Uses the wake time above. Works without a connected strap.")
        }
        switch status {
        case .systemAlarm:
            return String(localized: "Set as an iPhone alarm. It rings without a connected strap, and in silent mode.")
        case .notification:
            return String(localized: "Set as a notification only. You can miss it in silent mode or Focus. Also set an alarm in the Clock app.")
        case .blocked:
            return String(localized: "This iPhone will NOT ring: allow alarms or notifications for NOOP in Settings.")
        case .off:
            return String(localized: "Setting the iPhone alarm…")
        }
    }
}
#endif
