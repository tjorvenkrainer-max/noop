import Foundation

/// The five journal questions behind the short journal. They are ordinary journal answers, stored under the
/// same question strings the full journal and the behaviour ranking use, so nothing is kept twice.
enum QuickJournal: String, CaseIterable, Identifiable {
    case caffeine = "Did you have caffeine late in the day?"
    case lateMeal = "Did you eat close to bedtime?"
    case screen = "Did you view a screen in bed?"
    case lateWorkout = "Did you exercise late in the day?"
    case sick = "Did you feel sick or ill?"

    var id: String { rawValue }
    var question: String { rawValue }

    var title: String {
        switch self {
        case .caffeine:    return String(localized: "Late caffeine")
        case .lateMeal:    return String(localized: "Late meal")
        case .screen:      return String(localized: "Phone in bed")
        case .lateWorkout: return String(localized: "Late workout")
        case .sick:        return String(localized: "Sick")
        }
    }

    var icon: String {
        switch self {
        case .caffeine:    return "cup.and.saucer.fill"
        case .lateMeal:    return "fork.knife"
        case .screen:      return "iphone"
        case .lateWorkout: return "figure.run"
        case .sick:        return "thermometer.medium"
        }
    }

    /// Answers describe the night that leads into a morning and are stored on that morning's day. From the
    /// afternoon on, what was done today belongs to tomorrow morning.
    static func daysAhead(now: Date = Date(), calendar: Calendar = .current) -> Int {
        calendar.component(.hour, from: now) >= 15 ? 1 : 0
    }

    /// Average Charge on days answered yes against days answered no.
    struct Effect: Equatable {
        var withDays: Int
        var withoutDays: Int
        /// Points of Charge on the yes days minus the no days. Nil until both sides have `minDays`.
        var difference: Int?
    }

    static let minDays = 5

    static func effect(answers: [String: Bool], charge: [String: Double]) -> Effect {
        func values(_ yes: Bool) -> [Double] { answers.filter { $0.value == yes }.compactMap { charge[$0.key] } }
        let with = values(true), without = values(false)
        guard with.count >= minDays, without.count >= minDays else {
            return Effect(withDays: with.count, withoutDays: without.count, difference: nil)
        }
        let difference = with.reduce(0, +) / Double(with.count) - without.reduce(0, +) / Double(without.count)
        return Effect(withDays: with.count, withoutDays: without.count, difference: Int(difference.rounded()))
    }
}
