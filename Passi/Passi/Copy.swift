import Foundation

/// Interface text. English is the source language; translations live in `Localizable.xcstrings`.
/// Strings with values use `%@` for text and `%lld` for whole numbers, filled in with `String(format:)`.
enum Copy {
    private static func fill(_ format: String, _ arguments: CVarArg...) -> String {
        String(format: format, locale: .current, arguments: arguments)
    }

    static var steps: String { String(localized: "steps", defaultValue: "steps") }
    static var stepsToday: String { String(localized: "stepsToday", defaultValue: "steps today") }
    static func ofGoal(_ goal: String) -> String {
        fill(String(localized: "ofGoal", defaultValue: "of %@"), goal)
    }
    static var distance: String { String(localized: "distance", defaultValue: "distance") }
    static var floors: String { String(localized: "floors", defaultValue: "floors") }
    static var week: String { String(localized: "week", defaultValue: "week") }
    static var goalTitle: String { String(localized: "goalTitle", defaultValue: "Goal") }
    static var goalHint: String { String(localized: "goalHint", defaultValue: "Tap to change") }
    static var accentTitle: String { String(localized: "accentTitle", defaultValue: "Color") }
    static var accentHint: String { String(localized: "accentHint", defaultValue: "Tap to choose a color") }
    static var accentTerracotta: String { String(localized: "accent.terracotta", defaultValue: "Terracotta") }
    static var accentForest: String { String(localized: "accent.forest", defaultValue: "Forest") }
    static var accentOcean: String { String(localized: "accent.ocean", defaultValue: "Ocean") }
    static var accentPlum: String { String(localized: "accent.plum", defaultValue: "Plum") }
    static var accentAmber: String { String(localized: "accent.amber", defaultValue: "Amber") }
    static var accentSlate: String { String(localized: "accent.slate", defaultValue: "Slate") }
    static var appearanceTitle: String { String(localized: "appearanceTitle", defaultValue: "Appearance") }
    static var appearanceHint: String { String(localized: "appearanceHint", defaultValue: "Tap to change the appearance") }
    static var appearanceLight: String { String(localized: "appearance.light", defaultValue: "Light") }
    static var appearanceOLED: String { String(localized: "appearance.oled", defaultValue: "OLED") }
    static var appearanceAuto: String { String(localized: "appearance.auto", defaultValue: "Auto") }
    static var save: String { String(localized: "save", defaultValue: "Save") }
    static var cancel: String { String(localized: "cancel", defaultValue: "Cancel") }
    static var done: String { String(localized: "done", defaultValue: "Done") }
    static var introTitle: String { String(localized: "introTitle", defaultValue: "Every day,\na goal.") }
    static var introBody: String { String(localized: "introBody", defaultValue: "Choose how many steps you want to walk.") }
    static var introContinue: String { String(localized: "introContinue", defaultValue: "Continue") }
    static func reminderBody(_ steps: String) -> String {
        fill(String(localized: "reminderBody", defaultValue: "🚶 %@ steps left to reach your goal."), steps)
    }
    static var reminderSoon: String {
        String(localized: "reminderSoon", defaultValue: "🚶 Open Stride to see how many steps are left.")
    }
    static var goalNotice: String {
        String(localized: "goalNotice", defaultValue: "🎉 Daily goal reached.")
    }
    static func badgeNotice(_ name: String) -> String {
        fill(String(localized: "badgeNotice", defaultValue: "🏅 New badge: %@"), name)
    }
    static var allowTitle: String { String(localized: "allowTitle", defaultValue: "Your steps,\nat a glance.") }
    static var allowBody: String {
        String(localized: "allowBody", defaultValue: "Stride counts your steps with the iPhone motion sensor and, if you allow it, with Health, so steps from Apple Watch count too. Your data stays on your devices.")
    }
    static var allowAction: String { String(localized: "allowAction", defaultValue: "Allow access") }
    static var deniedTitle: String { String(localized: "deniedTitle", defaultValue: "Access is off") }
    static var deniedBody: String {
        String(localized: "deniedBody", defaultValue: "Without access to Motion or Health, Stride cannot count your steps. You can turn access back on in Settings.")
    }
    static var openSettings: String { String(localized: "openSettings", defaultValue: "Open Settings") }
    static var unavailableTitle: String { String(localized: "unavailableTitle", defaultValue: "Sensor unavailable") }
    static var unavailableBody: String {
        String(localized: "unavailableBody", defaultValue: "This device does not provide step data. Open Stride on an iPhone.")
    }
    static var retry: String { String(localized: "retry", defaultValue: "Try again") }
    static var goalReached: String { String(localized: "goalReached", defaultValue: "Goal reached") }
    static func remaining(_ steps: String) -> String {
        fill(String(localized: "remaining", defaultValue: "%@ to go"), steps)
    }
    static func stepsAccessibility(_ steps: String, _ goal: String) -> String {
        fill(String(localized: "stepsAccessibility", defaultValue: "%1$@ steps today, goal %2$@"), steps, goal)
    }
    static var achievements: String { String(localized: "achievements", defaultValue: "Achievements") }
    static func unlockedCount(_ unlocked: Int, _ total: Int) -> String {
        fill(String(localized: "unlockedCount", defaultValue: "%1$lld of %2$lld unlocked"), unlocked, total)
    }
    static var history: String { String(localized: "history", defaultValue: "History") }
    static var historyLast30: String { String(localized: "historyLast30", defaultValue: "Last 30 days") }
    static var historyTotal: String { String(localized: "historyTotal", defaultValue: "Total") }
    static var historyAverage: String { String(localized: "historyAverage", defaultValue: "Daily average") }
    static var historyBest: String { String(localized: "historyBest", defaultValue: "Best day") }
    static var historyGoalDays: String { String(localized: "historyGoalDays", defaultValue: "Days at goal") }
    static var historyMotionOnly: String {
        String(localized: "historyMotionOnly", defaultValue: "Without Health access, history older than 7 days is not available.")
    }
    static func achievementTitle(_ id: AchievementID) -> String {
        switch id {
        case .firstSteps: String(localized: "achievement.firstSteps.title", defaultValue: "First steps")
        case .fiveThousand: String(localized: "achievement.fiveThousand.title", defaultValue: "Good pace")
        case .tenThousand: String(localized: "achievement.tenThousand.title", defaultValue: "Ten thousand")
        case .twentyThousand: String(localized: "achievement.twentyThousand.title", defaultValue: "Twenty thousand")
        case .streak3: String(localized: "achievement.streak3.title", defaultValue: "Three in a row")
        case .streak7: String(localized: "achievement.streak7.title", defaultValue: "Full week")
        case .fiftyKWeek: String(localized: "achievement.fiftyKWeek.title", defaultValue: "Fifty thousand")
        case .hundredKTotal: String(localized: "achievement.hundredKTotal.title", defaultValue: "One hundred thousand")
        }
    }
    static func achievementDetail(_ id: AchievementID) -> String {
        switch id {
        case .firstSteps: String(localized: "achievement.firstSteps.detail", defaultValue: "Record the first steps of the day")
        case .fiveThousand: String(localized: "achievement.fiveThousand.detail", defaultValue: "Walk 5,000 steps in one day")
        case .tenThousand: String(localized: "achievement.tenThousand.detail", defaultValue: "Walk 10,000 steps in one day")
        case .twentyThousand: String(localized: "achievement.twentyThousand.detail", defaultValue: "Walk 20,000 steps in one day")
        case .streak3: String(localized: "achievement.streak3.detail", defaultValue: "Reach the goal 3 days in a row")
        case .streak7: String(localized: "achievement.streak7.detail", defaultValue: "Reach the goal 7 days in a row")
        case .fiftyKWeek: String(localized: "achievement.fiftyKWeek.detail", defaultValue: "Walk 50,000 steps in 7 days")
        case .hundredKTotal: String(localized: "achievement.hundredKTotal.detail", defaultValue: "Reach 100,000 steps since you started using Stride")
        }
    }
}
