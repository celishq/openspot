import XCTest
@testable import OpenspotCore

final class BlossomTests: XCTestCase {
    func testOneUploadEventNamesEachFileAndExpiresSoon() throws {
        let key = try DemoAccount.alice.key()
        let files = [Data("one".utf8), Data("two".utf8)]

        let header = try Blossom.authorization(of: files.map(FileHash.hex(of:)), by: key, at: Date(timeIntervalSince1970: 1_000))

        XCTAssertTrue(header.hasPrefix("Nostr "))
        let line = try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count))).map { String(decoding: $0, as: UTF8.self) })
        let event = try NostrEvent(line: line)
        XCTAssertTrue(event.isAuthentic)
        XCTAssertEqual(event.kind, 24242)
        XCTAssertEqual(event.value(of: "t"), "upload")
        XCTAssertEqual(event.tags.filter { $0.first == "x" }.map { $0[1] }, files.map(FileHash.hex(of:)))
        XCTAssertEqual(event.value(of: "expiration"), "1300")
    }

    func testABlobAddressIsTheServerAndTheSha256() throws {
        let server = Blossom(url: try XCTUnwrap(URL(string: "http://localhost:8788")))

        XCTAssertEqual(server.address(of: "ab12").absoluteString, "http://localhost:8788/ab12")
        XCTAssertEqual(server.uploads.absoluteString, "http://localhost:8788/upload")
    }
}
