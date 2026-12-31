import XCTest
@testable import Passi

final class AccentTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "stride.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testDefaultAccentIsTerracotta() {
        XCTAssertEqual(AccentMemory.load(defaults: defaults), .terracotta)
        XCTAssertEqual(AccentID.allCases.first, .terracotta)
    }

    func testSaveAndReloadKeepsTheChosenAccent() {
        AccentMemory.save(.ocean, defaults: defaults)
        XCTAssertEqual(AccentMemory.load(defaults: defaults), .ocean)
        AccentMemory.save(.forest, defaults: defaults)
        XCTAssertEqual(AccentMemory.load(defaults: defaults), .forest)
    }

    func testUnknownStoredValueFallsBackToTerracotta() {
        defaults.set("neon", forKey: AccentMemory.key)
        XCTAssertEqual(AccentMemory.load(defaults: defaults), .terracotta)
    }

    func testPaletteHasSixDistinctColors() {
        XCTAssertEqual(AccentID.allCases.count, 6)
        XCTAssertEqual(Set(AccentID.allCases.map(\.rawValue)).count, 6)
    }
}
