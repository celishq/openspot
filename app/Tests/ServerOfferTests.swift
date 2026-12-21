@testable import OpenspotCore
import XCTest

final class ServerOfferTests: XCTestCase {
    func testABuildWithADevStateAndNoChoiceTalksToTheLocalServers() {
        XCTAssertEqual(ServerOffer.of(devState: "/tmp/state", choice: nil), .local)
        XCTAssertEqual(ServerOffer.of(devState: "/tmp/state", choice: ""), .local)
    }

    func testABuildWithNoDevStateAndNoChoiceTalksToProduction() {
        XCTAssertEqual(ServerOffer.of(devState: nil, choice: nil), .production)
    }

    func testADebugBuildReachesOpenspotsApiOnLocalhostAndLeavesEveryOtherAddressAlone() throws {
        let feedback = try XCTUnwrap(URL(string: "https://api.openspot.sh/spots/feedback"))
        let other = try XCTUnwrap(URL(string: "https://example.com/spots/feedback"))

        XCTAssertEqual(ServerOffer.local.reached(feedback).absoluteString, "http://localhost:8792/spots/feedback")
        XCTAssertEqual(ServerOffer.production.reached(feedback), feedback)
        XCTAssertEqual(ServerOffer.local.reached(other), other)
    }

    func testTheChoiceOfTheBuildWinsOverItsDevState() {
        XCTAssertEqual(ServerOffer.of(devState: "/tmp/state", choice: "production"), .production)
        XCTAssertEqual(ServerOffer.of(devState: nil, choice: "local"), .local)
    }

    func testAConfigWithNoServerKeepsTheServersOfEachBuild() {
        XCTAssertEqual(ServerOffer.of(devState: "/tmp/state", choice: nil).chosen(in: Config()), .local)
        XCTAssertEqual(ServerOffer.of(devState: nil, choice: nil).chosen(in: Config()), .production)
    }

    func testOnlyAnApiOnLocalhostIsLocal() {
        let api = { (address: String) in ServerOffer(store: ServerOffer.production.store, handles: "openspot.sh", api: address).hasLocalAPI }

        XCTAssertEqual([api("http://localhost:8792"), api("https://api.openspot.sh"), api("https://localhost:8792"), api("http://example.com")], [true, false, true, false])
    }
}
