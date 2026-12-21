import XCTest
@testable import OpenspotCore

@MainActor
final class ServerSettingsTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30, servers: .production).sharing(model.files.fetch.choice)
        await model.reload()
    }

    private func set(_ key: String, to value: String?) async throws -> CommandAnswer {
        try await XCTUnwrap(model.runs.api).answer(SettingCall.setting(ReservedSetting.appSpot, key, to: value), as: "setting set")
    }

    func testASpotsFetchOfOpenspotsApiGoesToTheApiServerOfSettings() async throws {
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

        let answer = try await set("api-server", to: api)
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["fetcher"])
        run.answer("alerts")
        try await wait("the answer") { run.answers.map(\.run) == ["alerts"] }

        XCTAssertEqual(answer.code, 0)
        XCTAssertEqual(run.answers.first?.title, "ok \(api)/alerts")
    }

    func testTheStoreAndTheHandlesReadTheServersOfSettingsAndTheirDefaultsWhenRemoved() async throws {
        _ = try await set("relay-server", to: "wss://relay.example.com")
        _ = try await set("blossom-server", to: "https://blossom.example.com")
        _ = try await set("registry-server", to: "example.com")
        let store = model.files.defaultStore(in: model.files.config.read())
        let registries = model.files.readRegistries().map(\.domain)
        for key in ["relay-server", "blossom-server", "registry-server"] { _ = try await set(key, to: nil) }

        XCTAssertEqual([store.relay.absoluteString, store.blossom.absoluteString], ["wss://relay.example.com", "https://blossom.example.com"])
        XCTAssertEqual(registries, ["example.com"])
        XCTAssertEqual(model.files.defaultStore(in: model.files.config.read()).relay.absoluteString, OpenspotServers.of().store.relay)
        XCTAssertEqual(OpenspotServer.allCases.compactMap(model.files.config.read().address(of:)), [])
    }

    func testAnAddressThatDoesNotFitItsServerIsRefusedAndNotKept() async throws {
        let answer = try await set("api-server", to: "ftp://api.example.com")

        XCTAssertNotEqual(answer.code, 0)
        XCTAssertEqual(answer.errors.split(separator: "\n").last, "`api-server` takes an https address, or an http address on localhost, such as `openspot setting set --spot openspot api-server https://api.example.com`.")
        XCTAssertNil(model.files.config.read().address(of: .api))
    }

    func testDeveloperSettingsShowEachServerWithTheAddressOfTheBuildUntilOneIsSet() async throws {
        _ = try await set("api-server", to: "https://api.example.com")
        await model.settingsBook.read()
        let rows = model.settingsBook.rows.rows(in: .developer).filter { $0.key.hasSuffix("-server") }

        XCTAssertEqual(rows.map(\.key), ["relay-server", "blossom-server", "registry-server", "api-server"])
        XCTAssertEqual(rows.map(\.default), [OpenspotServers.of().store.relay, OpenspotServers.of().store.blossom, OpenspotServers.of().registry, OpenspotServers.of().api])
        XCTAssertEqual(rows.map { model.settingsBook.value(of: $0).text }, [OpenspotServers.of().store.relay, OpenspotServers.of().store.blossom, OpenspotServers.of().registry, "https://api.example.com"])
    }
}
