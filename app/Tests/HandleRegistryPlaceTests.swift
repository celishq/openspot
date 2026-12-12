@testable import OpenspotCore
import XCTest

final class HandleRegistryPlaceTests: XCTestCase {
    func testAReleaseBuildAsksOpenspotSh() {
        XCTAssertEqual(AppPlaces.standardEnvironment([:], devState: nil)["OPENSPOT_REGISTRIES"], OpenspotServers.production.registry)
        XCTAssertEqual(AppPlaces.standardEnvironment([:], devState: "")["OPENSPOT_REGISTRIES"], OpenspotServers.production.registry)
    }

    func testADebugBuildAsksTheLocalRegistry() {
        XCTAssertEqual(AppPlaces.standardEnvironment([:], devState: "/tmp/state")["OPENSPOT_REGISTRIES"], "localhost:8789")
    }

    func testTheStandardRegistryComesFirstAndTheConfigAddsOthersAfterIt() throws {
        let places = AppPlaces.test(["OPENSPOT_REGISTRIES": "openspot.sh"])
        XCTAssertEqual(places.readRegistries().map(\.domain), ["openspot.sh"])

        _ = try places.config.change { $0.set(registries: ["example.com", "openspot.sh"]) }
        let added = places.readRegistries().map(\.domain)
        _ = try places.config.change { $0.set(registries: []) }

        XCTAssertEqual(added, ["openspot.sh", "example.com"])
        XCTAssertEqual(places.readRegistries().map(\.domain), ["openspot.sh"])
    }
}
