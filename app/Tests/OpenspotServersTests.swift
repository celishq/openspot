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

    func testAConfigWithNoServerKeepsTheServersOfEachBuild() {
        XCTAssertEqual(OpenspotServers.of(devState: "/tmp/state", choice: nil).chosen(in: Config()), .local)
        XCTAssertEqual(OpenspotServers.of(devState: nil, choice: nil).chosen(in: Config()), .production)
    }

    func testEachServerSetInTheConfigTakesThePlaceOfItsDefault() {
        let config = Config(text: "relay-server = \"wss://relay.example.com\"\nblossom-server = \"https://blossom.example.com\"\nregistry-server = \"example.com\"\napi-server = \"https://api.example.com\"\n")
        let api = Config(text: "api-server = \"http://localhost:9000\"\n")

        XCTAssertEqual(OpenspotServers.local.chosen(in: config), OpenspotServers(store: StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com"), registry: "example.com", api: "https://api.example.com"))
        XCTAssertEqual(OpenspotServers.production.chosen(in: api), OpenspotServers(store: OpenspotServers.production.store, registry: OpenspotServers.production.registry, api: "http://localhost:9000"))
    }

    func testTheEnvironmentWinsOverTheConfigWhichWinsOverTheBuild() {
        let config = Config(text: "relay-server = \"wss://relay.example.com\"\nblossom-server = \"https://blossom.example.com\"\nregistry-server = \"example.com\"\n")
        let environment = ["OPENSPOT_RELAY": "ws://relay.test", "OPENSPOT_REGISTRIES": "handles.test", "OPENSPOT_BLOSSOM": ""]

        XCTAssertEqual(OpenspotServers.local.chosen(in: config, environment: environment), OpenspotServers(store: StoreAddress(relay: "ws://relay.test", blossom: "https://blossom.example.com"), registry: "handles.test", api: OpenspotServers.local.api))
    }

    func testOnlyAnApiOnLocalhostIsLocal() {
        let api = { (address: String) in OpenspotServers(store: OpenspotServers.production.store, registry: "openspot.sh", api: address).hasLocalAPI }

        XCTAssertEqual([api("http://localhost:8792"), api("https://api.openspot.sh"), api("https://localhost:8792"), api("http://example.com")], [true, false, true, false])
    }

    func testAServerAddressThatDoesNotFitItsServerIsIgnoredWithAFault() {
        let config = Config(text: "relay-server = \"https://relay.example.com\"\napi-server = \"http://api.example.com\"\nregistry-server = \"not a domain\"\nblossom-server = 3\n")

        XCTAssertEqual(OpenspotServers.production.chosen(in: config), .production)
        XCTAssertEqual(config.faults, [
            "config.toml: relay-server is a relay address, such as \"wss://relay.example.com\".",
            "config.toml: blossom-server is a Blossom address, such as \"https://blossom.example.com\".",
            "config.toml: registry-server is the domain of a handle registry, such as \"example.com\".",
            "config.toml: api-server is an https address, or an http address on localhost, such as \"https://api.example.com\"."
        ])
    }

    func testAServerSetInTheConfigIsWrittenUnderItsKeyAndRemovedAgain() {
        var config = Config()
        config.set("https://api.example.com", for: .api)
        let kept = Config(text: config.text)
        config.set(nil, for: .api)

        XCTAssertEqual(kept.address(of: .api), "https://api.example.com")
        XCTAssertEqual(Config(text: config.text).address(of: .api), nil)
    }
}
