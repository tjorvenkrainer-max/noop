import Foundation

/// The Effort that suits a day, from that morning's Charge. The same bands the coupled view and the
/// target notification use, put on the stored 0–100 scale so a ring can mark them.
enum EffortTarget {
    /// Nil without a Charge for the day: no target is guessed.
    static func band(recovery: Double?) -> ClosedRange<Double>? {
        guard let band = CoupledView.optimalStrainRange(recovery: recovery) else { return nil }
        return Double(band.lowerBound) / UnitFormatter.effortScaleFactor
            ... Double(band.upperBound) / UnitFormatter.effortScaleFactor
    }

    /// The band's ends as whole numbers on the wearer's own Effort scale.
    static func ends(_ band: ClosedRange<Double>, scale: EffortScale) -> (low: Int, high: Int) {
        (Int(UnitFormatter.effortValue(band.lowerBound, scale: scale).rounded()),
         Int(UnitFormatter.effortValue(band.upperBound, scale: scale).rounded()))
    }
}
