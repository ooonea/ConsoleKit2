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
        var record = AchievementRecord()
        record.creditedByDay[GoalStore.dayStamp(for: today, calendar: calendar)] = 2_000
        for offset in 1...3 {
            record.creditedByDay[GoalStore.dayStamp(for: day(-offset, from: today), calendar: calendar)] = 10_500
        }
        XCTAssertEqual(AchievementEngine.currentStreak(record: record, today: today, goal: 10_000, calendar: calendar), 3)

        record.creditedByDay[GoalStore.dayStamp(for: today, calendar: calendar)] = 10_000
        XCTAssertEqual(AchievementEngine.currentStreak(record: record, today: today, goal: 10_000, calendar: calendar), 4)
    }

    func testSevenDayStreakEndingYesterdayUnlocks() {
        var record = AchievementRecord()
        record.creditedByDay[GoalStore.dayStamp(for: day(-7, from: today), calendar: calendar)] = 10_500
        let week = (1...6).map { DaySteps(date: day(-$0, from: today), steps: 10_500) }
        let fresh = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 100, week: week, goal: 10_000, calendar: calendar)
        XCTAssertTrue(fresh.contains(.streak7))
    }

    func testTotalIsNotRecountedAcrossMonthAndYearChanges() {
        var record = AchievementRecord()
        let start = calendar.date(from: DateComponents(year: 2026, month: 9, day: 20, hour: 10))!
        let dayCount = 130
        for current in 0..<dayCount {
            let now = day(current, from: start)
            let week = (0..<min(7, current + 1)).map { DaySteps(date: day(-$0, from: now), steps: 100) }
            _ = AchievementEngine.evaluate(record: &record, today: now, todaySteps: 100, week: week, goal: 10_000, calendar: calendar)
        }
        XCTAssertEqual(record.totalSteps, dayCount * 100)
        XCTAssertEqual(record.creditedByDay.count, AchievementEngine.creditedDayLimit)
    }

    func testEveryTranslationKeepsItsPlaceholders() throws {
        let pattern = try NSRegularExpression(pattern: "%(?:\\d+\\$)?(?:@|lld)")
        func placeholders(_ text: String) -> [String] {
            pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { Range($0.range, in: text).map { String(text[$0]) } }.sorted()
        }
        for language in Bundle.main.localizations where language != "Base" {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), language)
            // Xcode also creates an empty pt.lproj next to pt-BR.lproj; with no strings, iOS falls back.
            guard FileManager.default.fileExists(atPath: path + "/Localizable.strings") else { continue }
            let bundle = try XCTUnwrap(Bundle(path: path))
            for key in ["ofGoal", "remaining", "stepsAccessibility", "unlockedCount", "reminderBody", "badgeNotice"] {
                let english = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
                let translated = bundle.localizedString(forKey: key, value: "missing", table: nil)
                XCTAssertNotEqual(translated, "missing", "\(language) \(key)")
                XCTAssertEqual(placeholders(translated), placeholders(english), "\(language) \(key)")
            }
        }
    }

    func testWidgetSnapshotShowsZeroAfterMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome")!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23))!
        let snapshot = WidgetSnapshot(day: calendar.startOfDay(for: evening), steps: 4_200, goal: 10_000, updated: evening)
        XCTAssertEqual(snapshot.steps(at: evening, calendar: calendar), 4_200)
        XCTAssertEqual(snapshot.steps(at: evening.addingTimeInterval(3_600), calendar: calendar), 0)
    }

    func testUnlockedAchievementsStayUnlocked() {
        var record = AchievementRecord()
        _ = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 6_000, week: [], goal: 10_000, calendar: calendar)
        let fresh = AchievementEngine.evaluate(record: &record, today: today, todaySteps: 10, week: [], goal: 10_000, calendar: calendar)
        XCTAssertTrue(fresh.isEmpty)
        XCTAssertTrue(record.isUnlocked(.fiveThousand))
    }
}
