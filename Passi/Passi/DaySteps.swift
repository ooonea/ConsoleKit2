import Foundation

struct DaySteps: Identifiable, Equatable {
    let date: Date
    let steps: Int

    var id: Date { date }
}

struct DayDetail: Equatable {
    let steps: Int
    let distanceMeters: Double?
    let floors: Int?

    /// A missing sensor read must not replace the count already shown in the week strip.
    static func steps(strip: Int, motion: Int?, health: Int?) -> Int {
        max(strip, motion ?? 0, health ?? 0)
    }
}
