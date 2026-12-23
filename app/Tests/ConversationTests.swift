import CryptoKit
@testable import OpenspotCore
import XCTest

final class ConversationTests: XCTestCase {
    private func cases(_ group: String, _ name: String) throws -> [[String: Any]] {
        let url = Repo.root.appendingPathComponent("app/Tests/Vectors/nip44.vectors.json")
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let groups = try XCTUnwrap(all["v2"] as? [String: [String: Any]])
        return try XCTUnwrap(groups[group]?[name] as? [[String: Any]])
    }

    private func text(_ one: [String: Any], _ name: String) throws -> String {
        try XCTUnwrap(one[name] as? String)
    }

    private func data(_ one: [String: Any], _ name: String) throws -> Data {
        try XCTUnwrap(Data(hex: text(one, name)))
    }

    private func hash(_ text: String) -> String {
        Data(SHA256.hash(data: Data(text.utf8))).hex
    }

    func testTheKeyOfTheTwoSidesIsThePublishedOne() throws {
        for one in try cases("valid", "get_conversation_key") {
            XCTAssertEqual(try Conversation(secret: data(one, "sec1"), publicKey: text(one, "pub2")).key.hex, try text(one, "conversation_key"))
        }
    }

    func testAKeyThatIsNotOneIsRefused() throws {
        for one in try cases("invalid", "get_conversation_key") {
            XCTAssertThrowsError(try Conversation(secret: data(one, "sec1"), publicKey: text(one, "pub2")), "\(one["note"] ?? "")")
        }
    }

    func testATextLocksToThePublishedPayloadAndOpens() throws {
        for one in try cases("valid", "encrypt_decrypt") {
            let conversation = try Conversation(key: data(one, "conversation_key"))
            XCTAssertEqual(try conversation.lock(text(one, "plaintext"), nonce: data(one, "nonce")), try text(one, "payload"))
            XCTAssertEqual(try conversation.open(text(one, "payload")), try text(one, "plaintext"))
        }
    }

    func testALongTextLocksToThePublishedPayload() throws {
        for one in try cases("valid", "encrypt_decrypt_long_msg") {
            let long = try String(repeating: text(one, "pattern"), count: XCTUnwrap(one["repeat"] as? Int))
            let payload = try Conversation(key: data(one, "conversation_key")).lock(long, nonce: data(one, "nonce"))
            XCTAssertEqual(hash(payload), try text(one, "payload_sha256"))
        }
    }

    func testATextOnEachSideOf64KBLocksToThePublishedPayload() throws {
        let conversation = try Conversation(key: XCTUnwrap(Data(hex: "c41c775356fd92eadc63ff5a0dc1da211b268cbea22316767095b2871ea1412d")))
        let nonce = Data(count: 31) + [1]
        let published = [
            65_535: "6d8c2810d1e870fbaa1f0a0937126cca837a15f9260e27060c331d70a3c0bc84",
            65_536: "b7b4edb36ba92e267d322d56d9aebc22e7fa96ff52e3c12adc07f07a43cbc616",
            65_537: "eeb7c7c5373894ea2c1547cfd3ccb15d5a0b2d619da852e5c79df792dcc9e435"
        ]
        for (length, sum) in published {
            let long = String(repeating: "a", count: length)
            let payload = try conversation.lock(long, nonce: nonce)
            XCTAssertEqual(hash(payload), sum)
            XCTAssertEqual(try conversation.open(payload), long)
        }
    }

    func testAChangedPayloadDoesNotOpen() throws {
        for one in try cases("invalid", "decrypt") {
            XCTAssertThrowsError(try Conversation(key: data(one, "conversation_key")).open(text(one, "payload")), "\(one["note"] ?? "")")
        }
    }

    func testAnEmptyTextIsRefused() throws {
        XCTAssertThrowsError(try AccountKey.random().conversation(with: AccountKey.random().publicKey).lock(""))
    }
}
