import SwiftUI
import StrandDesign

/// The night photo behind the top of Today. It fades into the canvas below, so the cards sit on the normal
/// background. The same picture heads the Sleep tab.
struct NightSkyBackdrop: View {
    static let height: CGFloat = 540

    var body: some View {
        ZStack {
            Color(hex: "#0B1424")
            Image("sleepNightHero").resizable().scaledToFill()
            // Darker on the left, where the title and the big figure stand.
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height, alignment: .top)
        .clipped()
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0.48), .init(color: .clear, location: 0.98)],
                           startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Last night in one glance: hours slept, the goal, and when.
struct NightHeadlineView: View {
    let night: NightHeadline?
    let isToday: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Slept")
                .font(StrandFont.rounded(16, weight: .medium))
                .foregroundStyle(StrandPalette.textSecondary)
            if let night {
                duration(night.asleepMin)
                TodayBar(fraction: night.goalFraction,
                         colors: [Color(hex: "#7FA9E6"), Color(hex: "#D5E5FB")], track: .white.opacity(0.22))
                    .padding(.top, 10)
                HStack(alignment: .firstTextBaseline) {
                    if let bed = night.bedTs, let wake = night.wakeTs {
                        Text("\(Night.clockString(bed)) to \(Night.clockString(wake))")
                    }
                    Spacer(minLength: NoopMetrics.space2)
                    Text(goalText(night)).multilineTextAlignment(.trailing)
                }
                .font(StrandFont.subhead)
                .foregroundStyle(StrandPalette.textSecondary)
                .padding(.top, NoopMetrics.space2)
            } else {
                Text("No data")
                    .font(StrandFont.rounded(40, weight: .semibold))
                    .foregroundStyle(StrandPalette.textPrimary)
                    .padding(.vertical, NoopMetrics.space2)
                if isToday {
                    Text("No data from last night yet. Sync your strap or the Watch shortcut.")
                        .font(StrandFont.subhead)
                        .foregroundStyle(StrandPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 8, y: 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func duration(_ minutes: Double) -> some View {
        let m = Int(minutes.rounded())
        func unit(_ s: String) -> Text { Text(verbatim: s).font(StrandFont.rounded(30, weight: .semibold)) }
        func number(_ n: Int) -> Text { Text(verbatim: String(n)).font(StrandFont.rounded(74, weight: .semibold)) }
        return (number(m / 60) + unit(" h  ") + number(m % 60) + unit(" min"))
            .foregroundColor(StrandPalette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private func goalText(_ night: NightHeadline) -> String {
        let goal = Self.short(night.goalMin)
        return night.shortfallMin == 0
            ? String(localized: "Goal \(goal) reached")
            : String(localized: "Goal \(goal), \(Self.short(night.shortfallMin)) missing")
    }

    /// "9 h", "25 min" or "1 h 25 min".
    static func short(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
}

/// A flat progress bar. The liquid tubes further down are animated canvases, too busy under a headline.
struct TodayBar: View {
    let fraction: Double
    let colors: [Color]
    var track: Color = StrandPalette.surfaceInset

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: fraction > 0 ? max(g.size.height, g.size.width * min(1, fraction)) : 0)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
