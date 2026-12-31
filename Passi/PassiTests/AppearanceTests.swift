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

    func testLightAndOLEDForceASchemeAndAutoDoesNot() {
        XCTAssertEqual(AppearanceID.light.colorScheme, .light)
        XCTAssertEqual(AppearanceID.oled.colorScheme, .dark)
        XCTAssertNil(AppearanceID.auto.colorScheme)
    }
}
