import XCTest
@testable import OpenspotCore

@MainActor
final class AccountCallsTests: XCTestCase {
    private var folder: URL!
    private var runs: SpotRuns!
    private var app: FakeRunningApp!
    private var api: CommandAPI!
    private let phrase = DemoAccount.alice.phrase

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = SpotRuns()
        app = FakeRunningApp()
        api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: app, runs: runs)
    }

    private var store: AccountStore {
        AccountStore.standard(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, devState: nil)
    }

    private func spot(uses: Set<SpotUse>, isBuiltIn: Bool) -> Spot {
        let spot = Spot(id: "openspot/account", name: "Account", url: folder.appendingPathComponent("account.sh"), dataName: "account", uses: uses)
        return isBuiltIn ? spot.builtIn() : spot
    }

    private func call(_ arguments: [String], from spot: Spot? = nil, input: String = "") async throws -> CommandAnswer {
        let request = CommandRequest(arguments: arguments, folder: folder.path, caller: spot.map { runs.callers.issue(for: $0) })
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request, stdin: DataStream(input)))
        return await work()
    }

    private var keyed: Spot {
        spot(uses: [.account], isBuiltIn: true)
    }

    private var secret: Account {
        Account(store: store, allows: { [app] in await app!.allows($0) })
    }

    private func reason(_ work: () async throws -> Void) async -> String? {
        do {
            try await work()
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    func testAnyoneReadsThePublicFacts() async throws {
        let key = try store.keyMadeOnce()

        let facts = try await call(["account", "show"], from: spot(uses: [], isBuiltIn: false))

        XCTAssertEqual(facts.output, "item=account\nsignedIn=true\nid=\(try XCTUnwrap(try store.record()?.account))\nnpub=\(key.npub)\nsince=\(try XCTUnwrap(try store.record()?.since))\nclaimed=true\nbackedUp=false\n")
    }

    func testNoVerbPrintsOrTakesAWord() async throws {
        let key = try store.keyMadeOnce()

        for caller in [nil, spot(uses: [.account], isBuiltIn: false), keyed] {
            for arguments in [["account", "words"], ["account", "choices", "2", "7"], ["account", "checked"], ["account", "phrase"], ["account", "sign-in"]] {
                let answer = try await call(arguments, from: caller, input: phrase)
                XCTAssertEqual(answer.code, 2, "\(arguments)")
                XCTAssertEqual(answer.output, "", "\(arguments)")
            }
        }
        XCTAssertEqual(try store.key(), key)
        let asked = await app.asked
        XCTAssertEqual(asked, [])
    }

    private func event(of header: String) throws -> NostrEvent {
        XCTAssertTrue(header.hasPrefix("Nostr "), header)
        let line = try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count).dropLast())))
        return try NostrEvent(line: String(decoding: line, as: UTF8.self))
    }

    func testASpotGetsTheAuthorizationOfARequestOnlyToAHostItAuthorizesWithNoPrompt() async throws {
        let key = try store.keyMadeOnce()
        try "SELECT 1".write(to: folder.appendingPathComponent("q.sql"), atomically: true, encoding: .utf8)
        var signing = spot(uses: [.network], isBuiltIn: false)
        signing.authorizedHosts = [try XCTUnwrap(AuthorizedHost(text: "usage.test")): "Reads your usage."]

        let signed = try await call(["account", "authorize", "--method", "post", "--body", "q.sql", "https://usage.test/analytics/sql"], from: signing)
        let other = try await call(["account", "authorize", "https://other.test/"], from: signing)
        let plain = try await call(["account", "authorize", "http://usage.test/"], from: signing)
        let unused = try await call(["account", "authorize", "https://usage.test/"], from: spot(uses: [], isBuiltIn: false))
        let piped = try await call(["account", "authorize", "--method", "POST", "--body", "-", "https://usage.test/analytics/sql"], from: signing, input: "SELECT 1")

        let event = try event(of: signed.output)
        XCTAssertEqual(event.publicKey, key.publicKey)
        XCTAssertEqual(event.tags, [["u", "https://usage.test/analytics/sql"], ["method", "POST"], ["payload", "e004ebd5b5532a4b85984a62f8ad48a81aa3460c1ca07701f386135d72cdecf5"]])
        XCTAssertTrue(event.isAuthentic)
        XCTAssertEqual(other.code, 1)
        XCTAssertEqual(other.errors, "Account doesn't sign to other.test. Give it \"other.test\" = { why = \"…\", authorize = true } in its [uses.network].\n")
        XCTAssertEqual(try self.event(of: piped.output).value(of: "payload"), "e004ebd5b5532a4b85984a62f8ad48a81aa3460c1ca07701f386135d72cdecf5")
        XCTAssertEqual(plain.code, 2)
        XCTAssertNotEqual(unused.code, 0)
        XCTAssertEqual(unused.output, "")
        let asked = await app.asked
        XCTAssertEqual(asked, [])
    }

    func testOutsideASpotTheAuthorizationOfARequestNeedsTouchID() async throws {
        let key = try store.keyMadeOnce()
        await app.set(allows: false)
        let refused = try await call(["account", "authorize", "https://usage.test/"])
        await app.set(allows: true)

        let signed = try await call(["account", "authorize", "https://usage.test/"])

        XCTAssertNotEqual(refused.code, 0)
        XCTAssertEqual(refused.output, "")
        XCTAssertEqual(try event(of: signed.output).publicKey, key.publicKey)
        let asked = await app.asked
        XCTAssertEqual(asked, ["authorize as you to usage.test", "authorize as you to usage.test"])
    }

    func testOutsideASpotAHostThatAnInstalledSpotNamesIsSignedWithNoPrompt() async throws {
        let key = try store.keyMadeOnce()
        await app.set(allows: false)
        try "export default { show() { return [] } }\n".writeInline(to: folder.appendingPathComponent("spots").spotFile("usage", extension: "js"), toml: "[uses.network]\n\"usage.test\" = { why = \"Reads your usage.\", authorize = true }\n")

        let signed = try await call(["account", "authorize", "https://usage.test/"])

        XCTAssertEqual(signed.errors, "")
        XCTAssertEqual(try event(of: signed.output).publicKey, key.publicKey)
        let asked = await app.asked
        XCTAssertEqual(asked, [])
    }

    func testOnlyOpenspotsOwnSpotsChangeTheAccount() async throws {
        for caller in [nil, spot(uses: [.account], isBuiltIn: false), spot(uses: [.app], isBuiltIn: true)] {
            for arguments in [["account", "new", "tony"], ["account", "sign-out"], ["account", "sync", "off"]] {
                let answer = try await call(arguments, from: caller)
                XCTAssertEqual(answer.code, 1, "\(arguments)")
                XCTAssertEqual(answer.errors, "Only Openspot's own spots can reach your account key.\n", "\(arguments)")
            }
        }
        XCTAssertNil(try store.key())
    }

    func testOnlyYouAndOpenspotsOwnSpotsForgetEverything() async throws {
        let other = try await call(["state", "forget"], from: spot(uses: [.account], isBuiltIn: false))
        let own = try await call(["state", "forget"], from: spot(uses: [.app], isBuiltIn: true))
        let terminal = try await call(["state", "forget"])

        XCTAssertEqual(other.errors, "Account cannot forget everything. Only you can, in Openspot or with `openspot state forget` in Terminal.\n")
        XCTAssertEqual(own.code, 1)
        XCTAssertEqual(terminal.code, 0, terminal.errors)
        let asked = await app.asked
        XCTAssertEqual(asked, ["forget everything"])
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 1)
    }

    func testForgetAsksTouchIDAlsoWhenNoAccountIsKept() async throws {
        await app.set(allows: false)
        let denied = try await call(["state", "forget"], from: keyed)
        await app.set(allows: true)
        let allowed = try await call(["state", "forget"], from: keyed)

        XCTAssertEqual(denied.errors, "Touch ID didn't pass, so Openspot forgets nothing.\n")
        XCTAssertEqual(allowed.code, 0, allowed.errors)
        let asked = await app.asked
        XCTAssertEqual(asked, ["forget everything", "forget everything"])
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 1)
    }

    func testNewMakesTheKeyWithItsHandleAndPrintsTheAccount() async throws {
        let wrong = try await call(["account", "new", "Tony P"], from: keyed)
        let made = try await call(["account", "new", "tony"], from: keyed)
        let facts = try await call(["account", "show"], from: spot(uses: [], isBuiltIn: false))

        XCTAssertEqual(wrong.errors, AccountHandle.rule + "\n")
        XCTAssertTrue(made.output.hasPrefix("item=account\nsignedIn=true\n"), made.output)
        XCTAssertTrue(made.output.contains("\nhandle=tony\n"), made.output)
        XCTAssertEqual(try store.record()?.handle, "tony")
        XCTAssertTrue(facts.output.contains("\nhandle=tony\n"), facts.output)
        XCTAssertNotNil(facts.output.range(of: "\nsince=\\d{4}-\\d{2}-\\d{2}\n", options: .regularExpression), facts.output)
    }

    func testSignOutFromSettingsAsksTouchIDThenRemovesTheKey() async throws {
        _ = try store.keyMadeOnce()
        await app.set(allows: false)

        let denied = try await call(["account", "sign-out"], from: keyed)
        XCTAssertNotNil(try store.key())
        await app.set(allows: true)
        let out = try await call(["account", "sign-out"], from: keyed)

        XCTAssertEqual(denied.errors, "Touch ID didn't pass, so your account stays.\n")
        XCTAssertEqual(out.output, "item=account\nsignedIn=false\n")
        XCTAssertNil(try store.key())
        let asked = await app.asked
        XCTAssertEqual(asked, ["sign out of your account", "sign out of your account"])
    }

    func testTheWordsShowAfterTouchID() async throws {
        let key = try store.keyMadeOnce()

        let words = try await secret.words()
        await app.set(allows: false)
        let denied = await reason { _ = try await self.secret.words() }

        XCTAssertEqual(words, key.words)
        XCTAssertEqual(denied, "Touch ID didn't pass, so Openspot showed no words.")
        let asked = await app.asked
        XCTAssertEqual(asked, ["show your account words", "show your account words"])
    }

    func testReplaceKeyTakesTheNextKeyOfTheWordsAndKeepsTheAccount() async throws {
        try await secret.signIn(AccountPhrase(phrase), handle: "kolom")
        let before = try XCTUnwrap(try store.record())

        let wrong = await reason { try await self.secret.replaceKey(AccountPhrase("legal winner thank year wave sausage worth useful legal winner thank yellow")) }
        try await secret.replaceKey(AccountPhrase(phrase))

        let after = try XCTUnwrap(try store.record())
        XCTAssertEqual(wrong, "These are not the words of your account.")
        XCTAssertEqual(after.key.index, 1)
        XCTAssertEqual(after.account, before.account)
        XCTAssertEqual(after.handle, "kolom")
        XCTAssertEqual(try after.chain().current, after.key.publicKey)
        XCTAssertEqual(try AccountStore.standard(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, devState: nil).record()?.key, after.key)
    }

    func testReplaceKeyVouchesForTheLastReleaseOfEachSpotOfTheAccountAndSignsWithTheKeptChain() async throws {
        try await secret.signIn(AccountPhrase(phrase), handle: "kolom")
        let record = try XCTUnwrap(try store.record())
        let spot = try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))])
        let proof = try spot.signed(spot: "cups0", over: nil, by: record.chain(), key: record.key, handle: "kolom")
        try Proofs(url: folder).keep(proof)
        let chains = KnownChains(url: folder, spots: nil)
        var account = secret
        account.chains = chains

        let vouched = try await account.replaceKey(AccountPhrase(phrase))

        let kept = try XCTUnwrap(chains.read(proof.owner.id))
        XCTAssertEqual(vouched, 1)
        XCTAssertTrue(kept.events.last?.tags.contains(["vouch", proof.last.id]) == true)
        XCTAssertEqual(try XCTUnwrap(try store.record()).chain(known: chains), kept)
        XCTAssertEqual(SettingsBook.replacedLine(vouched: 1), "Replaced your key. It vouches for 1 spot you signed. A spot that this Mac doesn't know needs one new share.")
    }

    func testASignInTakesTheNewestKeyThatTheAccountsOnThisMacName() async throws {
        let words = phrase.split(separator: " ").map(String.init)
        let chain = try AccountChain.derive(from: words, through: 2)

        try await secret.signIn(AccountPhrase(phrase), known: [chain])

        XCTAssertEqual(try store.record()?.key.index, 2)
    }

    func testAKeyIsMadeOnce() async throws {
        try await secret.make(handle: "tony")
        let key = try store.key()
        try await secret.make(handle: "tony")

        XCTAssertNotNil(key)
        XCTAssertEqual(try store.key(), key)
    }

    func testAPhraseSignsInAndOneThatIsNoAccountSaysWhy() async throws {
        let wrong = await reason { try await self.secret.signIn(AccountPhrase(Array(repeating: "abandon", count: 12).joined(separator: " "))) }
        XCTAssertNil(try store.key())

        try await secret.signIn(AccountPhrase(phrase))

        XCTAssertEqual(wrong, "These words don't match an account. Check each word and their order.")
        XCTAssertTrue(try store.record()?.isBackedUp == true)
    }

    func testAPhraseSignsInWithTheHandleTypedAndABadHandleKeepsNoKey() async throws {
        let bad = await reason { try await self.secret.signIn(AccountPhrase(self.phrase), handle: "K") }
        XCTAssertNil(try store.key())

        try await secret.signIn(AccountPhrase(phrase), handle: "kolom")

        XCTAssertEqual(bad, AccountHandle.rule)
        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertTrue(try store.record()?.isBackedUp == true)
    }

    func testAnAccountWithNoHandleTakesOneAndKeepsItsKeyAndItsBackup() async throws {
        try await secret.signIn(AccountPhrase(phrase))
        let key = try store.key()

        let bad = await reason { try await self.secret.name("K") }
        try await secret.name("kolom")

        XCTAssertEqual(bad, AccountHandle.rule)
        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(try store.key(), key)
        XCTAssertTrue(try store.record()?.isBackedUp == true)
    }

    func testTheFactsRunAloneAnswerThatTheAppIsNotRunning() async throws {
        let alone = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]))
        let request = CommandRequest(arguments: ["account", "show"], folder: folder.path)

        let work = try XCTUnwrap(alone.work(for: try XCTUnwrap(alone.call(of: request)), request: request))
        let answer = await work()

        XCTAssertEqual(answer.code, 3)
        XCTAssertTrue(answer.errors.contains("needs the Openspot app, and no app answers"), answer.errors)
    }

    func testTheCheckAnswersForTheWholeSet() async throws {
        let key = try store.keyMadeOnce()
        let words = try XCTUnwrap(key.words)

        let wrong = await reason { try await self.secret.confirm([(4, words[4]), (9, words[8])]) }
        let short = await reason { try await self.secret.confirm([(4, words[3])]) }

        XCTAssertEqual(wrong, "One of these words is wrong. Look at your words again.")
        XCTAssertEqual(short, wrong)
        XCTAssertFalse(try store.record()?.isBackedUp == true)
        try await secret.confirm([(4, words[3]), (9, words[8])])
        XCTAssertTrue(try store.record()?.isBackedUp == true)
    }

    func testTheConfigOfACallerDoesNotMoveTheKeyStore() async throws {
        _ = try store.keyMadeOnce()
        let other = folder.appendingPathComponent("other", isDirectory: true)
        let line = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0", "id": 1, "method": "ask",
            "params": ["argv": ["account", "show"], "cwd": other.path, "env": ["OPENSPOT_CONFIG": other.path]]
        ])
        let request = try XCTUnwrap(CommandRequest(line: line))
        let work = try XCTUnwrap(api.work(for: api.admit(try XCTUnwrap(api.call(of: request)), request: request), request: request))

        let answer = await work()

        XCTAssertTrue(answer.output.hasPrefix("item=account\nsignedIn=true\n"), answer.output + answer.errors)
    }

    func testEachActOnTheSecretAsksTouchIDFirst() async throws {
        _ = try store.keyMadeOnce()
        let before = try store.key()
        await app.set(allows: false)

        let signIn = await reason { try await self.secret.signIn(AccountPhrase(self.phrase)) }
        let checked = await reason { try await self.secret.confirm([(1, "abandon"), (2, "abandon")]) }
        let sync = await reason { try await self.secret.sync(false) }

        XCTAssertEqual(signIn, "Touch ID didn't pass, so Openspot didn't sign in.")
        XCTAssertEqual(checked, "Touch ID didn't pass, so Openspot checked no words.")
        XCTAssertEqual(sync, "Touch ID didn't pass, so your account stays where it is.")
        XCTAssertEqual(try store.key(), before)
        let asked = await app.asked
        XCTAssertEqual(asked, ["sign in to your account", "check your account words", "change where your account is kept"])
    }
}
