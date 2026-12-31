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

    func testLaterEveningsStayScheduledWhenTheAppCannotRefresh() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 17, minute: 10))!
        let planned = EveningReminder.plan(now: now, steps: 4_000, goal: 10_000, calendar: calendar)

        XCTAssertEqual(planned.count, EveningReminder.horizonDays)
        XCTAssertEqual(planned.first?.remaining, 6_000)
        XCTAssertEqual(calendar.component(.day, from: planned[0].fire), 31)
        XCTAssertEqual(calendar.component(.hour, from: planned[0].fire), 18)
        XCTAssertNil(planned[1].remaining)
        XCTAssertEqual(calendar.component(.day, from: planned[1].fire), 1)
        XCTAssertEqual(calendar.component(.month, from: planned[1].fire), 1)
        XCTAssertEqual(Set(planned.map(\.id)).count, planned.count)
    }

    func testReachingTheGoalBeforeSixCancelsTodayAndKeepsLaterDays() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 17, minute: 59))!
        let planned = EveningReminder.plan(now: now, steps: 10_000, goal: 10_000, calendar: calendar)

        XCTAssertEqual(planned.count, EveningReminder.horizonDays - 1)
        XCTAssertFalse(planned.contains { calendar.component(.day, from: $0.fire) == 31 && calendar.component(.month, from: $0.fire) == 12 })
        XCTAssertEqual(calendar.component(.day, from: planned[0].fire), 1)
        XCTAssertNil(planned[0].remaining)
    }

    func testLiveUpdateAroundSixLeavesTodaysReminderAlone() {
        let before = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 17, minute: 59))!
        XCTAssertEqual(EveningReminder.todayChange(now: before, steps: 4_000, goal: 10_000, calendar: calendar), .replace(remaining: 6_000))
        XCTAssertEqual(EveningReminder.todayChange(now: before, steps: 10_000, goal: 10_000, calendar: calendar), .cancel)

        let atSix = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18, minute: 0))!
        XCTAssertEqual(EveningReminder.todayChange(now: atSix, steps: 4_000, goal: 10_000, calendar: calendar), .leave)
        XCTAssertEqual(EveningReminder.todayChange(now: atSix, steps: 10_000, goal: 10_000, calendar: calendar), .leave)
    }

    func testFailedReadsDoNotBecomeZeroSteps() {
        XCTAssertNil(EveningReminder.refreshedSteps(motion: nil, health: nil, previous: nil))
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: nil, health: nil, previous: 8_200), 8_200)
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: 3_000, health: nil, previous: 8_200), 8_200)
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: 9_100, health: 4_000, previous: 8_200), 9_100)
    }

    func testOlderReminderUpdateIsNotCurrent() async {
        let first = await ReminderGate.shared.nextGeneration()
        let second = await ReminderGate.shared.nextGeneration()
        let firstIsCurrent = await ReminderGate.shared.isCurrent(first)
        let secondIsCurrent = await ReminderGate.shared.isCurrent(second)
        XCTAssertFalse(firstIsCurrent)
        XCTAssertTrue(secondIsCurrent)
    }

    func testAfterSixTheNextReminderIsTomorrow() {
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18, minute: 0))!
        let planned = EveningReminder.plan(now: evening, steps: 4_000, goal: 10_000, calendar: calendar)
        XCTAssertEqual(calendar.component(.day, from: planned[0].fire), 1)
        XCTAssertEqual(planned.count, EveningReminder.horizonDays - 1)
    }
}
