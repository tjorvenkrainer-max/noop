#if os(iOS)
import SwiftUI
import StrandDesign

/// When the Watch shortcut last delivered, and what. Reads defaults only, so it costs nothing on Today.
struct WatchSyncCard: View {
    @AppStorage(WatchShortcutImport.lastAtKey) private var lastAt: Double = 0
    @AppStorage(WatchShortcutImport.lastSummaryKey) private var summary = ""

    var body: some View {
        NoopCard {
            VStack(alignment: .leading, spacing: NoopMetrics.space2) {
                Label("Apple Watch via Shortcut", systemImage: "applewatch")
                    .font(StrandFont.headline)
                    .foregroundStyle(StrandPalette.textPrimary)
                Text(Self.lastSyncText(lastAt))
                    .font(StrandFont.subhead)
                    .foregroundStyle(StrandPalette.textSecondary)
                if !summary.isEmpty {
                    Text(summary)
                        .font(StrandFont.footnote)
                        .foregroundStyle(StrandPalette.textTertiary)
                }
                Text("Build a shortcut that sends Watch data with the action Import Watch Data, and run it when NOOP opens.")
                    .font(StrandFont.footnote)
                    .foregroundStyle(StrandPalette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    static func lastSyncText(_ at: Double) -> String {
        guard at > 0 else { return String(localized: "Watch: never synced") }
        let when = Date(timeIntervalSince1970: at).formatted(date: .abbreviated, time: .shortened)
        return String(localized: "Watch synced: \(when)")
    }
}
#endif
