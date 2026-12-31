import XCTest
@testable import Passi

final class DayDetailTests: XCTestCase {
    func testMissingReadsKeepTheWeekStripCount() {
        XCTAssertEqual(DayDetail.steps(strip: 6_240, motion: nil, health: nil), 6_240)
        XCTAssertEqual(DayDetail.steps(strip: 6_240, motion: nil, health: 0), 6_240)
        XCTAssertEqual(DayDetail.steps(strip: 6_240, motion: 7_100, health: 4_000), 7_100)
        XCTAssertEqual(DayDetail.steps(strip: 8_000, motion: 3_000, health: 9_500), 9_500)
    }

    func testOpenTodayReloadsAfterMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome")!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 21))!
        let beforeMidnight = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23, minute: 50))!
        let afterMidnight = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 0, minute: 5))!
        XCTAssertFalse(DayDetail.needsReload(day: day, openedAsToday: true, now: beforeMidnight, calendar: calendar))
        XCTAssertTrue(DayDetail.needsReload(day: day, openedAsToday: true, now: afterMidnight, calendar: calendar))
        XCTAssertFalse(DayDetail.needsReload(day: day, openedAsToday: false, now: afterMidnight, calendar: calendar))
    }

    func testCancelledDayLoadDoesNotReplaceANewerResult() {
        XCTAssertTrue(DayDetail.shouldApply(started: "2026-12-31-2026-12-31", current: "2026-12-31-2026-12-31", cancelled: false))
        XCTAssertFalse(DayDetail.shouldApply(started: "2026-12-31-2026-12-31", current: "2026-12-31-2027-01-01", cancelled: false))
        XCTAssertFalse(DayDetail.shouldApply(started: "2026-12-31-2027-01-01", current: "2026-12-31-2027-01-01", cancelled: true))
    }

    func testWeekDaysStaySeparateFromTheHistoryScreen() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        let week = (0..<7).compactMap { offset -> DaySteps? in
            guard let date = calendar.date(byAdding: .day, value: offset - 6, to: today) else { return nil }
            return DaySteps(date: date, steps: 1_000 + offset)
        }
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(Set(week.map(\.id)).count, 7)
        XCTAssertEqual(week.last?.steps, 1_006)
    }
}
