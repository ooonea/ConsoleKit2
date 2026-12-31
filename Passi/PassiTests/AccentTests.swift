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

    func testEveryAccentStaysReadableOnLightAndOLED() {
        let paper = (0.957, 0.933, 0.894)
        let oled = (0.0, 0.0, 0.0)
        for id in AccentID.allCases {
            XCTAssertGreaterThanOrEqual(contrast(id.lightRGB, paper), 4.5, id.rawValue)
            XCTAssertGreaterThanOrEqual(contrast(id.darkRGB, oled), 4.5, id.rawValue)
            XCTAssertGreaterThanOrEqual(contrast(paper, id.lightRGB), 4.5, id.rawValue)
            XCTAssertGreaterThanOrEqual(contrast(oled, id.darkRGB), 4.5, id.rawValue)
        }
        let ink = (0.106, 0.094, 0.078)
        let inkOnOLED = (0.953, 0.925, 0.886)
        XCTAssertGreaterThanOrEqual(contrast(ink, paper), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(inkOnOLED, oled), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(blend(ink, paper, 0.62), paper), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(blend(inkOnOLED, oled, 0.62), oled), 4.5)
    }

    private func blend(_ fg: (Double, Double, Double), _ bg: (Double, Double, Double), _ alpha: Double) -> (Double, Double, Double) {
        (fg.0 * alpha + bg.0 * (1 - alpha), fg.1 * alpha + bg.1 * (1 - alpha), fg.2 * alpha + bg.2 * (1 - alpha))
    }

    private func contrast(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let lighter = max(luminance(a), luminance(b))
        let darker = min(luminance(a), luminance(b))
        return (lighter + 0.05) / (darker + 0.05)
    }

    private func luminance(_ rgb: (Double, Double, Double)) -> Double {
        0.2126 * linear(rgb.0) + 0.7152 * linear(rgb.1) + 0.0722 * linear(rgb.2)
    }

    private func linear(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
}
