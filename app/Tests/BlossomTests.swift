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

    func testAnUploadTriesAgainWhenAnAnswerBreaksInTransit() async throws {
        let file = Data("one".utf8)
        let kept = LocalBlobServer.answer("200 OK", #"{"sha256":"\#(FileHash.hex(of: file))"}"#)
        let server = try LocalBlobServer(answers: [LocalBlobServer.broken, LocalBlobServer.broken, kept])
        defer { server.stop() }
        try await wait("the server listens", until: { server.url != nil })

        try await Blossom(url: XCTUnwrap(server.url), wait: 60, pause: 0).upload([file], by: DemoAccount.alice.key())

        XCTAssertEqual(server.calls, 3)
    }

    func testAnUploadGivesUpAfterThreeBrokenAnswers() async throws {
        let server = try LocalBlobServer(answers: [LocalBlobServer.broken])
        defer { server.stop() }
        try await wait("the server listens", until: { server.url != nil })
        let blossom = try Blossom(url: XCTUnwrap(server.url), wait: 60, pause: 0)

        do {
            try await blossom.upload([Data("one".utf8)], by: DemoAccount.alice.key())
            XCTFail("The upload passed")
        } catch {
            XCTAssertTrue("\(error)".contains("cannot be reached"), "\(error)")
        }
        XCTAssertEqual(server.calls, 3)
    }

    func testARefusedUploadIsNotSentAgain() async throws {
        let server = try LocalBlobServer(answers: [LocalBlobServer.answer("401 Unauthorized", #"{"error":"bad signature"}"#)])
        defer { server.stop() }
        try await wait("the server listens", until: { server.url != nil })
        let blossom = try Blossom(url: XCTUnwrap(server.url), wait: 60, pause: 0)

        do {
            try await blossom.upload([Data("one".utf8)], by: DemoAccount.alice.key())
            XCTFail("The upload passed")
        } catch {
            XCTAssertTrue("\(error)".contains("bad signature"), "\(error)")
        }
        XCTAssertEqual(server.calls, 1)
    }

    func testFilesReadOneAfterAnotherShareOneConnection() async throws {
        let server = try LocalBlobServer(answers: [LocalBlobServer.answer("200 OK", "file", closes: false)])
        defer { server.stop() }
        try await wait("the server listens", until: { server.url != nil })
        let url = try XCTUnwrap(server.url)

        for name in ["one", "two", "three"] {
            let data = try await Blossom(url: url, wait: 60, pause: 0).blob(name)
            XCTAssertEqual(data, Data("file".utf8))
        }

        XCTAssertEqual(server.calls, 3)
        XCTAssertEqual(server.connections, 1)
    }
}
