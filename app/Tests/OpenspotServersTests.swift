@testable import OpenspotCore
import XCTest

final class OpenspotServersTests: XCTestCase {
    func testABuildWithADevStateAndNoChoiceTalksToTheLocalServers() {
        XCTAssertEqual(OpenspotServers.of(devState: "/tmp/state", choice: nil), .local)
        XCTAssertEqual(OpenspotServers.of(devState: "/tmp/state", choice: ""), .local)
    }

    func testABuildWithNoDevStateAndNoChoiceTalksToProduction() {
        XCTAssertEqual(OpenspotServers.of(devState: nil, choice: nil), .production)
    }

    func testADebugBuildReachesOpenspotsApiOnLocalhostAndLeavesEveryOtherAddressAlone() throws {
        let feedback = try XCTUnwrap(URL(string: "https://api.openspot.sh/spots/feedback"))
        let other = try XCTUnwrap(URL(string: "https://example.com/spots/feedback"))

        XCTAssertEqual(OpenspotServers.local.reached(feedback).absoluteString, "http://localhost:8792/spots/feedback")
        XCTAssertEqual(OpenspotServers.production.reached(feedback), feedback)
        XCTAssertEqual(OpenspotServers.local.reached(other), other)
    }

    func testTheChoiceOfTheBuildWinsOverItsDevState() {
        XCTAssertEqual(OpenspotServers.of(devState: "/tmp/state", choice: "production"), .production)
        XCTAssertEqual(OpenspotServers.of(devState: nil, choice: "local"), .local)
    }
}
