@testable import OpenspotCore
import XCTest

final class HandleRegistryPlaceTests: XCTestCase {
    private func places(_ environment: [String: String] = [:], servers: OpenspotServers) -> AppPlaces {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-test-\(UUID().uuidString)", isDirectory: true)
        return AppPlaces(environment: ["OPENSPOT_CONFIG": home.appendingPathComponent("config").path].merging(environment) { $1 }, home: home, defaults: .standard, defaultConfig: nil, servers: servers)
    }

    func testAReleaseBuildAsksOpenspotSh() {
        XCTAssertEqual(places(servers: .of(devState: nil, choice: nil)).registries(in: Config()).defaults, [OpenspotServers.production.registry])
        XCTAssertEqual(places(servers: .of(devState: "", choice: nil)).registries(in: Config()).defaults, [OpenspotServers.production.registry])
    }

    func testADebugBuildAsksTheLocalRegistry() {
        XCTAssertEqual(places(servers: .of(devState: "/tmp/state", choice: nil)).registries(in: Config()).defaults, ["localhost:8789"])
    }

    func testTheEnvironmentWinsOverTheRegistryOfTheConfig() {
        let config = Config(text: "registry-server = \"example.com\"\n")

        XCTAssertEqual(places(servers: .production).registries(in: config).defaults, ["example.com"])
        XCTAssertEqual(places(["OPENSPOT_REGISTRIES": "a.test, b.test"], servers: .production).registries(in: config).defaults, ["a.test", "b.test"])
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
