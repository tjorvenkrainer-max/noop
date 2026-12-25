import SwiftUI
import StrandDesign

/// The first card on Today: how the night went, against the wearer's goal and averages, and one short tip.
struct MorningCard: View {
    let summary: MorningSummary
    /// The strap's name for the source line ("WHOOP").
    let strapName: String

    var body: some View {
        VStack(alignment: .leading, spacing: NoopMetrics.space3) {
            Text("YOUR MORNING").font(StrandFont.overline).tracking(1.6)
                .foregroundStyle(StrandPalette.textSecondary)
            row(String(localized: "Sleep"), summary.sleepMin, value: { Self.duration($0) },
                compare: { r in
                    let gap = Int(r.value.rounded()) - summary.goalMin
                    let goal = Self.duration(Double(summary.goalMin))
                    return gap >= 0 ? String(localized: "Goal \(goal) reached")
                        : String(localized: "\(Self.duration(Double(-gap))) below your \(goal) goal")
                })
            row(String(localized: "Recovery (Charge)"), summary.recovery, value: { "\(Int($0.rounded())) %" },
                compare: { average($0, unit: "%") })
            row("HRV", summary.hrv, value: { "\(Int($0.rounded())) ms" },
                compare: { average($0, unit: "ms") }, method: { $0.fromWatch ? "SDNN" : "RMSSD" })
            row(String(localized: "Resting HR"), summary.restingHr, value: { "\(Int($0.rounded())) bpm" },
                compare: { average($0, unit: "bpm") })
            Text(tipText)
                .font(StrandFont.subhead)
                .foregroundStyle(StrandPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ label: String, _ reading: MorningSummary.Reading?, value: (Double) -> String,
                     compare: (MorningSummary.Reading) -> String,
                     method: ((MorningSummary.Reading) -> String)? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: NoopMetrics.space2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(StrandFont.subhead).foregroundStyle(StrandPalette.textSecondary)
                if let reading {
                    let source = reading.fromWatch ? "Apple Watch" : strapName
                    Text(verbatim: method.map { "\(source) · \($0(reading))" } ?? source)
                        .font(StrandFont.footnote).foregroundStyle(StrandPalette.textTertiary)
                }
            }
            Spacer(minLength: NoopMetrics.space2)
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: reading.map { value($0.value) } ?? String(localized: "No data"))
                    .font(StrandFont.number(17))
                    .foregroundStyle(reading == nil ? StrandPalette.textTertiary : StrandPalette.textPrimary)
                if let reading {
                    Text(verbatim: compare(reading))
                        .font(StrandFont.footnote).foregroundStyle(StrandPalette.textTertiary)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func average(_ r: MorningSummary.Reading, unit: String) -> String {
        guard let mean = r.average else { return String(localized: "Average needs \(MorningSummary.minNights) nights") }
        let text = "\(Int(mean.rounded())) \(unit)"
        return String(localized: "Your average: \(text)")
    }

    private var tipText: String {
        switch summary.tip {
        case .noData:    return String(localized: "No data from last night yet. Sync your strap or the Watch shortcut.")
        case .recover:   return String(localized: "Your body is still working. Keep today easy and go to bed early.")
        case .sleepMore: return String(localized: "The night was short. Try to get to bed earlier tonight.")
        case .steady:    return String(localized: "A normal day. Train as you feel.")
        case .ready:     return String(localized: "Well recovered. A good day for a harder session.")
        }
    }

    static func duration(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        return "\(m / 60) h \(m % 60) min"
    }
}
