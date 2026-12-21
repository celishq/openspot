@testable import OpenspotCore
import XCTest

final class HandleRegistryPlaceTests: XCTestCase {
    private func places(_ environment: [String: String] = [:], servers: ServerList) -> AppPlaces {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-test-\(UUID().uuidString)", isDirectory: true)
        return AppPlaces(environment: ["OPENSPOT_CONFIG": home.appendingPathComponent("config").path].merging(environment) { $1 }, home: home, defaults: .standard, defaultConfig: nil, servers: servers)
    }

    func testAReleaseBuildAsksOpenspotSh() {
        XCTAssertEqual(places(servers: .builtIn(devState: nil, choice: nil)).registries(in: Config()).defaults, [ListedServer.production.offer.handles])
        XCTAssertEqual(places(servers: .builtIn(devState: "", choice: nil)).registries(in: Config()).defaults, [ListedServer.production.offer.handles])
    }

    func testADebugBuildAsksTheLocalRegistry() {
        XCTAssertEqual(places(servers: .builtIn(devState: "/tmp/state", choice: nil)).registries(in: Config()).defaults, ["localhost:8789"])
    }

    func testTheEnvironmentWinsOverTheRegistryOfTheConfig() {
        var config = Config()
        let example = ListedServer(address: "example.com", offer: ServerOffer(handles: "example.com"))
        config.set(servers: ServerList(servers: [.production, example], chosen: example))

        XCTAssertEqual(places(servers: .builtIn(devState: nil, choice: "production")).registries(in: config).defaults, ["example.com"])
        XCTAssertEqual(places(["OPENSPOT_REGISTRIES": "a.test, b.test"], servers: .builtIn(devState: nil, choice: "production")).registries(in: config).defaults, ["a.test", "b.test"])
    }

    func testTheListThePlacesAreGivenGivesTheirStoreAndTheirHandles() {
        let store = StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com")
        let example = ListedServer(address: "example.com", offer: ServerOffer(store: store, handles: "example.com"))
        let places = places(servers: ServerList(servers: [example], chosen: example))

        XCTAssertEqual(places.stores(in: Config()).defaults, [store])
        XCTAssertEqual(places.defaultStore(in: Config()).relay.absoluteString, store.relay)
        XCTAssertEqual(places.registries(in: Config()).defaults, ["example.com"])
    }

    func testTheChosenRegistryComesFirstAndEachOtherServerAddsItsOwnAfterIt() throws {
        let places = AppPlaces.test(["OPENSPOT_REGISTRIES": "openspot.sh"])
        let before = places.readRegistries().map(\.domain)
        let example = ListedServer(address: "example.com", offer: ServerOffer(handles: "example.com"))

        _ = try places.config.change { $0.set(servers: places.serverList(in: $0).adding(example)) }

        XCTAssertEqual(before.first, "openspot.sh")
        XCTAssertEqual(places.readRegistries().map(\.domain).first, "openspot.sh")
        XCTAssertEqual(places.readRegistries().map(\.domain).last, "example.com")
    }
}
