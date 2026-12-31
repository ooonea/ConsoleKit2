import Foundation
import WidgetKit

/// The small summary the widget reads from the shared app group.
struct WidgetSnapshot: Codable, Equatable {
    var day: Date
    var steps: Int
    var goal: Int
    var updated: Date

    static let appGroup = "group.app.passi.counter"
    static let key = "stride.widgetSnapshot"

    static func load(from defaults: UserDefaults?) -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Steps shown for `now`: zero once the saved day is over, so the widget never shows yesterday as today.
    func steps(at now: Date, calendar: Calendar = .autoupdatingCurrent) -> Int {
        calendar.isDate(day, inSameDayAs: now) ? steps : 0
    }
}

enum WidgetSnapshotWriter {
    static func write(steps: Int, goal: Int, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        guard let defaults = UserDefaults(suiteName: WidgetSnapshot.appGroup) else { return }
        let snapshot = WidgetSnapshot(day: calendar.startOfDay(for: now), steps: steps, goal: goal, updated: now)
        if let previous = WidgetSnapshot.load(from: defaults), previous.steps == snapshot.steps, previous.goal == snapshot.goal, previous.day == snapshot.day {
            return
        }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: WidgetSnapshot.key)
        WidgetCenter.shared.reloadTimelines(ofKind: "StrideSteps")
    }
}
