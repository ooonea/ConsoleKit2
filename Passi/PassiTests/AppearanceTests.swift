import XCTest
@testable import Passi

final class AppearanceTests: XCTestCase {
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

    func testDefaultAppearanceIsAuto() {
        XCTAssertEqual(AppearanceMemory.load(defaults: defaults), .auto)
        XCTAssertEqual(AppearanceID.allCases.map(\.rawValue), ["light", "oled", "auto"])
    }

    func testSaveAndReloadKeepsTheChosenAppearance() {
        AppearanceMemory.save(.oled, defaults: defaults)
        XCTAssertEqual(AppearanceMemory.load(defaults: defaults), .oled)
        AppearanceMemory.save(.light, defaults: defaults)
        XCTAssertEqual(AppearanceMemory.load(defaults: defaults), .light)
        AppearanceMemory.save(.auto, defaults: defaults)
        XCTAssertEqual(AppearanceMemory.load(defaults: defaults), .auto)
    }

    func testUnknownStoredValueFallsBackToAuto() {
        defaults.set("sepia", forKey: AppearanceMemory.key)
        XCTAssertEqual(AppearanceMemory.load(defaults: defaults), .auto)
    }

    func testCycleMovesLightThenOLEDThenAutoThenLight() {
        XCTAssertEqual(AppearanceID.light.next, .oled)
        XCTAssertEqual(AppearanceID.oled.next, .auto)
        XCTAssertEqual(AppearanceID.auto.next, .light)
    }

    func testLightAndOLEDForceAStyleAndAutoClearsTheOverride() {
        XCTAssertEqual(AppearanceID.light.interfaceStyle, .light)
        XCTAssertEqual(AppearanceID.oled.interfaceStyle, .dark)
        XCTAssertEqual(AppearanceID.auto.interfaceStyle, .unspecified)
    }
}
