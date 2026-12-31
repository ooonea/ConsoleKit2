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
        XCTAssertNil(EveningReminder.refreshedSteps(motion: nil, health: 0, previous: nil))
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: nil, health: 0, previous: 8_200), 8_200)
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: nil, health: nil, previous: 8_200), 8_200)
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: 3_000, health: 0, previous: 1_000), 3_000)
        XCTAssertEqual(EveningReminder.refreshedSteps(motion: 9_100, health: 4_000, previous: 8_200), 9_100)
    }

    func testSchedulingWaitsUntilTodaysStepsAreKnown() {
        XCTAssertFalse(EveningReminder.canSchedule(accessReady: false, stepsKnown: false))
        XCTAssertFalse(EveningReminder.canSchedule(accessReady: true, stepsKnown: false))
        XCTAssertFalse(EveningReminder.canSchedule(accessReady: false, stepsKnown: true))
        XCTAssertTrue(EveningReminder.canSchedule(accessReady: true, stepsKnown: true))
    }

    func testNotificationPromptWaitsUntilAccessAndTodaysStepsAreReady() {
        XCTAssertFalse(EveningReminder.shouldAskForNotifications(introFinished: false, accessReady: true, stepsKnown: true))
        XCTAssertFalse(EveningReminder.shouldAskForNotifications(introFinished: true, accessReady: false, stepsKnown: false))
        XCTAssertFalse(EveningReminder.shouldAskForNotifications(introFinished: true, accessReady: true, stepsKnown: false))
        XCTAssertTrue(EveningReminder.shouldAskForNotifications(introFinished: true, accessReady: true, stepsKnown: true))
    }

    func testRewriteAfterSixKeepsTodaysPendingReminderWhileStepsAreMissing() {
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18, minute: 5))!
        let todayID = EveningReminder.identifier(for: evening, calendar: calendar)
        let planned = EveningReminder.plan(now: evening, steps: 4_000, goal: 10_000, calendar: calendar)
        XCTAssertFalse(planned.contains { $0.id == todayID })

        let kept = EveningReminder.identifiersToKeep(now: evening, steps: 4_000, goal: 10_000, pending: [todayID], calendar: calendar)
        XCTAssertTrue(kept.contains(todayID))
        XCTAssertTrue(Set(planned.map(\.id)).isSubset(of: kept))

        let reached = EveningReminder.identifiersToKeep(now: evening, steps: 10_000, goal: 10_000, pending: [todayID], calendar: calendar)
        XCTAssertFalse(reached.contains(todayID))

        let alreadyFired = EveningReminder.identifiersToKeep(now: evening, steps: 4_000, goal: 10_000, pending: [], calendar: calendar)
        XCTAssertFalse(alreadyFired.contains(todayID))
    }

    func testAFullScheduleKeepsLaterEveningsAfterATodayUpdate() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 17, minute: 40))!
        let planned = EveningReminder.plan(now: now, steps: 10_000, goal: 10_000, calendar: calendar)
        XCTAssertEqual(planned.count, EveningReminder.horizonDays - 1)
        XCTAssertEqual(calendar.component(.day, from: planned.last!.fire), 13)
    }

    func testOlderReminderUpdateIsNotCurrent() {
        let first = ReminderClock.shared.next()
        let second = ReminderClock.shared.next()
        XCTAssertFalse(ReminderClock.shared.isCurrent(first))
        XCTAssertTrue(ReminderClock.shared.isCurrent(second))
    }

    func testCompletionFlagAllowsOnlyOneFinish() {
        var finishes = 0
        var finished = false
        func finish() {
            guard !finished else { return }
            finished = true
            finishes += 1
        }
        finish()
        finish()
        XCTAssertEqual(finishes, 1)
    }

    func testAfterSixTheNextReminderIsTomorrow() {
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18, minute: 0))!
        let planned = EveningReminder.plan(now: evening, steps: 4_000, goal: 10_000, calendar: calendar)
        XCTAssertEqual(calendar.component(.day, from: planned[0].fire), 1)
        XCTAssertEqual(planned.count, EveningReminder.horizonDays - 1)
    }
}
