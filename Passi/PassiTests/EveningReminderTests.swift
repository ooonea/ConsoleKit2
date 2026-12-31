import XCTest
@testable import Passi

final class EveningReminderTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome")!
        return calendar
    }()

    func testRemainingStepsStopAtZero() {
        XCTAssertEqual(EveningReminder.remaining(steps: 6_400, goal: 10_000), 3_600)
        XCTAssertEqual(EveningReminder.remaining(steps: 10_000, goal: 10_000), 0)
        XCTAssertEqual(EveningReminder.remaining(steps: 12_000, goal: 10_000), 0)
        XCTAssertTrue(EveningReminder.shouldSend(steps: 6_400, goal: 10_000))
        XCTAssertFalse(EveningReminder.shouldSend(steps: 10_000, goal: 10_000))
    }

    func testReminderFiresTodayBeforeSixIfTheGoalIsOpen() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 17, minute: 10))!
        let fire = EveningReminder.nextFire(after: now, steps: 4_000, goal: 10_000, calendar: calendar)
        XCTAssertEqual(calendar.component(.day, from: fire!), 31)
        XCTAssertEqual(calendar.component(.hour, from: fire!), 18)
    }

    func testReminderMovesToTomorrowAfterSixOrWhenTheGoalIsDone() {
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18, minute: 0))!
        let after = EveningReminder.nextFire(after: evening, steps: 4_000, goal: 10_000, calendar: calendar)
        XCTAssertEqual(calendar.component(.day, from: after!), 1)
        XCTAssertEqual(calendar.component(.month, from: after!), 1)

        let afternoon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 15))!
        let done = EveningReminder.nextFire(after: afternoon, steps: 10_200, goal: 10_000, calendar: calendar)
        XCTAssertEqual(calendar.component(.day, from: done!), 1)
    }
}
