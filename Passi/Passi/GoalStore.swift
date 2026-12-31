import Foundation

enum GoalStore {
    static let key = "passi.dailyGoal"
    static let celebratedDayKey = "passi.celebratedDay"
    static let goalNoticeDayKey = "stride.goalNoticeDay"

    static func load(defaults: UserDefaults = .standard) -> Int {
        let stored = defaults.object(forKey: key) as? Int
        return Formatting.clampGoal(stored ?? Formatting.defaultGoal)
    }

    static func save(_ goal: Int, defaults: UserDefaults = .standard) {
        defaults.set(Formatting.clampGoal(goal), forKey: key)
    }

    /// Zero-padded, so stamps sort chronologically.
    static func dayStamp(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func shouldCelebrate(steps: Int, goal: Int, now: Date = Date(), defaults: UserDefaults = .standard, calendar: Calendar = .current) -> Bool {
        guard steps >= goal, goal > 0 else { return false }
        let stamp = dayStamp(for: now, calendar: calendar)
        return defaults.string(forKey: celebratedDayKey) != stamp
    }

    static func markCelebrated(now: Date = Date(), defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        defaults.set(dayStamp(for: now, calendar: calendar), forKey: celebratedDayKey)
    }

    static func shouldAnnounceGoal(steps: Int, goal: Int, now: Date = Date(), defaults: UserDefaults = .standard, calendar: Calendar = .current) -> Bool {
        guard steps >= goal, goal > 0 else { return false }
        return defaults.string(forKey: goalNoticeDayKey) != dayStamp(for: now, calendar: calendar)
    }

    static func markGoalAnnounced(now: Date = Date(), defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        defaults.set(dayStamp(for: now, calendar: calendar), forKey: goalNoticeDayKey)
    }

    static func clearGoalAnnounced(now: Date = Date(), defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        guard defaults.string(forKey: goalNoticeDayKey) == dayStamp(for: now, calendar: calendar) else { return }
        defaults.removeObject(forKey: goalNoticeDayKey)
    }
}
