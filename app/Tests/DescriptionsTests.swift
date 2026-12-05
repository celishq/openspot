import XCTest
@testable import OpenspotCore

final class DescriptionsTests: XCTestCase {
    private func load(_ toml: String) throws -> (spot: Spot?, refused: [String]) {
        let spots = try temporaryFolder()
        try "#!/bin/sh\necho\n".writeScript(to: spots.appendingPathComponent("snap.spot/snap.sh"), toml: toml)
        let scan = try SpotsFolder(url: spots).scan()
        return (scan.spots.first, scan.refused.map(\.reason))
    }

    func testASpotSaysWhyItNeedsEachUseItDeclares() throws {
        let spot = try XCTUnwrap(try load("[uses]\nscreen = 'Takes the picture you send.'\n\n[actions.paste]\nuses = { paste = 'Types it into your app.' }").spot)

        XCTAssertEqual(spot.uses, [.screen, .paste])
        XCTAssertEqual(spot.needs.map(\.why), ["Takes the picture you send.", "Types it into your app."])
    }

    func testAListOfUsesRefusesTheSpotAndShowsTheTable() throws {
        let loaded = try load("uses = ['screen']")

        XCTAssertNil(loaded.spot)
        XCTAssertEqual(loaded.refused, ["Snap cannot load: spot.toml: uses is a table of why your spot needs each use, such as [uses] with screen = \"Takes the picture you send.\""])
    }

    func testADescriptionsTableIsAnUnknownKey() throws {
        let spot = try XCTUnwrap(try load("[uses]\nscreen = 'Takes the picture you send.'\n\n[descriptions]\nscreen = 'Old words.'").spot)

        XCTAssertEqual(spot.unknownKeys, ["descriptions"])
        XCTAssertEqual(spot.needs.map(\.why), ["Takes the picture you send."])
    }

    func testASpotKnowsEachAccessItNeedsWithItsActionAndItsReasonOnceItLoads() throws {
        let spot = try XCTUnwrap(try load("[uses]\nscreen = 'Takes the picture you send.'\nclipboard = 'Copies it.'\n\n[actions.paste]\nuses = { paste = '' }").spot)

        XCTAssertEqual(spot.needs, [
            AccessNeed(access: .screen, action: nil, why: "Takes the picture you send."),
            AccessNeed(access: .accessibility, action: "paste", why: nil)
        ])
    }

    func testAnActionHasADetailUnderItsTitle() throws {
        let spot = try XCTUnwrap(try load("[actions.clear]\ntitle = 'Clear'\ndetail = 'Removes each kept line.'").spot)

        XCTAssertEqual(spot.commands.map(\.detail), ["Removes each kept line."])
    }
}
