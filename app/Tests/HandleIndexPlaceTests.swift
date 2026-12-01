@testable import OpenspotCore
import XCTest

final class HandleIndexPlaceTests: XCTestCase {
    func testAReleaseBuildAsksOpenspotSh() {
        XCTAssertEqual(AppPlaces.standardEnvironment([:], devState: nil)["OPENSPOT_HANDLES"], HandleIndex.standard)
        XCTAssertEqual(AppPlaces.standardEnvironment([:], devState: "")["OPENSPOT_HANDLES"], HandleIndex.standard)
    }

    func testADebugBuildAsksNoIndex() {
        XCTAssertNil(AppPlaces.standardEnvironment([:], devState: "/tmp/state")["OPENSPOT_HANDLES"])
    }

    func testADebugBuildAsksTheIndexItIsGiven() {
        XCTAssertEqual(AppPlaces.standardEnvironment(["OPENSPOT_HANDLES": "https://handles.test"], devState: "/tmp/state")["OPENSPOT_HANDLES"], "https://handles.test")
    }
}
