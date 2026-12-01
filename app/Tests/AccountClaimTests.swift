import XCTest
@testable import OpenspotCore

final class AccountClaimTests: XCTestCase {
    private let base = "https://claims.test"
    private let phrase = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"
    private var folder: URL!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        FakeWeb.answers.withLock { $0 = $0.filter { !$0.key.hasPrefix(base) } }
        FakeWeb.asked.withLock { $0 = [] }
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var store: AccountStore {
        AccountStore.standard(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, devState: nil)
    }

    private var index: HandleIndex {
        HandleIndex(base: base, fetch: Fetch(configuration: FakeWeb.configuration))
    }

    private var account: Account {
        Account(store: store, allows: { _ in true }, handles: index)
    }

    private var id: String {
        get throws { try XCTUnwrap(AccountPhrase(phrase).key().account) }
    }

    private func answer(_ path: String, _ status: Int, _ body: String = "{}") {
        FakeWeb.answers.withLock { $0[base + path] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private var claims: Int {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == base + "/handles" && $0.httpMethod == "POST" }.count }
    }

    func testATakenHandleKeepsNoNewAccount() async throws {
        answer("/handles", 409)

        do {
            try await account.make(handle: "kolom")
            XCTFail("A taken handle is refused.")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, "Another account has @kolom. Pick another handle.")
        }

        XCTAssertNil(try store.record())
    }

    func testAnAccountMadeOfflineKeepsItsHandleUntilTheIndexTakesIt() async throws {
        answer("/handles", 0)

        try await account.make(handle: "kolom")

        let record = try XCTUnwrap(store.record())
        XCTAssertEqual(record.handle, "kolom")
        XCTAssertTrue(record.isUnclaimed)

        answer("/handles", 201)
        try await account.claimAgain()

        XCTAssertEqual(try store.record()?.isUnclaimed, false)
    }

    func testASignInTakesTheHandleThatTheIndexHoldsWithNoNewClaim() async throws {
        answer("/ids/\(try id)", 200, "{\"handle\":\"kolom\"}")

        let handle = await account.handle(of: AccountPhrase(phrase))
        try await account.signIn(AccountPhrase(phrase), handle: handle)

        XCTAssertEqual(handle, "kolom")
        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(try store.record()?.isUnclaimed, false)
        XCTAssertEqual(claims, 0)
    }

    func testASignInTakesTheNewestKeyThatTheIndexKnows() async throws {
        let words = try XCTUnwrap(AccountPhrase(phrase).key().words)
        let chain = try AccountChain.derive(from: words, through: 1)
        answer("/ids/\(try id)", 200, "{\"handle\":\"kolom\",\"account\":[\(chain.events.map(\.line).joined(separator: ","))]}")

        let key = try await account.signIn(AccountPhrase(phrase), handle: "kolom")

        XCTAssertEqual(key.index, 1)
        XCTAssertEqual(try store.record()?.key.index, 1)
        XCTAssertEqual(claims, 0)
    }

    func testASignInWithAnotherHandleClaimsItAndSaysWhenItIsTaken() async throws {
        answer("/ids/\(try id)", 404)
        answer("/handles", 409)

        do {
            try await account.signIn(AccountPhrase(phrase), handle: "anna")
            XCTFail("A taken handle is refused.")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, "Another account has @anna. Pick another handle.")
        }

        XCTAssertNil(try store.record())
    }

    func testALookupThatGetsNoAnswerKeepsTheConfirmedHandle() async throws {
        let known = KnownHandles(url: folder)
        answer("/ids/a1", 200, "{\"handle\":\"kolom\"}")
        await known.refresh("a1", from: index)
        XCTAssertEqual(known.read("a1"), "kolom")

        answer("/ids/a1", 0)
        await known.refresh("a1", from: index)

        XCTAssertEqual(known.read("a1"), "kolom")
    }
}
