import XCTest
@testable import OpenspotCore

final class ColourHarmonyTests: XCTestCase {
    private let start = ColourHarmony(points: [
        .text: ColourWheelPoint(hue: 0.1, saturation: 0.5, brightness: 0.2),
        .selection: ColourWheelPoint(hue: 0.6, saturation: 0.8, brightness: 1),
        .background: ColourWheelPoint(hue: 0.9, saturation: 0.1, brightness: 0.95)
    ])

    func testAKnobThatKeepsTheHarmonyTurnsTheOthersByTheSameHue() {
        var harmony = start
        harmony.move(.selection, to: ColourWheelPoint(hue: 0.7, saturation: 0.4, brightness: 0.3), keepsHarmony: true)

        XCTAssertEqual(harmony.points[.selection], ColourWheelPoint(hue: 0.7, saturation: 0.4, brightness: 1))
        XCTAssertEqual(harmony.points[.text]?.hue ?? 0, 0.2, accuracy: 1e-9)
        XCTAssertEqual(harmony.points[.background]?.hue ?? 0, 0.0, accuracy: 1e-9)
        XCTAssertEqual(harmony.points[.background]?.saturation, 0.1)
    }

    func testAKnobOnItsOwnMovesOnlyItself() {
        var harmony = start
        harmony.move(.text, to: ColourWheelPoint(hue: 0.4, saturation: 0.9, brightness: 1), keepsHarmony: false)

        XCTAssertEqual(harmony.points[.text], ColourWheelPoint(hue: 0.4, saturation: 0.9, brightness: 0.2))
        XCTAssertEqual(harmony.points[.selection], start.points[.selection])
        XCTAssertEqual(harmony.points[.background], start.points[.background])
    }

    func testAShuffleGivesTextThatStandsApartFromItsBackgroundInBothSchemes() {
        for isDark in [false, true] {
            var rolls = [0.3, 0.9, 0.5].makeIterator()
            let harmony = ColourHarmony.shuffled(isDark: isDark) { rolls.next() ?? 0 }
            let text = harmony.points[.text]?.brightness ?? 0, background = harmony.points[.background]?.brightness ?? 0

            XCTAssertGreaterThan(abs(text - background), 0.7)
            XCTAssertEqual(isDark, background < text)
            XCTAssertEqual(harmony.hexes.count, LookColourRole.allCases.count)
        }
    }
}
