import XCTest
@testable import OpenspotCore

final class HandleIndexTests: XCTestCase {
    private let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)

    override func setUp() {
        FakeWeb.answers.withLock { $0 = [:] }
        FakeWeb.asked.withLock { $0 = [] }
    }

    func testAClaimSendsAProfileThatTheCurrentKeySignedWithTheAccountEvents() async throws {
        let record = try AccountRecord(key: AccountKey(words: words), handle: "kolom")
        FakeWeb.answers.withLock { $0["https://handles.test/handles"] = .init(status: 201, body: Data("{}".utf8), headers: [:]) }

        try await HandleIndex(base: "https://handles.test", fetch: Fetch(configuration: FakeWeb.configuration)).claim(record)

        let request = try XCTUnwrap(FakeWeb.asked.withLock { $0.first })
        let body = try XCTUnwrap(request.httpBody ?? request.httpBodyStream.map { stream in
            stream.open()
            defer { stream.close() }
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable { let count = stream.read(&buffer, maxLength: buffer.count); if count <= 0 { break }; data.append(buffer, count: count) }
            return data
        })
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let profile = try NostrEvent(line: String(decoding: try JSONSerialization.data(withJSONObject: object["profile"] as Any), as: UTF8.self))
        XCTAssertTrue(profile.isAuthentic)
        XCTAssertEqual(profile.content, "{\"name\":\"kolom\"}")
        XCTAssertEqual(profile.value(of: "o"), record.account)
        XCTAssertEqual((object["account"] as? [Any])?.count, 1)
    }

    func testAHandleHeldByAnotherAccountSaysSo() async throws {
        let record = try AccountRecord(key: AccountKey(words: words), handle: "kolom")
        FakeWeb.answers.withLock { $0["https://handles.test/handles"] = .init(status: 409, body: Data(), headers: [:]) }

        do {
            try await HandleIndex(base: "https://handles.test", fetch: Fetch(configuration: FakeWeb.configuration)).claim(record)
            XCTFail("A taken handle is refused.")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, "Another account has @kolom. Pick another handle in Settings › Account.")
        }
    }

    func testTheIndexNamesTheHandleOfAnAccountOrNone() async throws {
        FakeWeb.answers.withLock {
            $0["https://handles.test/ids/a1"] = .init(status: 200, body: Data("{\"handle\":\"kolom\"}".utf8), headers: [:])
            $0["https://handles.test/ids/b2"] = .init(status: 404, body: Data(), headers: [:])
        }
        let index = HandleIndex(base: "https://handles.test", fetch: Fetch(configuration: FakeWeb.configuration))

        let found = await index.handle(of: "a1")
        let missing = await index.handle(of: "b2")

        XCTAssertEqual(found, "kolom")
        XCTAssertNil(missing)
    }
}
