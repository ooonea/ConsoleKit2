import XCTest
@testable import Passi

final class StrideNoticeTests: XCTestCase {
    func testEveningNoticeUsesTheLiveCountAndIgnoresASavedOne() {
        let savedRemaining = EveningReminder.remaining(steps: 4_000, goal: 10_000)
        XCTAssertEqual(savedRemaining, 6_000)

        let live = StrideNotice.liveSteps(motion: 11_068, health: nil)
        XCTAssertEqual(live, 11_068)
        XCTAssertEqual(StrideNotice.eveningShow(liveSteps: live, goal: 10_000), .hide)

        let stillMissing = StrideNotice.liveSteps(motion: 8_200, health: 7_900)
        XCTAssertEqual(StrideNotice.eveningShow(liveSteps: stillMissing, goal: 10_000), .remaining(1_800))
        XCTAssertNotEqual(StrideNotice.eveningShow(liveSteps: stillMissing, goal: 10_000), .remaining(savedRemaining))
    }

    func testFailedLiveReadDoesNotReuseASavedCount() {
        XCTAssertNil(StrideNotice.liveSteps(motion: nil, health: nil))
        XCTAssertNil(StrideNotice.liveSteps(motion: nil, health: 0))
        XCTAssertEqual(StrideNotice.eveningShow(liveSteps: nil, goal: 10_000), .withoutCount)
    }

    func testEveningNoticeFiresOnlyWhileStepsRemain() {
        XCTAssertEqual(StrideNotice.eveningShow(liveSteps: 9_999, goal: 10_000), .remaining(1))
        XCTAssertEqual(StrideNotice.eveningShow(liveSteps: 10_000, goal: 10_000), .hide)
        XCTAssertEqual(StrideNotice.eveningShow(liveSteps: 11_068, goal: 10_000), .hide)
        XCTAssertFalse(EveningReminder.shouldSend(steps: 11_068, goal: 10_000))
    }

    func testScheduledEveningBodyDoesNotKeepASavedCount() {
        let saved = Copy.reminderBody(Formatting.steps(6_000))
        XCTAssertTrue(StrideNotice.scheduledEveningBody(Copy.reminderSoon, savedCountBody: saved))
        XCTAssertFalse(StrideNotice.scheduledEveningBody(saved, savedCountBody: saved))
    }

    func testGoalNoticeUsesLiveStepsAndOnlyOnce() {
        XCTAssertFalse(StrideNotice.shouldAnnounceGoal(liveSteps: 9_500, goal: 10_000, alreadyAnnouncedToday: false))
        XCTAssertFalse(StrideNotice.shouldAnnounceGoal(liveSteps: nil, goal: 10_000, alreadyAnnouncedToday: false))
        XCTAssertTrue(StrideNotice.shouldAnnounceGoal(liveSteps: 10_000, goal: 10_000, alreadyAnnouncedToday: false))
        XCTAssertTrue(StrideNotice.shouldAnnounceGoal(liveSteps: 11_068, goal: 10_000, alreadyAnnouncedToday: false))
        XCTAssertFalse(StrideNotice.shouldAnnounceGoal(liveSteps: 11_068, goal: 10_000, alreadyAnnouncedToday: true))
    }

    func testGoalPresentationHidesWhenLiveStepsAreBelowTheGoal() {
        XCTAssertEqual(
            StrideNotice.presentation(kind: .goal, liveSteps: 8_000, goal: 10_000, alreadyAnnouncedGoal: false, badgeStillUnlocked: true),
            .hide
        )
        XCTAssertEqual(
            StrideNotice.presentation(kind: .goal, liveSteps: 10_000, goal: 10_000, alreadyAnnouncedGoal: true, badgeStillUnlocked: true),
            .show(Copy.goalNotice)
        )
        XCTAssertEqual(
            StrideNotice.presentation(kind: .goal, liveSteps: nil, goal: 10_000, alreadyAnnouncedGoal: true, badgeStillUnlocked: true),
            .keep
        )
    }

    func testBadgeNoticeAnnouncesOnlyAFreshUnlock() {
        XCTAssertEqual(StrideNotice.badgesToAnnounce(fresh: [.fiveThousand, .tenThousand], announced: ["fiveThousand"]), [.tenThousand])
        XCTAssertEqual(StrideNotice.badgesToAnnounce(fresh: [.firstSteps], announced: ["firstSteps"]), [])
        var record = AchievementRecord()
        record.unlocked[AchievementID.firstSteps.rawValue] = Date()
        record.unlocked[AchievementID.fiveThousand.rawValue] = Date()
        XCTAssertEqual(StrideNotice.badgesAwaitingNotice(record: record, announced: ["firstSteps"]), [.fiveThousand])
        XCTAssertEqual(StrideNotice.badgesAwaitingNotice(record: record, announced: ["firstSteps", "fiveThousand"]), [])
        XCTAssertEqual(
            StrideNotice.presentation(kind: .badge, liveSteps: 5_000, goal: 10_000, alreadyAnnouncedGoal: false, badgeStillUnlocked: true),
            .keep
        )
        XCTAssertEqual(
            StrideNotice.presentation(kind: .badge, liveSteps: 100, goal: 10_000, alreadyAnnouncedGoal: false, badgeStillUnlocked: false),
            .hide
        )
    }

    func testEveningPresentationReplacesAScheduledBodyWithTheLiveRemainder() {
        let shown = StrideNotice.presentation(kind: .evening, liveSteps: 8_932, goal: 10_000, alreadyAnnouncedGoal: false, badgeStillUnlocked: true)
        XCTAssertEqual(shown, .show(Copy.reminderBody(Formatting.steps(1_068))))
        XCTAssertEqual(
            StrideNotice.presentation(kind: .evening, liveSteps: 11_068, goal: 10_000, alreadyAnnouncedGoal: true, badgeStillUnlocked: true),
            .hide
        )
    }

    func testNoticeTextKeepsTheEmojiAndTheBadgeName() {
        XCTAssertTrue(Copy.reminderBody(Formatting.steps(12)).contains("🚶"))
        XCTAssertTrue(Copy.reminderSoon.contains("🚶"))
        XCTAssertTrue(Copy.goalNotice.contains("🎉"))
        let badge = Copy.badgeNotice(Copy.achievementTitle(.firstSteps))
        XCTAssertTrue(badge.contains("🏅"))
        XCTAssertTrue(badge.contains(Copy.achievementTitle(.firstSteps)))
    }

    func testTodayPlanNeverStoresARemainingCount() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 17, minute: 10))!
        let planned = EveningReminder.plan(now: now, steps: 4_000, goal: 10_000, calendar: calendar)
        XCTAssertTrue(planned.allSatisfy { $0.remaining == nil })
        XCTAssertEqual(planned.count, EveningReminder.horizonDays)
    }

    func testEveningCleanupIncludesTheLiveReplacement() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Rome")!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18))!
        let ids = StrideNotice.eveningIdentifiers(for: day, calendar: calendar)
        XCTAssertTrue(ids.contains(EveningReminder.identifier(for: day, calendar: calendar)))
        XCTAssertTrue(ids.contains(StrideNotice.eveningLiveID(for: day, calendar: calendar)))
        XCTAssertTrue(ids.contains(EveningReminder.identifier(for: day, calendar: calendar) + ".live"))
    }
}
