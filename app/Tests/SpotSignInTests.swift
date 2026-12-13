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

    private func asked(_ url: String) -> URLRequest? {
        FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == url } }
    }

    func testASpotSignsInOnlyToAnHttpsHostItNames() throws {
        let spot = try spot("[sign-in]\n\"usage.test\" = \"Reads your usage.\"\n\"local.test:8790\" = \"\"\n")

        XCTAssertEqual(spot.signIns, ["usage.test": "Reads your usage.", "local.test:8790": ""])
        XCTAssertTrue(spot.signsIn(to: try XCTUnwrap(URL(string: "https://usage.test/analytics/sql?day=1"))))
        XCTAssertTrue(spot.signsIn(to: try XCTUnwrap(URL(string: "https://local.test:8790/sql"))))
        XCTAssertFalse(spot.signsIn(to: try XCTUnwrap(URL(string: "http://usage.test/analytics/sql"))))
        XCTAssertFalse(spot.signsIn(to: try XCTUnwrap(URL(string: "https://other.test/analytics/sql"))))
        XCTAssertFalse(spot.signsIn(to: try XCTUnwrap(URL(string: "https://usage.test.other.test/"))))
    }

    func testASignInThatNamesALinkInPlaceOfAHostIsAFault() throws {
        let url = folder.appendingPathComponent("usage.spot/usage.js")
        try "export default {}\n".writeInline(to: url, toml: "[sign-in]\n\"https://usage.test\" = \"Reads your usage.\"\n")

        XCTAssertThrowsError(try SpotFile(file: url, id: "usage")) { error in
            XCTAssertEqual((error as? SpotError)?.reason.contains("[sign-in] is a table of the hosts your spot signs in to"), true, "\(error)")
        }
    }

    func testAFetchToAHostItNamesCarriesTheSignatureOfTheAccountAndNoOtherFetchDoes() async throws {
        let key = try DemoAccount.alice.key()
        let env = SpotEnv(spot: try spot("[sign-in]\n\"usage.test\" = \"Reads your usage.\"\n"), cache: SpotCache(folder: folder), fetch: Fetch(configuration: FakeWeb.configuration)) { RequestSignIn(key: key) }
        for url in ["https://usage.test/analytics/sql", "https://other.test/analytics/sql", "https://usage.test/own"] {
            FakeWeb.answers.withLock { $0[url] = .init(status: 200, body: Data("rows".utf8), headers: [:]) }
        }

        _ = await env.fetch("https://usage.test/analytics/sql", method: "post", headers: [:], body: "SELECT 1")
        _ = await env.fetch("https://other.test/analytics/sql", method: "POST", headers: [:], body: "SELECT 1")
        _ = await env.fetch("https://usage.test/own", method: "GET", headers: ["authorization": "Bearer own"], body: nil)

        let header = try XCTUnwrap(asked("https://usage.test/analytics/sql")?.value(forHTTPHeaderField: "Authorization"))
        let event = try NostrEvent(line: String(decoding: try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count)))), as: UTF8.self))
        XCTAssertEqual(event.publicKey, key.publicKey)
        XCTAssertEqual(event.value(of: "u"), "https://usage.test/analytics/sql")
        XCTAssertEqual(event.value(of: "method"), "POST")
        XCTAssertTrue(event.isAuthentic)
        XCTAssertNil(asked("https://other.test/analytics/sql")?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(asked("https://usage.test/own")?.value(forHTTPHeaderField: "Authorization"), "Bearer own")
    }
}
