import XCTest
@testable import OpenspotCore

final class AuthorizationTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func spot(_ toml: String) throws -> Spot {
        let url = folder.appendingPathComponent("usage.spot/usage.js")
        try "export default {}\n".writeInline(to: url, toml: toml.contains("[uses.network]") ? toml : "uses = { network = '' }\n\(toml)")
        return try XCTUnwrap(SpotFile(file: url, id: "usage")?.spots.first)
    }

    private func host(_ text: String) throws -> AuthorizedHost {
        try XCTUnwrap(AuthorizedHost(text: text))
    }

    private func asked(_ url: String) -> URLRequest? {
        FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == url } }
    }

    func testAHostIsANameWithItsPortAndAnHttpsLinkNamesItsHost() throws {
        XCTAssertEqual(AuthorizedHost(text: "Usage.Test")?.text, "usage.test")
        XCTAssertEqual(AuthorizedHost(text: "local.test:8790")?.text, "local.test:8790")
        XCTAssertNil(AuthorizedHost(text: "https://usage.test"))
        XCTAssertNil(AuthorizedHost(text: "usage"))
        XCTAssertEqual(AuthorizedHost(url: try XCTUnwrap(URL(string: "https://usage.test/analytics/sql?day=1")), local: false), try host("usage.test"))
        XCTAssertEqual(AuthorizedHost(url: try XCTUnwrap(URL(string: "https://local.test:8790/sql")), local: false), try host("local.test:8790"))
        XCTAssertNil(AuthorizedHost(url: try XCTUnwrap(URL(string: "http://usage.test/analytics/sql")), local: false))
    }

    func testLocalhostWithItsPortIsAHostAndOnlyABuildOfLocalServersSignsToItOverHttp() async throws {
        let local = try host("localhost:8792")
        let url = try XCTUnwrap(URL(string: "http://localhost:8792/spots/cities"))
        let key = try DemoAccount.alice.key()
        let debug = Authorization(reach: .hosts([local], spot: "Cities"), local: true) { RequestAuthorization(key: key) }
        let release = Authorization(reach: .hosts([local], spot: "Cities"), local: false) { RequestAuthorization(key: key) }

        let header = try await debug.header(to: url, method: "POST", body: nil)

        XCTAssertEqual(local.text, "localhost:8792")
        XCTAssertNil(AuthorizedHost(text: "localhost"))
        XCTAssertTrue(header.hasPrefix("Nostr "))
        await assertRefusal(.notHttps(url.absoluteString)) { _ = try await release.header(to: url, method: "POST", body: nil) }
        await assertRefusal(.notHttps("http://usage.test/")) { _ = try await debug.header(to: try XCTUnwrap(URL(string: "http://usage.test/")), method: "GET", body: nil) }
    }

    func testASpotSignsToLocalhostOverHttpOnlyWhenTheApiItReachesIsOnLocalhost() async throws {
        let spot = try spot("[uses.network]\n\"localhost:8792\" = { authorize = true }\n")
        let url = try XCTUnwrap(URL(string: "http://localhost:8792/alerts"))
        let servers = { (api: String) in ServerChoice(api: api) }
        let local = Authorization(caller: spot, account: nil, servers: servers("http://localhost:8792"))
        let remote = Authorization(caller: spot, account: nil, servers: servers("https://api.example.com"))

        await assertRefusal(.noAccount(try host("localhost:8792"))) { _ = try await local.header(to: url, method: "GET", body: nil) }
        await assertRefusal(.notHttps(url.absoluteString)) { _ = try await remote.header(to: url, method: "GET", body: nil) }
    }

    func testASpotHoldsTheHostsItAuthorizesWithTheirReasons() throws {
        let spot = try spot("[uses.network]\n\"usage.test\" = { why = \"Reads your usage.\", authorize = true }\n\"local.test:8790\" = { authorize = true }\n\"plain.test\" = \"Reads the weather.\"\n")

        XCTAssertEqual(spot.authorizedHosts, [try host("usage.test"): "Reads your usage.", try host("local.test:8790"): ""])
        XCTAssertEqual(spot.listed[.network], ["usage.test": "Reads your usage.", "local.test:8790": "", "plain.test": "Reads the weather."])
        XCTAssertTrue(spot.uses.contains(.network))
    }

    func testTheOldAuthorizeTableSaysWhereItMoved() throws {
        let url = folder.appendingPathComponent("old.spot/old.js")
        try "export default {}\n".writeInline(to: url, toml: "[authorize]\n\"usage.test\" = \"Reads your usage.\"\n")

        XCTAssertThrowsError(try SpotFile(file: url, id: "old")) { error in
            XCTAssertEqual((error as? SpotError)?.reason.contains("[authorize] moved into [uses.network]"), true, "\(error)")
        }
    }

    func testAFetchToASiteTheSpotDoesntListIsRefused() async throws {
        let spot = try spot("[uses.network]\n\"usage.test\" = \"Reads your usage.\"\n")

        XCTAssertEqual(spot.siteRefusal("usage.test"), nil)
        XCTAssertEqual(spot.siteRefusal("other.test"), "Openspot keeps Usage from reaching other.test. Add it to [uses.network] in its spot.toml.")
    }

    func testAnAuthorizeTableThatNamesALinkInPlaceOfAHostIsAFault() throws {
        let url = folder.appendingPathComponent("usage.spot/usage.js")
        try "export default {}\n".writeInline(to: url, toml: "[uses.network]\n\"https://usage.test\" = { why = \"Reads your usage.\", authorize = true }\n")

        XCTAssertThrowsError(try SpotFile(file: url, id: "usage")) { error in
            XCTAssertEqual((error as? SpotError)?.reason.contains("[uses.network] is a table of the sites your spot reaches"), true, "\(error)")
        }
    }

    func testTheAuthorizationSignsOnlyAnHttpsLinkToAHostItNamesAndSaysWhyItRefuses() async throws {
        let key = try DemoAccount.alice.key()
        let policy = Authorization(reach: .hosts([try host("usage.test")], spot: "Usage"), local: false) { RequestAuthorization(key: key) }
        let signedOut = Authorization(reach: .hosts([try host("usage.test")], spot: "Usage"), local: false) { nil }
        let url = try XCTUnwrap(URL(string: "https://usage.test/analytics/sql"))

        let header = try await policy.header(to: url, method: "post", body: Data("SELECT 1".utf8))

        let event = try NostrEvent(line: String(decoding: try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count)))), as: UTF8.self))
        XCTAssertEqual(event.publicKey, key.publicKey)
        XCTAssertEqual(event.value(of: "u"), "https://usage.test/analytics/sql")
        XCTAssertEqual(event.value(of: "method"), "POST")
        XCTAssertTrue(event.isAuthentic)
        await assertRefusal(.undeclared(try host("other.test"), spot: "Usage")) { _ = try await policy.header(to: try XCTUnwrap(URL(string: "https://other.test/")), method: "GET", body: nil) }
        await assertRefusal(.notHttps("http://usage.test/")) { _ = try await policy.header(to: try XCTUnwrap(URL(string: "http://usage.test/")), method: "GET", body: nil) }
        await assertRefusal(.noAccount(try host("usage.test"))) { _ = try await signedOut.header(to: url, method: "GET", body: nil) }
    }

    private func assertRefusal(_ expected: AuthorizationRefusal, _ work: () async throws -> Void) async {
        do {
            try await work()
            XCTFail("no refusal, expected \(expected)")
        } catch {
            XCTAssertEqual(error as? AuthorizationRefusal, expected)
        }
    }

    func testAFetchIsSignedOnlyWhenTheSpotAsksAndARefusalHasItsOwnCause() async throws {
        let key = try DemoAccount.alice.key()
        let spot = try spot("[uses.network]\n\"usage.test\" = { why = \"Reads your usage.\", authorize = true }\n\"other.test\" = \"Reads others.\"\n")
        let hosts = Set(spot.authorizedHosts.keys)
        let env = SpotEnv(spot: spot, cache: SpotCache(folder: folder), fetch: Fetch(configuration: FakeWeb.configuration), authorization: Authorization(reach: .hosts(hosts, spot: spot.name), local: false) { RequestAuthorization(key: key) })
        let signedOut = SpotEnv(spot: spot, cache: SpotCache(folder: folder), fetch: Fetch(configuration: FakeWeb.configuration), authorization: Authorization(reach: .hosts(hosts, spot: spot.name), local: false) { nil })
        for url in ["https://usage.test/signed", "https://usage.test/plain", "https://usage.test/cased"] {
            FakeWeb.answers.withLock { $0[url] = .init(status: 200, body: Data("rows".utf8), headers: [:]) }
        }

        _ = await env.fetch("https://usage.test/signed", method: "POST", headers: [:], body: "SELECT 1", authorize: true)
        _ = await env.fetch("https://usage.test/plain", method: "POST", headers: [:], body: "SELECT 1")
        _ = await env.fetch("https://usage.test/cased", method: "POST", headers: ["authorization": "Bearer spot"], body: "SELECT 1", authorize: true)
        let plainHttp = await env.fetch("http://usage.test/", method: "GET", headers: [:], body: nil, authorize: true)
        let undeclared = await env.fetch("https://other.test/", method: "GET", headers: [:], body: nil, authorize: true)
        let refused = await signedOut.fetch("https://usage.test/signed", method: "POST", headers: [:], body: "SELECT 2", authorize: true)

        XCTAssertTrue(asked("https://usage.test/signed")?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
        XCTAssertNil(asked("https://usage.test/plain")?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(asked("https://usage.test/cased")?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
        XCTAssertEqual(plainHttp, .failed(.refused, "Openspot authorizes only to an https link: http://usage.test/."))
        XCTAssertEqual(undeclared, .failed(.refused, "Usage doesn't sign to other.test. Give it \"other.test\" = { why = \"…\", authorize = true } in its [uses.network]."))
        XCTAssertEqual(refused, .failed(.noAccount, "Openspot has no account to authorize to usage.test with. Make one in Settings."))
    }

    func testASignatureReplacesTheSpotsAuthorizationInAnyCase() {
        let signed = Fetch.headers(["authorization": "Bearer spot", "AUTHORIZATION": "Bearer two", "Accept": "text/plain"], signedWith: "Nostr e30=")

        XCTAssertEqual(signed, ["Authorization": "Nostr e30=", "Accept": "text/plain"])
    }
}
