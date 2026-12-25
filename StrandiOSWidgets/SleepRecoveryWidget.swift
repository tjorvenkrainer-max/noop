import StrandDesign
import SwiftUI
import WidgetKit

/// Last night's sleep beside this morning's recovery, on the Home Screen and the Lock Screen. It reads the
/// snapshot the app publishes, so it shows what Today shows; a value that is missing stays a dash.
struct SleepRecoveryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NOOPEntry

    private var snap: WidgetSnapshot { entry.snapshot }
    private var sleep: Int? { snap.sleepToday(now: entry.date) }
    private var recovery: Int? { snap.recoveryToday(now: entry.date) }
    private var goalShare: Double {
        guard let sleep, let goal = snap.sleepGoalMin, goal > 0 else { return 0 }
        return min(1, Double(sleep) / Double(goal))
    }
    private var recoveryColor: Color {
        recovery.map { StrandPalette.recoveryColor(Double($0)) } ?? StrandPalette.textTertiary
    }

    static func duration(_ minutes: Int?) -> String {
        minutes.map { "\($0 / 60) h \($0 % 60) min" } ?? "–"
    }
    private var recoveryText: String { recovery.map { "\($0) %" } ?? "–" }

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(String(localized: "Sleep")) \(Self.duration(sleep)), "
                + "\(String(localized: "Charge")) \(recoveryText)"))
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            Text(verbatim: "\(Self.duration(sleep)) · \(recoveryText)")
        case .accessoryRectangular:
            HStack {
                accessory("Sleep", Self.duration(sleep))
                Spacer(minLength: 4)
                accessory("Charge", recoveryText)
            }
        case .systemMedium:
            HStack(alignment: .top, spacing: 20) {
                sleepBlock.frame(maxWidth: .infinity, alignment: .leading)
                recoveryBlock.frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
        default:
            VStack(alignment: .leading, spacing: 10) {
                sleepBlock
                Spacer(minLength: 0)
                recoveryBlock
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func accessory(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 12, weight: .medium))
            Text(verbatim: value)
                .font(.system(size: 17, weight: .semibold).width(.condensed))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var sleepBlock: some View {
        block("Sleep", Self.duration(sleep), StrandPalette.textPrimary, share: goalShare, bar: Self.moonlight)
    }

    private var recoveryBlock: some View {
        block("Charge", recoveryText, recoveryColor, share: Double(recovery ?? 0) / 100, bar: recoveryColor)
    }

    private func block(_ title: LocalizedStringKey, _ value: String, _ tint: Color,
                       share: Double, bar: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(StrandPalette.textSecondary)
            Text(verbatim: value)
                .font(.system(size: 26, weight: .semibold).width(.condensed))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(StrandPalette.textTertiary.opacity(0.25))
                    Capsule().fill(bar).frame(width: g.size.width * max(0, min(1, share)))
                }
            }
            .frame(height: 5)
        }
    }

    private static let moonlight = Color(red: 0.87, green: 0.92, blue: 1)
}

struct SleepRecoveryWidget: Widget {
    static let kind = "SleepRecoveryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: NOOPProvider()) { entry in
            SleepRecoveryWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.03, green: 0.07, blue: 0.16),
                                            Color(red: 0.08, green: 0.17, blue: 0.32)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .environment(\.colorScheme, .dark)
        }
        .configurationDisplayName("Sleep and recovery")
        .description("Last night's sleep and this morning's recovery.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
