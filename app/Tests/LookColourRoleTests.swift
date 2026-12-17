import XCTest
@testable import OpenspotCore

final class LookColourRoleTests: XCTestCase {
    func testEachRoleReadsItsColourOfTheAppearance() {
        let dark = Theme().colours.dark

        XCTAssertEqual(LookColourRole.text.colour(in: dark), dark.ink)
        XCTAssertEqual(LookColourRole.selection.colour(in: dark), dark.accent)
        XCTAssertEqual(LookColourRole.background.colour(in: dark), dark.background)
    }

    func testOnlyTheBackgroundOfACardTakesTheTintOfACard() throws {
        let red = try XCTUnwrap(ThemeColor(text: "#FF0000"))

        XCTAssertEqual(LookColourRole.text.cardColour(red), red)
        XCTAssertEqual(LookColourRole.background.cardColour(red), red.with(alpha: SpotTokens.lookCardTint))
        XCTAssertNotEqual(LookColourRole.background.cardColour(red), red)
    }
}
