@testable import OpenspotCore
import XCTest

final class GiftTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    func testAGiftGivesItsReaderTheTextItsTagsItsTimeAndWhoSealedIt() throws {
        let (door, channel) = try (AccountKey.random(), AccountKey.random())
        let gift = try Gift("Your code is 482913", tags: [["subject", "Sign in"]], from: door, to: channel.publicKey, at: date)
        let message = try Gift(event: NostrEvent(line: gift.event.line)).opened(by: channel)
        XCTAssertEqual(message.sender, door.publicKey)
        XCTAssertEqual(message.content, "Your code is 482913")
        XCTAssertEqual(message.value(of: "subject"), "Sign in")
        XCTAssertEqual(message.createdAt, 1_800_000_000)
    }

    func testTheOutsideShowsOnlyTheReaderAndTheEnd() throws {
        let (door, channel) = try (AccountKey.random(), AccountKey.random())
        let gift = try Gift("482913", tags: [["subject", "Sign in"]], from: door, to: channel.publicKey, at: date, expiration: date.addingTimeInterval(600))
        XCTAssertNotEqual(gift.event.publicKey, door.publicKey)
        XCTAssertEqual(gift.event.tags, [["p", channel.publicKey], ["expiration", "1800000600"]])
        XCTAssertEqual(gift.expiration, date.addingTimeInterval(600))
        XCTAssertLessThanOrEqual(gift.event.createdAt, 1_800_000_000)
    }

    func testAGiftOpensForNoOtherKey() throws {
        let gift = try Gift("482913", from: .random(), to: AccountKey.random().publicKey)
        XCTAssertThrowsError(try gift.opened(by: .random()))
    }

    func testAMessageThatNamesAnotherSenderThanItsSealIsRefused() throws {
        let (door, other, channel, outside) = try (AccountKey.random(), AccountKey.random(), AccountKey.random(), AccountKey.random())
        let message = NostrEvent(unsignedKind: 14, tags: [], content: "Hello", publicKey: door.publicKey, at: date)
        let seal = try NostrEvent.sign(kind: 13, tags: [], content: other.conversation(with: channel.publicKey).lock(message.unsignedLine), by: other)
        let gift = try NostrEvent.sign(kind: 1059, tags: [["p", channel.publicKey]], content: outside.conversation(with: channel.publicKey).lock(seal.line), by: outside)
        XCTAssertThrowsError(try Gift(event: gift).opened(by: channel))
    }

    func testAGiftOfADoorOpensOnTheMac() throws {
        let lines = try String(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/gifts.jsonl"), encoding: .utf8).split(separator: "\n")
        XCTAssertFalse(lines.isEmpty)
        for line in lines {
            let one = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
            let gift = try String(data: JSONSerialization.data(withJSONObject: XCTUnwrap(one["gift"])), encoding: .utf8)
            let key = try AccountKey(nsec: Bech32.encode("nsec", XCTUnwrap(Data(hex: XCTUnwrap(one["to"] as? String)))))
            let message = try Gift(event: NostrEvent(line: XCTUnwrap(gift))).opened(by: key)
            XCTAssertEqual(message.sender, one["from"] as? String)
            XCTAssertEqual(message.content, one["content"] as? String)
            XCTAssertEqual(message.value(of: "subject"), "Sign in")
        }
    }
}
