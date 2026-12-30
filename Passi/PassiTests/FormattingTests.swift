import XCTest
@testable import Passi

final class FormattingTests: XCTestCase {
    func testClampGoalKeepsValueInsideBounds() {
        XCTAssertEqual(Formatting.clampGoal(200), Formatting.minimumGoal)
        XCTAssertEqual(Formatting.clampGoal(80_000), Formatting.maximumGoal)
        XCTAssertEqual(Formatting.clampGoal(10_000), 10_000)
    }

    func testProgressIsClampedBetweenZeroAndOne() {
        XCTAssertEqual(Formatting.progress(steps: 0, goal: 10_000), 0)
        XCTAssertEqual(Formatting.progress(steps: 5_000, goal: 10_000), 0.5)
        XCTAssertEqual(Formatting.progress(steps: 12_000, goal: 10_000), 1)
        XCTAssertEqual(Formatting.progress(steps: 100, goal: 0), 0)
    }

    func testDistanceFormatting() {
        let locale = Locale(identifier: "it_IT")
        XCTAssertEqual(Formatting.distance(meters: nil, locale: locale), "—")
        XCTAssertEqual(Formatting.distance(meters: 0, locale: locale), "—")
        XCTAssertEqual(Formatting.distance(meters: 6_180, locale: locale), "6,2 km")
        XCTAssertEqual(Formatting.distance(meters: 12_400, locale: locale), "12 km")
    }

    func testItalianStepGrouping() {
        let locale = Locale(identifier: "it_IT")
        // CLDR groups Italian numbers only from five digits up.
        XCTAssertEqual(Formatting.steps(8_432, locale: locale), "8432")
        XCTAssertEqual(Formatting.steps(10_000, locale: locale), "10.000")
    }
}

final class GoalStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "passi.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testDefaultGoalAndSave() {
        XCTAssertEqual(GoalStore.load(defaults: defaults), Formatting.defaultGoal)
        GoalStore.save(8_000, defaults: defaults)
        XCTAssertEqual(GoalStore.load(defaults: defaults), 8_000)
        GoalStore.save(100, defaults: defaults)
        XCTAssertEqual(GoalStore.load(defaults: defaults), Formatting.minimumGoal)
    }

    func testCelebrationHappensOncePerDay() {
        let calendar = Calendar(identifier: .gregorian)
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 30
        let day = calendar.date(from: components)!

        XCTAssertFalse(GoalStore.shouldCelebrate(steps: 9_000, goal: 10_000, now: day, defaults: defaults, calendar: calendar))
        XCTAssertTrue(GoalStore.shouldCelebrate(steps: 10_000, goal: 10_000, now: day, defaults: defaults, calendar: calendar))
        GoalStore.markCelebrated(now: day, defaults: defaults, calendar: calendar)
        XCTAssertFalse(GoalStore.shouldCelebrate(steps: 10_400, goal: 10_000, now: day, defaults: defaults, calendar: calendar))
    }
}
