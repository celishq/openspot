import XCTest
@testable import OpenspotCore

@MainActor
final class ServerSettingsTests: PanelCase {
    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_RELAY": "ws://relay.test", "OPENSPOT_REGISTRIES": "handles.test"]) { _, given in given }
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30, api: OpenspotServers.production.api).sharing(model.files.fetch.choice)
        await model.reload()
    }

    private var book: SettingsBook {
        model.settingsBook
    }

    private func row(_ key: String) async throws -> SettingRow {
        await book.read()
        return try XCTUnwrap(book.rows.row("openspot/\(key)"))
    }

    func testARowFromTheEnvironmentNamesItsVariableAndTheOthersDoNot() async throws {
        let registries = book.entries(of: try await row("registries"))
        let stores = book.entries(of: try await row("stores"))
        let alerts = book.entries(of: try await row("channels-server"))

        XCTAssertEqual(registries.map(\.text), ["handles.test"])
        XCTAssertEqual(registries.map(\.setBy), ["Set by OPENSPOT_REGISTRIES"])
        XCTAssertEqual(stores.first?.title, "ws://relay.test")
        XCTAssertEqual(stores.map(\.setBy), ["Set by OPENSPOT_RELAY"])
        XCTAssertEqual(alerts.map(\.setBy), [nil])
    }

    func testUseKeepsYourChannelsServerAndResetGoesBackToTheBuilds() async throws {
        let before = book.entries(of: try await row("channels-server"))

        await book.add("localhost:8792", to: try await row("channels-server"))
        let local = book.entries(of: try await row("channels-server"))
        let reached = model.files.fetch.choice.api
        await book.add("api.example.com", to: try await row("channels-server"))
        let own = book.entries(of: try await row("channels-server"))
        await book.remove("https://api.example.com", from: try await row("channels-server"))
        let after = book.entries(of: try await row("channels-server"))

        XCTAssertEqual(before.map(\.text), [OpenspotServers.test.api])
        XCTAssertEqual(before.map(\.isDefault), [true])
        XCTAssertEqual(local.map(\.text), ["http://localhost:8792"])
        XCTAssertEqual(reached, "http://localhost:8792")
        XCTAssertEqual(own.map(\.text), ["https://api.example.com"])
        XCTAssertEqual(own.map(\.isDefault), [false])
        XCTAssertEqual(after, before)
        XCTAssertEqual(model.files.config.read().channelsServer, nil)
        XCTAssertEqual(model.files.fetch.choice.api, OpenspotServers.test.api)
    }

    func testASpotsFetchOfOpenspotsApiGoesToYourChannelsServer() async throws {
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

        await book.add(api, to: try await row("channels-server"))
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["fetcher"])
        run.answer("alerts")
        try await wait("the answer") { run.answers.map(\.run) == ["alerts"] }

        XCTAssertEqual(run.answers.first?.title, "ok \(api)/alerts")
    }
}
