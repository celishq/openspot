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

    func testTheChoiceOfTheBuildWinsOverItsDevState() {
        XCTAssertEqual(OpenspotServers.of(devState: "/tmp/state", choice: "production"), .production)
        XCTAssertEqual(OpenspotServers.of(devState: nil, choice: "local"), .local)
    }

    func testEachAddressIsTheEnvironmentsThenTheConfigsThenTheBuilds() {
        let config = Config(text: "channels-server = \"api.example.com\"\n\n[[stores]]\nrelay = \"wss://relay.example.com\"\nblossom = \"https://blossom.example.com\"\ndefault = true\n")
        let environment = ["OPENSPOT_RELAY": "ws://relay.test", "OPENSPOT_REGISTRIES": "handles.test"]

        let build = OpenspotServers.production.chosen(in: Config(), environment: [:])
        let configured = OpenspotServers.production.chosen(in: config, environment: [:])
        let given = OpenspotServers.production.chosen(in: config, environment: environment)

        XCTAssertEqual(build, .production)
        XCTAssertEqual([configured.store.relay, configured.store.blossom, configured.registry, configured.api], ["wss://relay.example.com", "https://blossom.example.com", "openspot.sh", "https://api.example.com"])
        XCTAssertEqual([given.store.relay, given.store.blossom, given.registry, given.api], ["ws://relay.test", "https://blossom.example.com", "handles.test", "https://api.example.com"])
    }
}
