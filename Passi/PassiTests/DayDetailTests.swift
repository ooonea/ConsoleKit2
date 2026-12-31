import XCTest
@testable import Passi

final class DayDetailTests: XCTestCase {
    func testMissingReadsKeepTheWeekStripCount() {
        XCTAssertEqual(DayDetail.steps(strip: 6_240, motion: nil, health: nil), 6_240)
        XCTAssertEqual(DayDetail.steps(strip: 6_240, motion: nil, health: 0), 6_240)
        XCTAssertEqual(DayDetail.steps(strip: 6_240, motion: 7_100, health: 4_000), 7_100)
        XCTAssertEqual(DayDetail.steps(strip: 8_000, motion: 3_000, health: 9_500), 9_500)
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
