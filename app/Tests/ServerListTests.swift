@testable import OpenspotCore
import XCTest

final class ServerListTests: XCTestCase {
    private let example = ListedServer(address: "spots.example.com", offer: ServerOffer(store: StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com"), handles: "example.com", api: "https://api.example.com"))

    private func list(_ text: String, choice: String = "production", devState: String? = nil) -> ServerList {
        ServerList.read(Config(text: text), builtIn: .builtIn(devState: devState, choice: choice))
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

    func testABuildWithADevStateAndNoChoiceTalksToTheLocalServers() {
        XCTAssertEqual(ServerList.builtIn(devState: "/tmp/state", choice: nil).chosen, .local)
        XCTAssertEqual(ServerList.builtIn(devState: "/tmp/state", choice: "").chosen, .local)
    }

    func testABuildWithNoDevStateAndNoChoiceTalksToProduction() {
        XCTAssertEqual(ServerList.builtIn(devState: nil, choice: nil).chosen, .production)
    }

    func testTheChoiceOfTheBuildWinsOverItsDevState() {
        XCTAssertEqual(ServerList.builtIn(devState: "/tmp/state", choice: "production").chosen, .production)
        XCTAssertEqual(ServerList.builtIn(devState: nil, choice: "local").chosen, .local)
    }

    func testAReleaseListsOpenspotShAndADebugBuildAlsoTheLocalServer() {
        XCTAssertEqual(list("").servers, [.production])
        XCTAssertEqual(list("").chosen, .production)
        XCTAssertEqual(list("", choice: "local", devState: "/tmp/state").servers, [.production, .local])
        XCTAssertEqual(list("", choice: "local", devState: "/tmp/state").chosen, .local)
        XCTAssertEqual(list("", choice: "production", devState: "/tmp/state").servers, [.production, .local])
        XCTAssertEqual(list("", choice: "production", devState: "/tmp/state").chosen, .production)
    }

    func testAKeptListIsReadBackWithItsChosenServer() {
        var config = Config()
        config.set(servers: ServerList(servers: [.production, example], chosen: example))
        let read = ServerList.read(Config(text: config.text), builtIn: ServerList(servers: [.production, .local], chosen: .local))

        XCTAssertTrue(config.text.contains("store = { blossom = \"https://blossom.example.com\", relay = \"wss://relay.example.com\" }"), config.text)
        XCTAssertEqual(read.servers, [.production, example])
        XCTAssertEqual(read.chosen, example)
        XCTAssertEqual(read.offer(build: ListedServer.local.offer, environment: [:]), ServerOffer(store: example.offer.store!, handles: "example.com", api: "https://api.example.com"))
    }

    func testTheChosenServerGivesEachAddressAndTheBuildFillsWhatItLacks() {
        let handles = ListedServer(address: "example.com", offer: ServerOffer(handles: "example.com"))
        let servers = ServerList(servers: [.production, handles], chosen: handles).offer(build: ListedServer.production.offer, environment: [:])

        XCTAssertEqual(servers, ServerOffer(store: ListedServer.production.offer.store, handles: "example.com", api: ListedServer.production.offer.api))
    }

    func testTheEnvironmentWinsOverTheChosenServerForEachAddress() {
        let environment = ["OPENSPOT_RELAY": "ws://10.0.0.4:8787", "OPENSPOT_REGISTRIES": "a.test, b.test", "OPENSPOT_BLOSSOM": ""]
        let chosen = ServerList(servers: [.production, example], chosen: example)

        XCTAssertEqual(chosen.offer(build: ListedServer.production.offer, environment: environment), ServerOffer(store: StoreAddress(relay: "ws://10.0.0.4:8787", blossom: "https://blossom.example.com"), handles: "a.test, b.test", api: "https://api.example.com"))
        XCTAssertEqual(chosen.registries(build: ListedServer.production.offer, environment: environment).defaults, ["a.test", "b.test"])
        XCTAssertEqual(OpenspotServer.line(in: environment), "OPENSPOT_RELAY sets the store's relay to ws://10.0.0.4:8787. OPENSPOT_REGISTRIES sets the handle registries to a.test, b.test.")
        XCTAssertNil(OpenspotServer.line(in: [:]))
    }

    func testEveryListedServerAddsItsStoreAndItsHandlesAfterTheChosenOnes() {
        let list = ServerList(servers: [.production, example, .local], chosen: example)

        XCTAssertEqual(list.stores(build: ListedServer.production.offer, environment: [:]).defaults, [example.offer.store!])
        XCTAssertEqual(list.stores(build: ListedServer.production.offer, environment: [:]).added, [ListedServer.production.offer.store, ListedServer.local.offer.store])
        XCTAssertEqual(list.registries(build: ListedServer.production.offer, environment: [:]).all, ["example.com", "openspot.sh", "localhost:8789"])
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

    func testTheOldDefaultStoreBecomesTheChosenServer() {
        let old = list("[[stores]]\nrelay = \"wss://relay.friends.test\"\nblossom = \"https://blossom.friends.test\"\ndefault = true\n")
        let builtIn = list("[[stores]]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\ndefault = true\n", devState: "/tmp/state")

        XCTAssertEqual(old.servers.map(\.address), ["openspot.sh", "relay.friends.test"])
        XCTAssertEqual(old.chosen.offer, ServerOffer(store: StoreAddress(relay: "wss://relay.friends.test", blossom: "https://blossom.friends.test")))
        XCTAssertEqual(builtIn.servers, [.production, .local])
        XCTAssertEqual(builtIn.chosen, .local)
    }

    func testKeepingTheListRemovesTheOldKeys() {
        var config = Config(text: "registries = [\"example.com\"]\n[[stores]]\nrelay = \"wss://relay.friends.test\"\nblossom = \"https://blossom.friends.test\"\ndefault = true\n")
        let migrated = ServerList.read(config, builtIn: ServerList(servers: [.production], chosen: .production))
        config.set(servers: migrated)
        let text = config.text

        for key in ["registries", "[[stores]]"] { XCTAssertFalse(text.contains(key), key) }
        XCTAssertEqual(ServerList.read(Config(text: text), builtIn: ServerList(servers: [.production], chosen: .production)), migrated)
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
