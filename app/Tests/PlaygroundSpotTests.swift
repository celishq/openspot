import XCTest
@testable import OpenspotCore

final class PlaygroundSpotTests: BuiltInCase {
    func testAPressOpensThePlayground() async throws {
        let spot = try spot("playground")

        try await spot.perform("playground", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["playground "])
    }

    func testSearchFindsItAndItLeavesThePanel() throws {
        let spot = try spot("playground")
        let defaults = Config(text: try String(contentsOf: repoSpots.deletingLastPathComponent().appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(spot.mainAct, .command("playground"))
        XCTAssertEqual(spot.name, "Playground")
        XCTAssertEqual(spot.keywords, ["sandbox"])
        XCTAssertTrue(spot.isFound)
        XCTAssertEqual(defaults.arrangement.isOnPanel(of: spot.id), false)
    }
}
