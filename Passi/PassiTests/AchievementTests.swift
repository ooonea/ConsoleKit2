import XCTest
@testable import Passi

final class AchievementTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome")!
        return calendar
    }()

    private func day(_ offset: Int, from today: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: today)!
    }

    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 10))!
    }

    func testDailyThresholdsUnlockFromBestDay() {
        var record = AchievementRecord()
        let week = [DaySteps(date: day(-1, from: today), steps: 10_400)]
        let fresh = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 120, week: week, goal: 10_000, calendar: calendar)
        XCTAssertEqual(fresh, [.firstSteps, .fiveThousand, .tenThousand])
        XCTAssertFalse(record.isUnlocked(.twentyThousand))
    }

    func testStepsAreCreditedOncePerDay() {
        var record = AchievementRecord()
        _ = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 1_000, week: [], goal: 10_000, calendar: calendar)
        _ = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 1_500, week: [], goal: 10_000, calendar: calendar)
        _ = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 1_500, week: [], goal: 10_000, calendar: calendar)
        XCTAssertEqual(record.totalSteps, 1_500)

        let tomorrow = day(1, from: today)
        _ = AchievementEngine.evaluate(record: &record, today: tomorrow, todaySteps: 300, week: [DaySteps(date: today, steps: 1_500)], goal: 10_000, calendar: calendar)
        XCTAssertEqual(record.totalSteps, 1_800)
    }

    func testStreakCountsBackwardsAndTodayInProgressDoesNotBreakIt() {
        let start = calendar.startOfDay(for: today)
        var days: [Date: Int] = [start: 2_000]
        for offset in 1...3 {
            days[day(-offset, from: start)] = 10_500
        }
        XCTAssertEqual(AchievementEngine.currentStreak(days: days, today: start, goal: 10_000, calendar: calendar), 3)

        days[start] = 10_000
        XCTAssertEqual(AchievementEngine.currentStreak(days: days, today: start, goal: 10_000, calendar: calendar), 4)
    }

    func testUnlockedAchievementsStayUnlocked() {
        var record = AchievementRecord()
        _ = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 6_000, week: [], goal: 10_000, calendar: calendar)
        let fresh = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 10, week: [], goal: 10_000, calendar: calendar)
        XCTAssertTrue(fresh.isEmpty)
        XCTAssertTrue(record.isUnlocked(.fiveThousand))
    }
}
