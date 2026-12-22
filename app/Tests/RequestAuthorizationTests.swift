import XCTest
@testable import OpenspotCore

final class RequestAuthorizationTests: XCTestCase {
    func testAHeaderSignsTheURLTheMethodAndTheHashOfTheBody() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql"))
        let header = try RequestAuthorization(key: DemoAccount.alice.key()).header(of: url, method: "post", body: Data("SELECT 1".utf8))

        XCTAssertTrue(header.hasPrefix("Nostr "))
        let line = try XCTUnwrap(Data(base64Encoded: String(header.dropFirst(6))).map { String(decoding: $0, as: UTF8.self) })
        let event = try NostrEvent(line: line)
        XCTAssertEqual(event.kind, 27235)
        XCTAssertEqual(event.content, "")
        XCTAssertEqual(event.tags, [
            ["u", "https://openspot.sh/analytics/sql"], ["method", "POST"],
            ["payload", "e004ebd5b5532a4b85984a62f8ad48a81aa3460c1ca07701f386135d72cdecf5"]
        ])
        XCTAssertTrue(event.isAuthentic)
    }

    func testARequestWithNoBodyCarriesNoPayload() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql?day=1"))

        let event = try RequestAuthorization(key: DemoAccount.alice.key()).event(of: url, method: "GET", body: nil)

        XCTAssertEqual(event.tags, [["u", "https://openspot.sh/analytics/sql?day=1"], ["method", "GET"]])
    }

    func testARequestCarriesTheChainOfItsAccountWhichKeepsItsIDWhenTheKeyIsReplaced() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql"))
        let words = DemoAccount.alice.words
        let first = RequestAuthorization(AccountRecord(key: try AccountKey(words: words)))
        let replaced = RequestAuthorization(AccountRecord(key: try AccountKey(words: words, index: 1)))

        let accounts = try [first, replaced].map { signature in
            let event = try signature.event(of: url, method: "GET", body: nil)
            let tag = try XCTUnwrap(event.tags.first { $0.first == "account" })
            let chain = try AccountChain(events: tag.dropFirst().map { try NostrEvent(line: $0) })
            XCTAssertEqual(chain.current, event.publicKey)
            return chain
        }

        XCTAssertEqual(accounts.map(\.events.count), [1, 2])
        XCTAssertEqual(accounts[0].id, accounts[1].id)
    }

    func testARequestOfAKeyWithNoWordsCarriesNoAccount() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql"))
        let key = try AccountKey(nsec: DemoAccount.alice.key().nsec)

        let event = try RequestAuthorization(AccountRecord(key: key)).event(of: url, method: "GET", body: nil)

        XCTAssertEqual(event.tags.map(\.first), ["u", "method"])
    }
}
