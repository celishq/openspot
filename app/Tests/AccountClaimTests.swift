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

    private var key: AccountKey {
        get throws { try AccountPhrase(phrase).key() }
    }

    func testATakenHandleKeepsTheNewAccountWithNoHandle() async throws {
        answer("/ids/\(try id)", 404)
        answer("/handles", 409)

        do {
            try await account.keep(try key, handle: "kolom")
            XCTFail("A taken handle is refused.")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, "Another account has @kolom. Pick another handle.")
        }

        XCTAssertEqual(try store.record()?.key, try key)
        XCTAssertNil(try store.record()?.handle)
    }

    func testAnAccountMadeOfflineKeepsItsHandleUntilTheIndexTakesIt() async throws {
        answer("/handles", 0)

        try await account.keep(try key, handle: "kolom")

        let record = try XCTUnwrap(store.record())
        XCTAssertEqual(record.handle, "kolom")
        XCTAssertTrue(record.isUnclaimed)
        XCTAssertEqual(try account.status().isUnclaimed, true)

        answer("/ids/\(try id)", 404)
        answer("/handles", 201)
        try await account.refresh()

        XCTAssertEqual(try store.record()?.isUnclaimed, false)
    }

    func testARefusedRenameKeepsTheHandleThatTheIndexHolds() async throws {
        answer("/handles", 201)
        try await account.keep(try key, handle: "kolom")
        answer("/ids/\(try id)", 200, "{\"handle\":\"kolom\"}")
        answer("/handles", 429)

        let failure: Error? = await { do { try await account.name("anna"); return nil } catch { return error } }()

        XCTAssertEqual((failure as? SpotError)?.reason, "A handle can change once in 30 days. Try again later.")
        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(try store.record()?.isUnclaimed, false)
    }

    func testARefreshTakesTheNewerKeyThatTheIndexHolds() async throws {
        try await account.keep(try key, handle: nil)
        let words = try XCTUnwrap(try key.words)
        let chain = try AccountChain.derive(from: words, through: 1)
        answer("/ids/\(try id)", 200, "{\"account\":[\(chain.events.map(\.line).joined(separator: ","))]}")

        try await account.refresh()

        let record = try XCTUnwrap(store.record())
        XCTAssertEqual(record.key.index, 1)
        XCTAssertEqual(try record.chain(), chain)
    }

    func testARecordCarriesItsKeyHistoryToAnotherMac() throws {
        let words = try XCTUnwrap(try key.words)
        let chain = try AccountChain.derive(from: words, through: 0).rotated(to: AccountKey(words: words, index: 1), vouching: ["a1"])
        let record = AccountRecord(key: try AccountKey(words: words, index: 1), history: chain.events)

        let synced = try XCTUnwrap(try AccountRecord(lines: record.lines))

        XCTAssertEqual(try synced.chain(), chain)
        XCTAssertNotEqual(try AccountChain.derive(from: words, through: 1), chain)
    }

    func testASignInWithNoHandleTakesTheHandleThatTheIndexHolds() async throws {
        answer("/ids/\(try id)", 200, "{\"handle\":\"kolom\"}")

        try await account.signIn(AccountPhrase(phrase), signed: "old")

        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(claims, 0)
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
