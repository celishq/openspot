import XCTest
@testable import OpenspotCore

final class DeepLinkTests: XCTestCase {
    private func link(_ text: String) -> DeepLink? {
        URL(string: text).flatMap(DeepLink.init(url:))
    }

    func testReadsTheStoreAndSpotLinksOfBothBuilds() {
        XCTAssertEqual(link("openspot://store"), .store(id: nil, search: nil))
        XCTAssertEqual(link("openspot://store/ports"), .store(id: "ports", search: nil))
        XCTAssertEqual(link("openspot://store?search=dark%20mode"), .store(id: nil, search: "dark mode"))
        XCTAssertEqual(link("openspot-nightly://spot/caffeinate"), .spot("caffeinate"))
    }

    func testRefusesALinkItDoesNotKnow() {
        XCTAssertNil(link("https://openspot.sh/s/ports"))
        XCTAssertNil(link("openspot://spot"))
        XCTAssertNil(link("openspot://spot/a/b"))
        XCTAssertNil(link("openspot://delete/ports"))
        XCTAssertNil(link("openspot://store/..%2Fhome"))
    }

    func testFollowingALinkOpensItsPage() async {
        let app = FakeRunningApp()
        let store = await link("openspot://store/ports")?.follow(app)
        let spot = await link("openspot://spot/caffeinate")?.follow(app)
        XCTAssertEqual(store, true)
        XCTAssertEqual(spot, true)
        let opened = await app.opened
        XCTAssertEqual(opened, ["store ports", "open caffeinate"])
    }
}
