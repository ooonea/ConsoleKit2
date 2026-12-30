import Foundation

struct DaySteps: Identifiable, Equatable {
    let date: Date
    let steps: Int

    var id: Date { date }
}
