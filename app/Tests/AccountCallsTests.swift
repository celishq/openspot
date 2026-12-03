import XCTest
@testable import OpenspotCore

@MainActor
final class AccountCallsTests: XCTestCase {
    private var folder: URL!
    private var runs: SpotRuns!
    private var app: FakeRunningApp!
    private var api: CommandAPI!
    private let phrase = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        runs = SpotRuns()
        app = FakeRunningApp()
        api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: app, runs: runs)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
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
        let work = try XCTUnwrap(api.work(for: parsed, request: request, input: { input }))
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

        XCTAssertEqual(facts.output, "item=account\nsignedIn=true\nid=\(try XCTUnwrap(try store.record()?.account))\nnpub=\(key.npub)\nsince=\(try XCTUnwrap(try store.record()?.since))\nbackedUp=false\n")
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

    func testOnlyOpenspotsOwnSpotsForgetEverything() async throws {
        for caller in [nil, spot(uses: [.account], isBuiltIn: false), spot(uses: [.app], isBuiltIn: true)] {
            let answer = try await call(["app", "forget"], from: caller)
            XCTAssertEqual(answer.errors, "Only Openspot's own spots can reach your account key.\n")
        }
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 0)
    }

    func testForgetAsksTouchIDOnlyWhenAnAccountIsKept() async throws {
        let none = try await call(["app", "forget"], from: keyed)
        _ = try store.keyMadeOnce()
        await app.set(allows: false)
        let denied = try await call(["app", "forget"], from: keyed)
        await app.set(allows: true)
        let allowed = try await call(["app", "forget"], from: keyed)

        XCTAssertEqual(none.code, 0, none.errors)
        XCTAssertEqual(denied.errors, "Touch ID didn't pass, so Openspot forgets nothing.\n")
        XCTAssertEqual(allowed.code, 0, allowed.errors)
        let asked = await app.asked
        XCTAssertEqual(asked, ["forget everything", "forget everything"])
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 2)
    }

    func testNewMakesTheKeyWithItsHandleAndPrintsTheAccount() async throws {
        let wrong = try await call(["account", "new", "Tony P"], from: keyed)
        let made = try await call(["account", "new", "tony"], from: keyed)

        XCTAssertEqual(wrong.errors, AccountHandle.rule + "\n")
        XCTAssertTrue(made.output.hasPrefix("item=account\nsignedIn=true\n"), made.output)
        XCTAssertTrue(made.output.contains("\nhandle=tony\n"), made.output)
        XCTAssertEqual(try store.record()?.handle, "tony")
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

    func testAMadeKeyKeepsTheHandleItIsGivenAndAnyoneReadsItWithTheDay() async throws {
        let bad = await reason { try await self.secret.make(handle: "Tony P") }
        XCTAssertEqual(bad, AccountHandle.rule)
        try await secret.make(handle: "tony")

        let facts = try await call(["account", "show"], from: spot(uses: [], isBuiltIn: false))

        XCTAssertTrue(facts.output.contains("\nhandle=tony\n"), facts.output)
        XCTAssertNotNil(facts.output.range(of: "\nsince=\\d{4}-\\d{2}-\\d{2}\n", options: .regularExpression), facts.output)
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
        let spot = try SpotPackage(files: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))])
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
        try await secret.make(handle: nil)
        let key = try store.key()
        try await secret.make(handle: nil)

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

    func testSignOutAsksTouchIDFirst() async throws {
        _ = try store.keyMadeOnce()
        await app.set(allows: false)

        let denied = await reason { try await self.secret.signOut() }
        XCTAssertNotNil(try store.key())
        await app.set(allows: true)
        try await secret.signOut()

        XCTAssertEqual(denied, "Touch ID didn't pass, so your account stays.")
        XCTAssertNil(try store.key())
    }

    func testTheFactsRunAloneAnswerThatTheAppIsNotRunning() async throws {
        let alone = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]))
        let request = CommandRequest(arguments: ["account", "show"], folder: folder.path)

        let work = try XCTUnwrap(alone.work(for: try XCTUnwrap(alone.call(of: request)), request: request, input: { "" }))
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
        let work = try XCTUnwrap(api.work(for: api.admit(try XCTUnwrap(api.call(of: request)), request: request), request: request, input: { "" }))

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
