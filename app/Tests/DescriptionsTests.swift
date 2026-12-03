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
        let spot = try XCTUnwrap(try load("uses = ['screen']\n\n[actions.paste]\nuses = ['paste']\n\n[descriptions]\nscreen = 'Takes the picture you send.'\npaste = 'Types it into your app.'").spot)

        XCTAssertEqual(spot.descriptions, [.screen: "Takes the picture you send.", .paste: "Types it into your app."])
    }

    func testADescriptionOfAUseTheSpotDoesNotDeclareFailsTheLoad() throws {
        let loaded = try load("uses = ['screen']\n\n[descriptions]\ncalendar = 'Reads your day.'")

        XCTAssertNil(loaded.spot)
        XCTAssertTrue(loaded.refused.joined().contains("[descriptions] calendar"), loaded.refused.joined())
    }
}
