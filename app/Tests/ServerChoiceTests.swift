@testable import OpenspotCore
import XCTest

final class ServerChoiceTests: XCTestCase {
    func testADebugBuildReachesOpenspotsApiOnLocalhostAndLeavesEveryOtherAddressAlone() throws {
        let feedback = try XCTUnwrap(URL(string: "https://api.openspot.sh/spots/feedback"))
        let other = try XCTUnwrap(URL(string: "https://example.com/spots/feedback"))

        XCTAssertEqual(ServerChoice(api: ListedServer.local.offer.api).reached(feedback).absoluteString, "http://localhost:8792/spots/feedback")
        XCTAssertEqual(ServerChoice(api: ListedServer.production.offer.api).reached(feedback), feedback)
        XCTAssertEqual(ServerChoice(api: ListedServer.local.offer.api).reached(other), other)
    }

    func testOnlyAnApiOnLocalhostIsLocal() {
        let api = { (address: String) in ServerChoice(api: address).hasLocalAPI }

        XCTAssertEqual([api("http://localhost:8792"), api("https://api.openspot.sh"), api("https://localhost:8792"), api("http://example.com")], [true, false, true, false])
    }
}
