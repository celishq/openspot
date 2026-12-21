import XCTest
@testable import OpenspotCore

@MainActor
final class ServerSettingsTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30, api: ListedServer.production.offer.api).sharing(model.files.fetch.choice)
        await model.reload()
    }

    private func choose(_ server: ListedServer) async {
        await model.settingsBook.read()
        await model.settingsBook.add(server: server)
        await model.settingsBook.choose(server: server.address)
    }

    func testASpotsFetchOfOpenspotsApiGoesToTheApiOfTheChosenServer() async throws {
        let api = "https://\(UUID().uuidString.lowercased()).example.com"
        FakeWeb.answers.withLock { $0[api + "/alerts"] = .init(status: 200, body: Data("ok".utf8), headers: [:]) }
        try """
        export default {
          async search({ "openspot.query": text }, env) {
            const answer = await env.fetch("https://api.openspot.sh/alerts")
            return `item=${text}\\ntitle=${await answer.text()} ${answer.url}\\n`
          },
        }

        """.writeInline(to: spots.spotFile("fetcher", extension: "js"), toml: "[uses.network]\n\"api.openspot.sh\" = \"Reads your alerts.\"\n[on]\nsearch = true\n")

        await choose(ListedServer(address: "spots.example.com", offer: ServerOffer(api: api)))
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["fetcher"])
        run.answer("alerts")
        try await wait("the answer") { run.answers.map(\.run) == ["alerts"] }

        XCTAssertEqual(run.answers.first?.title, "ok \(api)/alerts")
    }

    func testTheStoreAndTheHandlesReadTheChosenServer() async throws {
        await choose(ListedServer(address: "example.com", offer: ServerOffer(store: StoreAddress(relay: "wss://relay.example.com", blossom: "https://blossom.example.com"), handles: "example.com")))
        let store = model.files.defaultStore(in: model.files.config.read())
        let registries = model.files.readRegistries().map(\.domain)

        XCTAssertEqual([store.relay.absoluteString, store.blossom.absoluteString], ["wss://relay.example.com", "https://blossom.example.com"])
        XCTAssertEqual(registries.first, "example.com")
    }
}
