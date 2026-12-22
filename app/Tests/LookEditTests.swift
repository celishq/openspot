import XCTest
@testable import OpenspotCore

final class LookEditTests: XCTestCase {
    private func theme() -> Theme {
        Theme(text: (try? String(contentsOf: Repo.theme, encoding: .utf8)) ?? "")
    }

    func testARoleSetsItsColoursOfOneSchemeAndLeavesTheOther() {
        var edit = LookEdit(name: "Dusk", theme: theme())
        let light = edit.colour(.text, isDark: false)

        edit.set(.text, isDark: true, hex: "#FF2D92")

        XCTAssertEqual(edit.colour(.text, isDark: true).text, "#FF2D92")
        XCTAssertEqual(edit.theme.colours.dark.highlight.text, "#FF2D92")
        XCTAssertEqual(edit.colour(.text, isDark: false), light)
        XCTAssertEqual(edit.words, ["dark.highlight", "#FF2D92", "dark.ink", "#FF2D92"])
        XCTAssertTrue(edit.hasChanges)
    }

    func testTheCardColourTintsTheCardsGlass() {
        var edit = LookEdit(name: "Dusk", theme: theme())

        edit.set(.background, isDark: false, hex: "#FF2D92")

        XCTAssertEqual(edit.colour(.background, isDark: false).text, "#FF2D92")
        XCTAssertEqual(edit.theme.colours.light.glassTint.sample.with(alpha: 1).text, "#FF2D92")
        XCTAssertGreaterThan(edit.theme.colours.light.glassTint.sample.alpha, 0.5)
    }

    func testAMeasureStaysInItsRangeAndRoundsToItsStep() {
        var edit = LookEdit(name: "Dusk", theme: theme())

        edit.set(.corner, to: 99.4)
        edit.set(.density, to: 0.83)

        XCTAssertEqual(edit.value(.corner), 40)
        XCTAssertEqual(edit.theme.layout.radius.card, 40)
        XCTAssertEqual(edit.value(.density), 0.85, accuracy: 0.0001)
        XCTAssertEqual(edit.words, ["look.corner", "40", "look.density", "0.85"])
    }

    func testAnEditThatSetsTheValueItOpenedWithChangesNothing() {
        let start = theme()
        var edit = LookEdit(name: "Dusk", theme: start)

        edit.set(.corner, to: edit.value(.corner))

        XCTAssertFalse(edit.hasChanges)
        XCTAssertEqual(edit.words, [])
        XCTAssertEqual(edit.theme, start)
    }

    func testANewTitleIsAChange() {
        var edit = LookEdit(name: "Dusk", theme: theme())

        edit.title = "Night"

        XCTAssertTrue(edit.hasChanges)
        XCTAssertEqual(edit.listed.name, "Dusk")
    }

    func testTheSwatchesHoldARowOfGraysThenEachShadeOfEachHue() {
        let swatches = LookEdit.swatches

        XCTAssertEqual(swatches.count, LookEdit.hues * (LookEdit.shades + 1))
        XCTAssertEqual(swatches.first, "#000000")
        XCTAssertEqual(swatches[LookEdit.hues - 1], "#FFFFFF")
        XCTAssertEqual(Set(swatches).count, swatches.count)
    }
}
