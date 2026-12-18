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

    func testProductionRunsSpotsOnOpenspotsServerAndADebugBuildOnLocalhost() {
        XCTAssertEqual(OpenspotServers.production.server, "https://spots.openspot.sh")
        XCTAssertEqual(OpenspotServers.local.server, "http://localhost:8792")
    }

    func testTheChoiceOfTheBuildWinsOverItsDevState() {
        XCTAssertEqual(OpenspotServers.of(devState: "/tmp/state", choice: "production"), .production)
        XCTAssertEqual(OpenspotServers.of(devState: nil, choice: "local"), .local)
    }
}
