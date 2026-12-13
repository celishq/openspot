import XCTest
@testable import OpenspotCore

final class PlaygroundSpotTests: BuiltInCase {
    func testAPressOpensThePlayground() async throws {
        let spot = try spot("playground")

        try await spot.perform("playground", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["playground "])
    }

}
