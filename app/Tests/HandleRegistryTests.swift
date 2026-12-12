import XCTest
@testable import OpenspotCore

final class HandleRegistryTests: XCTestCase {
    private let domain = "registry.test"
    private let phrase = DemoAccount.alice.phrase
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder().appendingPathComponent("registry", isDirectory: true)
        FakeWeb.answers.withLock { $0 = $0.filter { !$0.key.contains(domain) } }
        FakeWeb.asked.withLock { $0 = $0.filter { $0.url?.host() != domain } }
    }

    private var registry: HandleRegistry {
        HandleRegistry(domain: domain, fetch: Fetch(configuration: FakeWeb.configuration))
    }

    private var store: AccountStore {
        AccountStore.standard(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, devState: nil)
    }

    private var account: Account {
        Account(store: store, allows: { _ in true }, registries: { [registry] in [registry] })
    }

    private var words: [String] {
        phrase.split(separator: " ").map(String.init)
    }

    private func chain(through index: Int) throws -> AccountChain {
        try AccountChain.derive(from: words, through: index)
    }

    private func answer(_ query: String, _ status: Int, _ body: String = "{}") {
        FakeWeb.answers.withLock { $0["https://\(domain)/.well-known/nostr.json?\(query)"] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func entry(_ name: String, _ chain: AccountChain, key: String? = nil) -> String {
        "{\"names\":{\"\(name)\":\"\(key ?? chain.current)\"},\"accounts\":{\"\(name)\":[\(chain.events.map(\.line).joined(separator: ","))]}}"
    }

    private var asked: [URLRequest] {
        FakeWeb.asked.withLock { $0.filter { $0.url?.host() == domain } }
    }

    func testAHandleNamesItsRegistryOrTakesTheFirstOne() {
        XCTAssertEqual(AccountHandle("tony@openspot.sh")?.text, "tony@openspot.sh")
        XCTAssertEqual(AccountHandle("tony", domain: "openspot.sh")?.text, "tony@openspot.sh")
        XCTAssertEqual(AccountHandle("tony")?.text, "tony")
        XCTAssertNil(AccountHandle("tony@nodot"))
        XCTAssertNil(AccountHandle("T@openspot.sh"))
        XCTAssertEqual(AccountHandle("tony", domain: "localhost:8789")?.text, "tony@localhost:8789")
        XCTAssertNil(AccountHandle("tony@example.com:8789"))
    }

    func testALocalRegistryIsAskedOverHTTP() async {
        let local = HandleRegistry(domain: "localhost:8789", fetch: Fetch(configuration: FakeWeb.configuration))
        FakeWeb.answers.withLock { $0["http://localhost:8789/.well-known/nostr.json?name=tony"] = .init(status: 404, body: Data("{}".utf8), headers: [:]) }

        let answer = await local.entry(named: "tony")

        XCTAssertEqual(answer, .none)
    }

    func testAnEntryNamesTheHandleWithItsDomainAndTheAccountThatHoldsItsKey() async throws {
        let first = try chain(through: 0).current
        let chain = try chain(through: 1)
        answer("name=tony", 200, entry("tony", chain))
        answer("name=anna", 200, entry("anna", chain, key: first))
        answer("name=none", 404)
        answer("name=down", 0)

        let tony = await registry.entry(named: "tony")
        let anna = await registry.entry(named: "anna")
        let none = await registry.entry(named: "none")
        let down = await registry.entry(named: "down")

        XCTAssertEqual(tony, .entry(handle: "tony@\(domain)", chain: chain))
        XCTAssertEqual(anna, .entry(handle: "anna@\(domain)", chain: nil))
        XCTAssertEqual(none, .none)
        XCTAssertEqual(down, .unreachable)
    }

    func testAKnownHandleIsConfirmedOnlyByItsOwnRegistryAndAnAnswerKeepsIt() async throws {
        let chain = try chain(through: 0)
        let known = KnownHandles(url: folder)
        answer("name=tony", 200, entry("tony", chain))

        await known.refresh(chain.id, handle: "tony@\(domain)", from: [registry])
        XCTAssertEqual(known.read(chain.id), "tony@\(domain)")

        answer("name=tony", 0)
        await known.refresh(chain.id, handle: "tony@\(domain)", from: [registry])
        XCTAssertEqual(known.read(chain.id), "tony@\(domain)")

        await known.refresh("another", handle: "tony@\(domain)", from: [registry])
        XCTAssertNil(known.read("another"))

        await known.refresh(chain.id, handle: "tony@\(domain)", from: [])
        XCTAssertNil(known.read(chain.id))
    }

    func testAConfirmedAuthorReadsItsHandleAndItsRegistry() {
        let confirmed = Author(account: "a1b2c3d4e5", handle: "tony@openspot.sh", chop: .plain, isConfirmed: true)
        let unconfirmed = Author(account: "a1b2c3d4e5", handle: "tony@openspot.sh", chop: .plain)

        XCTAssertEqual(confirmed.name, "@tony")
        XCTAssertEqual(confirmed.confirmedMark, "✓ openspot.sh")
        XCTAssertEqual(unconfirmed.name, "@tony·\(unconfirmed.suffix)")
        XCTAssertNil(unconfirmed.confirmedMark)
    }

    private func claims(_ status: Int) {
        FakeWeb.answers.withLock { $0["https://\(domain)/handles"] = .init(status: status, body: Data(), headers: [:]) }
    }

    private var claimed: Int {
        asked.filter { $0.httpMethod == "POST" }.count
    }

    func testMakingAnAccountClaimsTheHandleOnTheFirstRegistryBeforeItKeepsIt() async throws {
        claims(200)

        try await account.make(handle: "tony")

        XCTAssertEqual(try store.record()?.handle, "tony@\(domain)")
        XCTAssertEqual(try store.record()?.isClaimed, true)
        XCTAssertEqual(claimed, 1)
    }

    func testATakenHandleKeepsNoAccount() async throws {
        claims(409)

        let taken = await reason { try await self.account.make(handle: "tony") }

        XCTAssertEqual(taken, "Another account has tony on \(domain). Pick another handle.")
        XCTAssertNil(try store.record())
    }

    func testAHandleWithNoAnswerIsKeptUnclaimedAndClaimedAgainLater() async throws {
        claims(0)
        try await account.make(handle: "tony")
        XCTAssertEqual(try store.record()?.isClaimed, false)
        XCTAssertEqual(try AccountRecord(lines: try XCTUnwrap(store.record()).lines)?.isClaimed, false)

        claims(200)
        try await account.claim(quietly: true)

        XCTAssertEqual(try store.record()?.isClaimed, true)
        XCTAssertEqual(claimed, 2)
        try await account.claim(quietly: true)
        XCTAssertEqual(claimed, 2)
    }

    func testACheckSaysWhetherAHandleIsFree() async throws {
        answer("name=tony", 200, entry("tony", try chain(through: 0)))
        answer("name=anna", 404)
        answer("name=down", 0)

        let tony = await account.check("tony")
        let anna = await account.check("Anna")
        let down = await account.check("down")
        let short = await account.check("ab")

        XCTAssertEqual(tony, .taken("tony@\(domain)"))
        XCTAssertEqual(anna, .free("anna@\(domain)"))
        XCTAssertEqual(down, .unknown("down@\(domain)"))
        XCTAssertEqual(short, .invalid)
        XCTAssertTrue(anna.canCreate && down.canCreate)
        XCTAssertFalse(tony.canCreate || short.canCreate)
    }

    func testRenamingAnAccountClaimsTheNewHandleAndATakenOneKeepsTheOld() async throws {
        claims(200)
        try await account.make(handle: "tony")

        claims(409)
        let taken = await reason { try await self.account.name("anna") }
        XCTAssertEqual(taken, "Another account has anna on \(domain). Pick another handle.")
        XCTAssertEqual(try store.record()?.handle, "tony@\(domain)")

        claims(200)
        try await account.name("anna")
        XCTAssertEqual(try store.record()?.handle, "anna@\(domain)")
        XCTAssertEqual(claimed, 3)
    }

    func testAClaimSaysWhenTheRegistryGivesNoAnswerAndAQuietClaimDoesNot() async throws {
        claims(0)
        try await account.make(handle: "tony")

        let loud = await reason { try await self.account.claim() }
        let quiet = await reason { try await self.account.claim(quietly: true) }

        XCTAssertEqual(loud, "\(domain) gave no answer. Check the connection, then try again.")
        XCTAssertNil(quiet)
        XCTAssertEqual(try store.record()?.isClaimed, false)
    }

    func testASignInTakesTheHandleAndTheNewestKeyThatTheRegistryHolds() async throws {
        let chain = try chain(through: 1)
        answer("account=\(chain.id)", 200, entry("tony", chain))

        let key = try await account.signIn(AccountPhrase(phrase), signed: "old@\(domain)")

        XCTAssertEqual(key.index, 1)
        XCTAssertEqual(try store.record()?.handle, "tony@\(domain)")
        XCTAssertEqual(try store.record()?.history, chain.events)
    }

    func testASignInWithNoAnswerTakesTheHandleOfASignedSpotAndTheFirstKey() async throws {
        answer("account=\(try chain(through: 0).id)", 0)

        let key = try await account.signIn(AccountPhrase(phrase), signed: "old@\(domain)")

        XCTAssertEqual(key.index, 0)
        XCTAssertEqual(try store.record()?.handle, "old@\(domain)")
    }

    func testASignInWithATypedHandleThatTheRegistryLacksKeepsItUnclaimedThenAQuietClaimReservesIt() async throws {
        answer("account=\(try chain(through: 0).id)", 404)

        _ = try await account.signIn(AccountPhrase(phrase), handle: "tony")

        XCTAssertEqual(try store.record()?.isClaimed, false)
        claims(200)
        try await account.claim(quietly: true)
        XCTAssertEqual(try store.record()?.isClaimed, true)
    }

    func testReservePostsAProfileOfTheNameAndSaysWhenItIsTaken() async throws {
        claims(200)
        try await account.make(handle: "tony")
        claims(409)

        let taken = await reason { try await self.account.claim() }

        XCTAssertEqual(taken, "Another account has tony on \(domain). Pick another handle.")
        let body = try XCTUnwrap(asked.first { $0.httpMethod == "POST" }.flatMap(Self.body))
        let profile = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])["profile"]
        XCTAssertEqual((profile as? [String: Any])?["content"] as? String, "{\"name\":\"tony\"}")
    }

    func testReserveRefusesAHandleOfARegistryNotInTheList() async throws {
        try store.keep(AccountRecord(key: try AccountKey.make(), handle: "tony@example.com"))

        let refused = await reason { try await self.account.claim() }

        XCTAssertEqual(refused, "example.com is not in your registries. Add it in Settings › Developer.")
        XCTAssertTrue(asked.isEmpty)
    }

    func testARecordCarriesItsKeyHistoryToAnotherMac() throws {
        let rotated = try chain(through: 0).rotated(to: AccountKey(words: words, index: 1), vouching: ["a1"])
        let record = AccountRecord(key: try AccountKey(words: words, index: 1), history: rotated.events)

        let synced = try XCTUnwrap(try AccountRecord(lines: record.lines))

        XCTAssertEqual(try synced.chain(), rotated)
        XCTAssertNotEqual(try chain(through: 1), rotated)
    }

    private func reason(_ work: () async throws -> Void) async -> String? {
        do {
            try await work()
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    private static func body(of request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
