import SwiftUI
import StrandDesign

/// The night photo behind the top of Today. It fades into the canvas below, so the cards sit on the normal
/// background. The same picture heads the Sleep tab.
struct NightSkyBackdrop: View {
    /// Tall on Today, where the night's figures stand on it; a shorter strip heads the other pages.
    var height: CGFloat = 560

    var body: some View {
        ZStack {
            Color(hex: "#0B1424")
            Image("sleepNightHero").resizable().scaledToFill()
            // Darker on the left, where the title and the big figure stand.
            LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0.06)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .clipped()
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0.5), .init(color: .clear, location: 0.98)],
                           startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The figures the page leads with. Narrow and heavy, so they carry at a distance without filling the width.
enum TodayFigure {
    static func font(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold).width(.condensed).monospacedDigit()
    }
}

/// The day's Effort in a ring that is full at 100. A lighter stretch marks the Effort that suits today's
/// Charge, so it shows both how much was done and how much is a good idea.
struct EffortRing: View {
    /// The stored 0–100 Effort.
    let effort: Double?
    let target: ClosedRange<Double>?
    /// The figure in the middle, on the wearer's own scale.
    let text: String

    private static let width: CGFloat = 7

    var body: some View {
        ZStack {
            Circle().stroke(StrandPalette.hairlineStrong, lineWidth: Self.width)
            if let target {
                arc(target.lowerBound, target.upperBound, cap: .butt)
                    .foregroundStyle(StrandPalette.effortBright.opacity(0.42))
            }
            if let effort, effort > 0 {
                arc(0, effort, cap: .round).foregroundStyle(StrandPalette.effortColor)
            }
            Text(verbatim: text)
                .font(StrandFont.rounded(21, weight: .semibold))
                .foregroundStyle(StrandPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, Self.width + 4)
        }
        .padding(Self.width / 2)
        .frame(width: 74, height: 74)
    }

    private func arc(_ from: Double, _ to: Double, cap: CGLineCap) -> some View {
        Circle()
            .trim(from: min(max(from / 100, 0), 1), to: min(max(to / 100, 0), 1))
            .stroke(style: StrokeStyle(lineWidth: Self.width, lineCap: cap))
            .rotationEffect(.degrees(-90))
    }
}

/// Last night in one glance: hours slept, the distance to the goal, and how the night went.
struct NightHeadlineView: View {
    let night: NightHeadline?
    let isToday: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let night {
                duration(night.asleepMin)
                Text(verbatim: goalText(night))
                    .font(StrandFont.rounded(17, weight: .medium))
                    .foregroundStyle(StrandPalette.textPrimary)
                if !night.course.isEmpty {
                    NightRibbon(course: night.course).padding(.top, 18)
                }
                if let bed = night.bedTs, let wake = night.wakeTs {
                    HStack {
                        Text(verbatim: Night.clockString(bed))
                        Spacer()
                        if night.fromWatch {
                            Label("Apple Watch", systemImage: "applewatch").font(StrandFont.footnote)
                            Spacer()
                        }
                        Text(verbatim: Night.clockString(wake))
                    }
                    .font(StrandFont.subhead)
                    .foregroundStyle(StrandPalette.textSecondary)
                    .padding(.top, night.course.isEmpty ? 14 : 7)
                }
            } else {
                Text("No data")
                    .font(TodayFigure.font(56))
                    .foregroundStyle(StrandPalette.textPrimary)
                if isToday {
                    Text("No data from last night yet. Sync your strap or the Watch shortcut.")
                        .font(StrandFont.subhead)
                        .foregroundStyle(StrandPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func duration(_ minutes: Double) -> some View {
        let m = Int(minutes.rounded())
        func unit(_ s: String) -> Text { Text(verbatim: s).font(TodayFigure.font(38)) }
        func number(_ n: Int) -> Text { Text(verbatim: String(n)).font(TodayFigure.font(112)) }
        return (number(m / 60) + unit("h ") + number(m % 60) + unit("min"))
            .foregroundColor(StrandPalette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // The face reserves room for accents and descenders that figures never use.
            .padding(.top, -18)
            .padding(.bottom, -14)
    }

    private func goalText(_ night: NightHeadline) -> String {
        night.shortfallMin == 0
            ? String(localized: "slept, goal reached")
            : String(localized: "slept, \(Self.short(night.shortfallMin)) under your goal")
    }

    /// "9 h", "25 min" or "1 h 25 min".
    static func short(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
}

/// The night as one strip, bed to wake: the deeper the sleep, the brighter the strip.
private struct NightRibbon: View {
    let course: [NightHeadline.Span]

    var body: some View {
        Canvas { context, size in
            let total = course.reduce(0) { $0 + $1.seconds }
            guard total > 0 else { return }
            let gap = 1.5
            var x = 0.0
            for span in course {
                let width = span.seconds / total * size.width
                let rect = CGRect(x: x, y: 0, width: max(1, width - gap), height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: 1.5),
                             with: .color(Color(hex: "#DFEAFF").opacity(Self.brightness(span.stage))))
                x += width
            }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }

    private static func brightness(_ stage: SleepStage) -> Double {
        switch stage {
        case .awake: return 0.16
        case .light: return 0.36
        case .rem: return 0.62
        case .deep: return 1
        }
    }
}
