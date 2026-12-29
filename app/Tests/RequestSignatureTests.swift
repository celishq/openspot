import XCTest
@testable import OpenspotCore

final class RequestSignatureTests: XCTestCase {
    func testAHeaderSignsTheURLTheMethodAndTheHashOfTheBody() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql"))
        let header = try RequestSignature(key: DemoAccount.alice.key()).header(of: url, method: "post", body: Data("SELECT 1".utf8))

        XCTAssertTrue(header.hasPrefix("Nostr "))
        let line = try XCTUnwrap(Data(base64Encoded: String(header.dropFirst(6))).map { String(decoding: $0, as: UTF8.self) })
        let event = try NostrEvent(line: line)
        XCTAssertEqual(event.kind, 27235)
        XCTAssertEqual(event.content, "")
        XCTAssertEqual(event.tags.filter { $0.first != "nonce" }, [
            ["u", "https://openspot.sh/analytics/sql"], ["method", "POST"],
            ["payload", "e004ebd5b5532a4b85984a62f8ad48a81aa3460c1ca07701f386135d72cdecf5"]
        ])
        XCTAssertTrue(event.isAuthentic)
    }

    func testARequestWithNoBodyCarriesNoPayload() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql?day=1"))

        let event = try RequestSignature(key: DemoAccount.alice.key()).event(of: url, method: "GET", body: nil)

        XCTAssertEqual(event.tags.map(\.first), ["u", "method", "nonce"])
    }

    func testARequestCarriesTheChainOfItsAccountWhichKeepsItsIDWhenTheKeyIsReplaced() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/analytics/sql"))
        let words = DemoAccount.alice.words
        let first = RequestSignature(AccountRecord(key: try AccountKey(words: words)))
        let replaced = RequestSignature(AccountRecord(key: try AccountKey(words: words, index: 1)))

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

        let event = try RequestSignature(AccountRecord(key: key)).event(of: url, method: "GET", body: nil)

        XCTAssertEqual(event.tags.map(\.first), ["u", "method", "nonce"])
    }

    func testTwoRequestsOfOneMomentDiffer() throws {
        let url = try XCTUnwrap(URL(string: "https://openspot.sh/spots/cups"))
        let signature = try RequestSignature(key: DemoAccount.alice.key())
        let now = Date()

        let ids = try (0..<2).map { _ in try signature.event(of: url, method: "POST", body: Data("arg=add".utf8), at: now).id }

        XCTAssertNotEqual(ids[0], ids[1])
    }
}
