import XCTest
@testable import OpenspotCore

final class ReasonsTests: XCTestCase {
    func testASpotSaysWhyItNeedsEachUseItDeclares() throws {
        let spot = try XCTUnwrap(try loaded(toml: "[uses]\nscreen = 'Takes the picture you send.'\n\n[actions.paste]\nuses = { paste = 'Types it into your app.' }").spot)

        XCTAssertEqual(spot.uses, [.screen, .paste])
        XCTAssertEqual(spot.needs.map(\.reason), ["Takes the picture you send.", "Types it into your app."])
    }

    func testAFloatAtTheTextCursorLoadsAndAnUnknownPlaceRefusesTheSpot() throws {
        let near = try XCTUnwrap(try loaded(toml: "float-at = 'text-cursor'").spot)
        let plain = try XCTUnwrap(try loaded(toml: "").spot)
        let lost = try loaded(toml: "float-at = 'nowhere'")

        XCTAssertTrue(near.floatsAtTextCursor)
        XCTAssertFalse(plain.floatsAtTextCursor)
        XCTAssertEqual(lost.refused, ["Snooze cannot load: spot.toml: float-at takes \"pointer\" or \"text-cursor\", such as float-at = \"text-cursor\"."])
    }

    func testAListOfUsesRefusesTheSpotAndShowsTheTable() throws {
        let loaded = try self.loaded(toml: "uses = ['screen']")

        XCTAssertNil(loaded.spot)
        XCTAssertEqual(loaded.refused, ["Snooze cannot load: spot.toml: uses is a table of why your spot needs each use, such as [uses] with screen = \"Takes the picture you send.\""])
    }

    func testASpotKnowsEachAccessItNeedsWithItsActionAndItsReasonOnceItLoads() throws {
        let spot = try XCTUnwrap(try loaded(toml: "[uses]\nscreen = 'Takes the picture you send.'\nclipboard = 'Copies it.'\n\n[actions.paste]\nuses = { paste = '' }").spot)

        XCTAssertEqual(spot.needs, [
            AccessNeed(access: .screen, action: nil, reason: "Takes the picture you send."),
            AccessNeed(access: .accessibility, action: "paste", reason: nil)
        ])
    }

    func testAnActionHasADetailUnderItsTitle() throws {
        let spot = try XCTUnwrap(try loaded(toml: "[actions.clear]\ntitle = 'Clear'\ndetail = 'Removes each kept line.'").spot)

        XCTAssertEqual(spot.commands.map(\.detail), ["Removes each kept line."])
    }
}
