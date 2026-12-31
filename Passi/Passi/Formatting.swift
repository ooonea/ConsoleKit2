import Foundation

enum Formatting {
    static let minimumGoal = 1_000
    static let maximumGoal = 50_000
    static let defaultGoal = 10_000
    static let goalStep = 500

    static func clampGoal(_ value: Int) -> Int {
        min(maximumGoal, max(minimumGoal, value))
    }

    static func progress(steps: Int, goal: Int) -> Double {
        guard goal > 0 else { return 0 }
        return min(1, max(0, Double(steps) / Double(goal)))
    }

    static func steps(_ value: Int, locale: Locale = .current) -> String {
        value.formatted(.number.grouping(.automatic).locale(locale))
    }

    static func distance(meters: Double?, locale: Locale = .current) -> String {
        guard let meters, meters > 0 else { return "—" }
        let kilometers = meters / 1_000
        if kilometers < 10 {
            return kilometers.formatted(.number.precision(.fractionLength(1)).locale(locale)) + " km"
        }
        return kilometers.formatted(.number.precision(.fractionLength(0)).locale(locale)) + " km"
    }

    static func floors(_ value: Int?) -> String {
        guard let value else { return "—" }
        return "\(value)"
    }

    static func weekdayLetter(for date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEEEE")
        return formatter.string(from: date).uppercased(with: locale)
    }

    static func dayTitle(for date: Date, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        return formatter.string(from: date)
    }

    /// Short home date: locale abbreviated weekday and month, with that locale's own order and punctuation.
    static func homeDayTitle(for date: Date, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEE d MMM")
        return formatter.string(from: date)
    }
}
