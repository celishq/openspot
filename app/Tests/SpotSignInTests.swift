import XCTest
@testable import OpenspotCore

final class SpotSignInTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func spot(_ toml: String) throws -> Spot {
        let url = folder.appendingPathComponent("usage.spot/usage.js")
        try "export default {}\n".writeInline(to: url, toml: "uses = { network = '' }\n\(toml)")
        return try XCTUnwrap(SpotFile(file: url, id: "usage")?.spots.first)
    }

    private func host(_ text: String) throws -> SignInHost {
        try XCTUnwrap(SignInHost(text: text))
    }

    private func asked(_ url: String) -> URLRequest? {
        FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == url } }
    }

    func testAHostIsANameWithItsPortAndAnHttpsLinkNamesItsHost() throws {
        XCTAssertEqual(SignInHost(text: "Usage.Test")?.text, "usage.test")
        XCTAssertEqual(SignInHost(text: "local.test:8790")?.text, "local.test:8790")
        XCTAssertNil(SignInHost(text: "https://usage.test"))
        XCTAssertNil(SignInHost(text: "usage"))
        XCTAssertEqual(SignInHost(url: try XCTUnwrap(URL(string: "https://usage.test/analytics/sql?day=1"))), try host("usage.test"))
        XCTAssertEqual(SignInHost(url: try XCTUnwrap(URL(string: "https://local.test:8790/sql"))), try host("local.test:8790"))
        XCTAssertNil(SignInHost(url: try XCTUnwrap(URL(string: "http://usage.test/analytics/sql"))))
    }

    func testASpotHoldsTheHostsOfItsSignInWithTheirReasons() throws {
        let spot = try spot("[sign-in]\n\"usage.test\" = \"Reads your usage.\"\n\"local.test:8790\" = \"\"\n")

        XCTAssertEqual(spot.signInHosts, [try host("usage.test"): "Reads your usage.", try host("local.test:8790"): ""])
    }

    func testASignInThatNamesALinkInPlaceOfAHostIsAFault() throws {
        let url = folder.appendingPathComponent("usage.spot/usage.js")
        try "export default {}\n".writeInline(to: url, toml: "[sign-in]\n\"https://usage.test\" = \"Reads your usage.\"\n")

        XCTAssertThrowsError(try SpotFile(file: url, id: "usage")) { error in
            XCTAssertEqual((error as? SpotError)?.reason.contains("[sign-in] is a table of the hosts your spot signs in to"), true, "\(error)")
        }
    }

    func testThePolicySignsOnlyAnHttpsLinkToAHostItNamesThatCarriesNoAuthorization() async throws {
        let key = try DemoAccount.alice.key()
        let policy = SignInPolicy(reach: .hosts([try host("usage.test")])) { _ in key }
        let url = try XCTUnwrap(URL(string: "https://usage.test/analytics/sql"))

        let signed = try await policy.signed(["Accept": "json"], to: url, method: "post", body: Data("SELECT 1".utf8))

        XCTAssertEqual(signed["Accept"], "json")
        let header = try XCTUnwrap(signed["Authorization"])
        let event = try NostrEvent(line: String(decoding: try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count)))), as: UTF8.self))
        XCTAssertEqual(event.publicKey, key.publicKey)
        XCTAssertEqual(event.value(of: "u"), "https://usage.test/analytics/sql")
        XCTAssertEqual(event.value(of: "method"), "POST")
        XCTAssertTrue(event.isAuthentic)
        let other = try await policy.signed([:], to: try XCTUnwrap(URL(string: "https://other.test/")), method: "GET", body: nil)
        let plain = try await policy.signed([:], to: try XCTUnwrap(URL(string: "http://usage.test/")), method: "GET", body: nil)
        let own = try await policy.signed(["authorization": "Bearer own"], to: url, method: "GET", body: nil)
        XCTAssertEqual(other, [:])
        XCTAssertEqual(plain, [:])
        XCTAssertEqual(own, ["authorization": "Bearer own"])
    }

    func testAFetchToAHostItNamesCarriesTheSignatureAndFailsWithNoAccountInPlaceOfGoingUnsigned() async throws {
        let key = try DemoAccount.alice.key()
        let spot = try spot("[sign-in]\n\"usage.test\" = \"Reads your usage.\"\n")
        let hosts = Set(spot.signInHosts.keys)
        let signed = SpotEnv(spot: spot, cache: SpotCache(folder: folder), fetch: Fetch(configuration: FakeWeb.configuration), signIn: SignInPolicy(reach: .hosts(hosts)) { _ in key })
        let signedOut = SpotEnv(spot: spot, cache: SpotCache(folder: folder), fetch: Fetch(configuration: FakeWeb.configuration), signIn: SignInPolicy(reach: .hosts(hosts)) { _ in nil })
        FakeWeb.answers.withLock { $0["https://usage.test/analytics/sql"] = .init(status: 200, body: Data("rows".utf8), headers: [:]) }

        _ = await signed.fetch("https://usage.test/analytics/sql", method: "POST", headers: [:], body: "SELECT 1")
        let refused = await signedOut.fetch("https://usage.test/analytics/sql", method: "POST", headers: [:], body: "SELECT 2")

        XCTAssertTrue(asked("https://usage.test/analytics/sql")?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
        guard case .failed(.unavailable, let reason) = refused else { return XCTFail("\(refused)") }
        XCTAssertTrue(reason.contains("no account to sign in to usage.test"), reason)
    }
}
