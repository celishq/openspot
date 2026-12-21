@testable import OpenspotCore
import XCTest

final class ServerListTests: XCTestCase {
    private let example = ListedServer(address: "spots.example.com", offer: ServerOffer(store: StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com"), handles: "example.com", api: "https://api.example.com"))

    private func list(_ text: String, build: OpenspotServers = .production, devState: String? = nil) -> ServerList {
        ServerList.read(Config(text: text), builtIn: ListedServer.builtIn(build: build, devState: devState), build: build)
    }

    func testAnAddressWithNoSchemeIsHttpOnLocalhostAndHttpsElsewhere() {
        XCTAssertEqual(ServerAddress("localhost:8789")?.url.absoluteString, "http://localhost:8789")
        XCTAssertEqual(ServerAddress("Spots.Example.com/")?.url.absoluteString, "https://spots.example.com")
        XCTAssertEqual(ServerAddress("https://spots.example.com")?.text, "spots.example.com")
        XCTAssertEqual(ServerAddress("spots.example.com")?.file.absoluteString, "https://spots.example.com/.well-known/openspot.json")
        XCTAssertNil(ServerAddress("http://spots.example.com"))
        XCTAssertNil(ServerAddress("not an address"))
        XCTAssertNil(ServerAddress(""))
    }

    func testEachPartOfAnOfferTakesTheSchemeOfItsPlace() {
        let local = ServerOffer(relay: "localhost:8787", blossom: "localhost:8788", handles: "http://localhost:8789/", api: "localhost:8792")
        let remote = ServerOffer(relay: "relay.example.com", blossom: "blossom.example.com/", handles: "https://Example.com", api: "https://api.example.com/")

        XCTAssertEqual(local, ServerOffer(store: StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788"), handles: "localhost:8789", api: "http://localhost:8792"))
        XCTAssertEqual(remote, example.offer)
        XCTAssertEqual(ServerOffer(relay: "https://relay.example.com", blossom: nil, handles: "not a domain", api: "ftp://api.example.com"), ServerOffer())
    }

    func testTheFileOfAServerTellsWhatItOffers() {
        let file = #"{"store":{"relay":"wss://relay.example.com","blossom":"https://blossom.example.com"},"handles":"example.com","api":"https://api.example.com"}"#
        let handles = ServerOffer(file: Data(#"{"handles":"example.com"}"#.utf8))

        XCTAssertEqual(ServerOffer(file: Data(file.utf8)), example.offer)
        XCTAssertEqual(handles, ServerOffer(handles: "example.com"))
        XCTAssertEqual(handles?.parts, ["Handles"])
        XCTAssertEqual(example.offer.parts, ["Store", "Handles", "Alerts"])
        XCTAssertNil(ServerOffer(file: Data("<html></html>".utf8)))
    }

    func testAReleaseListsOpenspotShAndADebugBuildAlsoTheLocalServer() {
        XCTAssertEqual(list("").servers, [.production])
        XCTAssertEqual(list("").chosen, .production)
        XCTAssertEqual(list("", build: .local, devState: "/tmp/state").servers, [.production, .local])
        XCTAssertEqual(list("", build: .local, devState: "/tmp/state").chosen, .local)
        XCTAssertEqual(list("", build: .production, devState: "/tmp/state").servers, [.production, .local])
        XCTAssertEqual(list("", build: .production, devState: "/tmp/state").chosen, .production)
    }

    func testAKeptListIsReadBackWithItsChosenServer() {
        var config = Config()
        config.set(servers: ServerList(servers: [.production, example], chosen: example))
        let read = ServerList.read(Config(text: config.text), builtIn: [.production, .local], build: .local)

        XCTAssertEqual(read.servers, [.production, example])
        XCTAssertEqual(read.chosen, example)
        XCTAssertEqual(read.servers(build: .local, environment: [:]), OpenspotServers(store: example.offer.store!, registry: "example.com", api: "https://api.example.com"))
    }

    func testTheChosenServerGivesEachAddressAndTheBuildFillsWhatItLacks() {
        let handles = ListedServer(address: "example.com", offer: ServerOffer(handles: "example.com"))
        let servers = ServerList(servers: [.production, handles], chosen: handles).servers(build: .production, environment: [:])

        XCTAssertEqual(servers, OpenspotServers(store: OpenspotServers.production.store, registry: "example.com", api: OpenspotServers.production.api))
    }

    func testTheEnvironmentWinsOverTheChosenServerForEachAddress() {
        let environment = ["OPENSPOT_RELAY": "ws://10.0.0.4:8787", "OPENSPOT_REGISTRIES": "a.test, b.test", "OPENSPOT_BLOSSOM": ""]
        let chosen = ServerList(servers: [.production, example], chosen: example)

        XCTAssertEqual(chosen.servers(build: .production, environment: environment), OpenspotServers(store: StoreAddress(relay: "ws://10.0.0.4:8787", blossom: "https://blossom.example.com"), registry: "a.test, b.test", api: "https://api.example.com"))
        XCTAssertEqual(chosen.registries(build: .production, environment: environment).defaults, ["a.test", "b.test"])
        XCTAssertEqual(OpenspotServer.line(in: environment), "OPENSPOT_RELAY sets the store's relay to ws://10.0.0.4:8787. OPENSPOT_REGISTRIES sets the handle registries to a.test, b.test.")
        XCTAssertNil(OpenspotServer.line(in: [:]))
    }

    func testEveryListedServerAddsItsStoreAndItsHandlesAfterTheChosenOnes() {
        let list = ServerList(servers: [.production, example, .local], chosen: example)

        XCTAssertEqual(list.stores(build: .production, environment: [:]).defaults, [example.offer.store!])
        XCTAssertEqual(list.stores(build: .production, environment: [:]).added, [OpenspotServers.production.store, OpenspotServers.local.store])
        XCTAssertEqual(list.registries(build: .production, environment: [:]).all, ["example.com", "openspot.sh", "localhost:8789"])
    }

    func testTheOldServerKeysBecomeTheChosenServer() {
        let old = list("relay-server = \"wss://relay.example.com\"\nblossom-server = \"https://blossom.example.com\"\nregistry-server = \"example.com\"\napi-server = \"https://api.example.com\"\n")

        XCTAssertEqual(old.servers.map(\.address), ["openspot.sh", "example.com"])
        XCTAssertEqual(old.chosen.offer, example.offer)
    }

    func testAnApiAddressThatAnEarlierBuildKeptWithNoSchemeIsReadAsHttpOnLocalhost() {
        let old = list("api-server = \"localhost:8792\"\n", build: .local, devState: "/tmp/state")
        let config = Config(text: "api-server = \"localhost:8792\"\n")

        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(old.chosen, .local)
        XCTAssertEqual(old.servers(build: .local, environment: [:]).api, "http://localhost:8792")
    }

    func testOldServerKeysThatNameABuiltInServerChooseIt() {
        let old = list("relay-server = \"ws://localhost:8787\"\nblossom-server = \"http://localhost:8788\"\nregistry-server = \"localhost:8789\"\n", build: .production, devState: "/tmp/state")

        XCTAssertEqual(old.servers, [.production, .local])
        XCTAssertEqual(old.chosen, .local)
    }

    func testTheOldStoresAndRegistriesBecomeServersThatAddThem() {
        let old = list("registries = [\"example.com\", \"openspot.sh\"]\n[[stores]]\nrelay = \"wss://relay.friends.test\"\nblossom = \"https://blossom.friends.test\"\n")

        XCTAssertEqual(old.servers, [
            .production,
            ListedServer(address: "relay.friends.test", offer: ServerOffer(store: StoreAddress(relay: "wss://relay.friends.test", blossom: "https://blossom.friends.test"))),
            ListedServer(address: "example.com", offer: ServerOffer(handles: "example.com"))
        ])
        XCTAssertEqual(old.chosen, .production)
    }

    func testKeepingTheListRemovesTheOldKeys() {
        var config = Config(text: "relay-server = \"wss://relay.example.com\"\nblossom-server = \"https://blossom.example.com\"\nregistries = [\"example.com\"]\n[[stores]]\nrelay = \"wss://relay.friends.test\"\nblossom = \"https://blossom.friends.test\"\n")
        let migrated = ServerList.read(config, builtIn: [.production], build: .production)
        config.set(servers: migrated)
        let text = config.text

        for key in ["relay-server", "blossom-server", "registries", "[[stores]]"] { XCTAssertFalse(text.contains(key), key) }
        XCTAssertEqual(ServerList.read(Config(text: text), builtIn: [.production], build: .production), migrated)
    }

    func testABuiltInServerIsRemovedAndChosenLikeAnyOther() throws {
        let list = ServerList(servers: [.production, .local, example], chosen: .production)
        let removed = try XCTUnwrap(list.removing("openspot.sh"))

        XCTAssertEqual(removed.servers, [.local, example])
        XCTAssertEqual(removed.chosen, .local)
        XCTAssertEqual(list.choosing("spots.example.com").chosen, example)
        XCTAssertNil(ServerList(servers: [example], chosen: example).removing("spots.example.com"))
        XCTAssertEqual(list.adding(ListedServer(address: "spots.example.com", offer: ServerOffer(handles: "example.com"))).servers.last?.offer, ServerOffer(handles: "example.com"))
    }
}
