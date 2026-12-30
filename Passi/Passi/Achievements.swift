import Foundation

enum AchievementID: String, CaseIterable, Codable, Sendable {
    case firstSteps
    case fiveThousand
    case tenThousand
    case twentyThousand
    case streak3
    case streak7
    case fiftyKWeek
    case hundredKTotal

    var symbol: String {
        switch self {
        case .firstSteps: "figure.walk"
        case .fiveThousand: "shoeprints.fill"
        case .tenThousand: "flag.checkered"
        case .twentyThousand: "mountain.2.fill"
        case .streak3: "flame.fill"
        case .streak7: "calendar"
        case .fiftyKWeek: "chart.bar.fill"
        case .hundredKTotal: "trophy.fill"
        }
    }
}

struct AchievementRecord: Codable, Equatable, Sendable {
    /// Running total of steps observed by Passi, counted once per day.
    var totalSteps = 0
    /// Steps already credited to `totalSteps` for each observed day.
    var creditedByDay: [String: Int] = [:]
    var unlocked: [String: Date] = [:]

    func isUnlocked(_ id: AchievementID) -> Bool {
        unlocked[id.rawValue] != nil
    }

    func steps(on day: Date, calendar: Calendar) -> Int {
        creditedByDay[GoalStore.dayStamp(for: day, calendar: calendar)] ?? 0
    }
}

enum AchievementEngine {
    /// Days of history kept for crediting and streaks. The pedometer itself keeps about seven.
    static let creditedDayLimit = 14

    /// Credits new steps and unlocks every achievement the current data satisfies.
    /// Returns the achievements unlocked by this update.
    static func evaluate(
        record: inout AchievementRecord,
        today: Date,
        todaySteps: Int,
        week: [DaySteps],
        goal: Int,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [AchievementID] {
        credit(record: &record, today: today, todaySteps: todaySteps, week: week, calendar: calendar)

        let lastSevenDays = (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today)
        }.map { record.steps(on: $0, calendar: calendar) }
        let bestDay = lastSevenDays.max() ?? 0

        var satisfied: Set<AchievementID> = []
        if bestDay >= 1 { satisfied.insert(.firstSteps) }
        if bestDay >= 5_000 { satisfied.insert(.fiveThousand) }
        if bestDay >= 10_000 { satisfied.insert(.tenThousand) }
        if bestDay >= 20_000 { satisfied.insert(.twentyThousand) }
        if lastSevenDays.reduce(0, +) >= 50_000 { satisfied.insert(.fiftyKWeek) }
        if record.totalSteps >= 100_000 { satisfied.insert(.hundredKTotal) }

        let streak = currentStreak(record: record, today: today, goal: goal, calendar: calendar)
        if streak >= 3 { satisfied.insert(.streak3) }
        if streak >= 7 { satisfied.insert(.streak7) }

        let fresh = AchievementID.allCases.filter { satisfied.contains($0) && !record.isUnlocked($0) }
        for id in fresh {
            record.unlocked[id.rawValue] = today
        }
        return fresh
    }

    /// Consecutive days at goal. A today still in progress does not break the streak.
    static func currentStreak(record: AchievementRecord, today: Date, goal: Int, calendar: Calendar) -> Int {
        guard goal > 0 else { return 0 }
        var streak = 0
        var day = today
        if record.steps(on: day, calendar: calendar) < goal {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        while record.steps(on: day, calendar: calendar) >= goal {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    private static func credit(record: inout AchievementRecord, today: Date, todaySteps: Int, week: [DaySteps], calendar: Calendar) {
        var observed = week.map { (calendar.startOfDay(for: $0.date), $0.steps) }
        observed.append((calendar.startOfDay(for: today), todaySteps))
        for (day, steps) in observed {
            let key = GoalStore.dayStamp(for: day, calendar: calendar)
            let already = record.creditedByDay[key] ?? 0
            if steps > already {
                record.totalSteps += steps - already
                record.creditedByDay[key] = steps
            }
        }
        if record.creditedByDay.count > creditedDayLimit {
            let keep = record.creditedByDay.keys.sorted().suffix(creditedDayLimit)
            record.creditedByDay = record.creditedByDay.filter { keep.contains($0.key) }
        }
    }
}

enum AchievementStore {
    static let key = "passi.achievements"

    static func load(defaults: UserDefaults = .standard) -> AchievementRecord {
        guard let data = defaults.data(forKey: key),
              let record = try? JSONDecoder().decode(AchievementRecord.self, from: data) else {
            return AchievementRecord()
        }
        return record
    }

    static func save(_ record: AchievementRecord, defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(record) else { return }
        defaults.set(data, forKey: key)
    }
}
