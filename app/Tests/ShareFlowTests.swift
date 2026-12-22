import XCTest
@testable import OpenspotCore

@MainActor
final class ShareFlowTests: PanelCase {
    private var store: AccountStore {
        model.files.account
    }

    private func hello() async throws -> SpotsModel.Entry {
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        return try XCTUnwrap(model.entries.first { $0.id == "hello" && $0.item == nil })
    }

    private func part(_ id: String) -> SpotPart? {
        model.openParts?.parts.first { $0.id == id }
    }

    private func words(_ id: String) -> String? {
        model.openParts?.tree.node(id)?.value
    }

    private func openSetup() async throws {
        model.share(try await hello())
        try await wait("the setup page") { self.model.openSheetID == AccountSheet.id && self.part("stamp") != nil }
    }

    private func create(handle: String) async throws {
        let field = try XCTUnwrap(part("handle"))
        model.setPart(field, to: handle)
        model.pressPart(try XCTUnwrap(part("create")))
    }

    private func dropSharedFile() {
        if let file = model.sharedSpot?.file { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
    }

    func testTheShortFormOfAKeyKeepsItsPrefixAndTheFirstAndLastFiveSignsOfItsData() {
        XCTAssertEqual(AccountKey.short("npub1xk85abcdefghijklmnopqrstuvlqwscnwr"), "npub1xk85a…scnwr")
    }

    func testShareWithNoKeyOpensTheSetupPageInThePanel() async throws {
        try await openSetup()

        XCTAssertEqual(host.dismissals, 0)
        XCTAssertNil(try store.key())
        XCTAssertEqual(words("heading"), "Publish as yourself")
        XCTAssertEqual(part("sign")?.title, "Your stamp")
        XCTAssertEqual(part("sign")?.detail, "It shows that the spot comes from you.")
        XCTAssertEqual(part("claim")?.title, "Your handle")
        XCTAssertEqual(part("own")?.title, "I Already Have an Account")
        XCTAssertEqual(part("stamp")?.detail?.hasPrefix("npub1"), true)
        XCTAssertEqual(part("create")?.title, "Create Account and Share")
        XCTAssertTrue(host.toasts.isEmpty)
    }

    func testTheStampPreviewNamesTheHandleAsItIsTyped() async throws {
        try await openSetup()

        model.setPart(try XCTUnwrap(part("handle")), to: "kolom")

        try await wait("the stamp of kolom") { self.part("stamp")?.title == "@kolom" }
        XCTAssertNil(try store.key())
    }

    func testCreateKeepsTheShownKeyWithTheHandleThenSharesIntoTheReadyPage() async throws {
        try await openSetup()
        let shown = try XCTUnwrap(part("stamp")?.detail)

        try await create(handle: "kolom")
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        let record = try XCTUnwrap(try store.record())
        XCTAssertEqual(AccountKey.short(record.key.npub), shown)
        XCTAssertEqual(record.handle, "kolom")
        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(words("heading"), "Ready to share")
        XCTAssertEqual(part("file")?.title, "Hello.spot")
        XCTAssertEqual(part("publish")?.key, ActionKey(name: "return", isCommand: true))
        XCTAssertEqual(part("done")?.key, ActionKey(name: "escape"))
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(part("stamp")?.detail, shown)
        XCTAssertNil(part("backup"))
    }

    func testAFileStillBeingBuiltShowsThePreparingPageThenTheReadyPageInItsPlace() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }
        var shared = try XCTUnwrap(model.sharedSpot)

        shared.isReady = false
        await model.showSharedAgain(shared)
        try await wait("the preparing page") { self.words("heading") == "Preparing to share" }
        XCTAssertEqual(part("file")?.title, "Hello.spot")
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertNil(part("publish"))
        XCTAssertEqual(part("done")?.key, ActionKey(name: "return", isCommand: true))
        XCTAssertEqual(model.openSheetID, SharedSpot.id)

        shared.isReady = true
        await model.showSharedAgain(shared)
        try await wait("the Ready to share page again") { self.words("heading") == "Ready to share" }
        XCTAssertEqual(model.openSheetID, SharedSpot.id)
    }

    func testTheReadyPageShowsTheChopOfTheKeyThatSignsAndNoOtherKeysChop() async throws {
        let key = try store.keyMadeOnce(handle: "kolom")
        for (account, finish) in [(try XCTUnwrap(key.account), "none"), ("other", "sheen")] {
            let own = model.files.chop(of: account).url
            try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
            try "finish = \"\(finish)\"\n".write(to: own.appendingPathComponent("chop.toml"), atomically: true, encoding: .utf8)
        }

        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(model.sharedSpot?.author.chop.finish, Chop.Finish.none)
        let shared = try SpotPackage(contentsOf: try XCTUnwrap(model.sharedSpot?.file))
        let copy = try temporaryFolder().appendingPathComponent("chop", isDirectory: true)
        XCTAssertTrue(ChopFiles.write(try XCTUnwrap(shared.proof?.last.chop), blob: { shared.blobs[$0] }, to: copy))
        XCTAssertEqual(ChopFolder(url: copy).read().finish, Chop.Finish.none)
    }

    func testABadHandleSaysTheRuleAndKeepsNoKey() async throws {
        try await openSetup()

        try await create(handle: "k")
        try await wait("the rule") { self.words("problem-words") == AccountHandle.rule }

        XCTAssertNil(try store.key())
        XCTAssertEqual(model.openSheetID, AccountSheet.id)
    }

    func testACancelledTouchIDKeepsTheNewKeyAndTheSetupPage() async throws {
        host.allowsActs = false
        try await openSetup()

        try await create(handle: "kolom")
        try await wait("the failure") { self.host.notes.contains { $0.hasPrefix("Hello was not copied.") } }

        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(model.openSheetID, AccountSheet.id)
    }

    func testAPressOnAPartThatOnlyShowsFailsNothing() async throws {
        try await openSetup()
        let setup = try XCTUnwrap(model.accountSheet)
        for part in ["claim", "sign", "stamp"] { _ = try await setup.answer([part], input: nil) }

        _ = try store.keyMadeOnce(handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }
        let shared = try XCTUnwrap(model.sharedSpot)
        for part in ["file", "stamp"] { _ = try await shared.answer([part]) }
    }

    func testAnUnchangedSpotSharedFromANewAccountNamesTheKeyThatSignedIt() async throws {
        let first = try store.keyMadeOnce(handle: "kolom")
        let entry = try await hello()
        model.share(entry)
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        dropSharedFile()
        model.closeSheet(moving: false)
        try store.remove()
        let second = try store.keyMadeOnce(handle: "anna")
        XCTAssertNotEqual(first.npub, second.npub)

        model.share(try XCTUnwrap(model.entries.first { $0.id == "hello" && $0.item == nil }))
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(part("stamp")?.detail, AccountChain.suffix(of: try XCTUnwrap(first.account)))
    }

    func testASignInWithNoHandleTakesTheHandleOfASpotThatItsKeySignedOnThisMac() async throws {
        let phrase = DemoAccount.alice.phrase
        let book = model.settingsBook
        let first = await book.signIn(phrase, handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        dropSharedFile()
        model.closeSheet(moving: false)
        try store.remove()

        let second = await book.signIn(phrase)

        XCTAssertNil(first)
        XCTAssertNil(second)
        XCTAssertEqual(try store.record()?.handle, "kolom")
    }

    private func shareOnce(as handle: String) async throws -> AccountKey {
        let key = try store.keyMadeOnce(handle: handle)
        model.share(try await hello())
        try await wait("the Ready to share page, with its share ended") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" && self.model.sharing.isEmpty }
        dropSharedFile()
        model.closeSheet(moving: false)
        return key
    }

    private var helloEntry: SpotsModel.Entry? {
        model.entries.first { $0.id == "hello" && $0.item == nil }
    }

    func testAnUnchangedSpotIsSharedWithNoAccountAndNoTouchIDUnderItsSigner() async throws {
        let first = try await shareOnce(as: "kolom")
        try store.remove()

        model.share(try XCTUnwrap(helloEntry))
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertNil(model.accountSheet)
        XCTAssertNil(try store.key())
        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(part("stamp")?.detail, AccountChain.suffix(of: try XCTUnwrap(first.account)))
        XCTAssertTrue(host.confirms.contains { $0.hasPrefix("Hello copied") })
    }

    func testAnUnchangedSpotIsSharedAgainByItsSignerWithNoTouchID() async throws {
        _ = try await shareOnce(as: "kolom")

        model.share(try XCTUnwrap(helloEntry))
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
    }

    func testAnUnchangedSpotIsSignedAgainWhenItsSignersChopChanged() async throws {
        let key = try await shareOnce(as: "kolom")
        let own = model.files.chop(of: try XCTUnwrap(key.account)).url
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try "finish = \"sheen\"\n".write(to: own.appendingPathComponent("chop.toml"), atomically: true, encoding: .utf8)

        model.share(try XCTUnwrap(helloEntry))
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        let shared = try SpotPackage(contentsOf: try XCTUnwrap(model.sharedSpot?.file))
        XCTAssertEqual(host.asked, ["sign your spot", "sign your spot"])
        XCTAssertEqual(shared.proof?.version, 2)
        XCTAssertEqual(shared.proof?.last.chop, ChopFiles.read(ChopFolder(url: own))?.hash)
    }

    func testAnUnchangedSpotIsSignedAgainWithNoChopWhenItsSignerRemovedTheWholeChop() async throws {
        let key = try await shareOnce(as: "kolom")
        let own = model.files.chop(of: try XCTUnwrap(key.account)).url
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        let settings = own.appendingPathComponent("chop.toml")
        try "finish = \"sheen\"\n".write(to: settings, atomically: true, encoding: .utf8)
        model.share(try XCTUnwrap(helloEntry))
        try await wait("the second version, with its share ended") { self.model.sharedSpot?.isReady == true && self.model.sharedSpot?.package?.proof?.version == 2 && self.model.sharing.isEmpty }
        dropSharedFile()
        try FileManager.default.removeItem(at: settings)

        model.share(try XCTUnwrap(helloEntry))
        try await wait("the third version") { self.model.sharedSpot?.isReady == true && self.model.sharedSpot?.package?.proof?.version == 3 }
        defer { dropSharedFile() }

        XCTAssertNil(model.sharedSpot?.package?.proof?.last.chop)
    }

    func testASpotChangedSinceItsReleaseAsksForAnAccountWhenThereIsNone() async throws {
        _ = try await shareOnce(as: "kolom")
        try store.remove()
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello again\\n'")
        await model.reload()

        model.share(try XCTUnwrap(helloEntry))

        try await wait("the setup page") { self.model.openSheetID == AccountSheet.id && self.part("stamp") != nil }
        XCTAssertNil(try store.key())
    }

    private static let words = DemoAccount.alice.phrase

    private func openOwnKey() async throws {
        try await openSetup()
        model.focusPart(try XCTUnwrap(part("handle")))
        model.pressPart(try XCTUnwrap(part("own")))
        try await wait("the sign-in page") { self.words("heading") == "Sign in" }
    }

    func testIAlreadyHaveAKeyOpensItsPageInThePanelAndCreateANewKeyGoesBack() async throws {
        try await openOwnKey()

        XCTAssertEqual(model.openSheetID, AccountSheet.id)
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(part("phrase")?.isMultiline, true)
        XCTAssertEqual(model.openParts?.selectedPart?.id, "phrase")
        XCTAssertEqual(part("own-handle")?.value, "")
        XCTAssertEqual(words("heading"), "Sign in")
        XCTAssertEqual(part("sign-in")?.title, "Sign In and Share")
        XCTAssertEqual(part("new")?.title, "Create a New Account")
        XCTAssertNil(part("create"))

        model.pressPart(try XCTUnwrap(part("new")))
        try await wait("the create page") { self.words("heading") == "Publish as yourself" }
        XCTAssertNotNil(part("create"))
    }

    func testTheTypedWordsSayWhichKeyTheySignInAsThenSignInAndShare() async throws {
        try await openOwnKey()
        let key = try AccountKey(words: Self.words.split(separator: " ").map(String.init))

        model.setPart(try XCTUnwrap(part("phrase")), to: "abandon qqq ")
        try await wait("the wrong word") { self.words("found-words") == "qqq isn't a recovery word" }
        model.setPart(try XCTUnwrap(part("phrase")), to: Self.words)
        try await wait("the key of the words") { self.words("found-words") == "Signs in as \(AccountKey.short(key.npub))" }
                XCTAssertNil(try store.key())

        model.setPart(try XCTUnwrap(part("own-handle")), to: "kolom")
        try await wait("the handle") { self.part("own-handle")?.value == "kolom" }
        model.pressPart(try XCTUnwrap(part("sign-in")))
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(try store.record()?.key.npub, key.npub)
        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(host.asked, ["sign in and sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
    }

    func testWordsThatAreNoAccountSayWhyAndKeepNoKey() async throws {
        try await openOwnKey()

        model.setPart(try XCTUnwrap(part("phrase")), to: "abandon abandon")
        try await wait("the count") { self.words("found-words") == "2 of 12" }
        model.pressPart(try XCTUnwrap(part("sign-in")))
        try await wait("the reason") { self.words("problem-words") == "Type all 12 words first." }

        XCTAssertNil(try store.key())
        XCTAssertEqual(model.openSheetID, AccountSheet.id)
    }

    func testTheHandleOfASpotThatTheTypedKeySignedFillsTheHandle() async throws {
        let key = try AccountKey(words: Self.words.split(separator: " ").map(String.init))
        try store.keep(AccountRecord(key: key, handle: "kolom"))
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        dropSharedFile()
        model.closeSheet(moving: false)
        try store.remove()
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello again\\n'")
        await model.reload()
        model.share(try XCTUnwrap(helloEntry))
        try await wait("the setup page") { self.model.openSheetID == AccountSheet.id && self.part("own") != nil }
        model.pressPart(try XCTUnwrap(part("own")))
        try await wait("the sign-in page") { self.words("heading") == "Sign in" }

        model.setPart(try XCTUnwrap(part("phrase")), to: Self.words)

        try await wait("the handle of the key") { self.part("own-handle")?.value == "kolom" }
    }

    private func hideAndShow() {
        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()
    }

    func testTheOwnKeyPageStaysThroughAHideOfThePanelWithItsWordsCleared() async throws {
        try await openOwnKey()
        model.setPart(try XCTUnwrap(part("phrase")), to: "abandon abandon ")
        try await wait("the count") { self.words("found-words") == "2 of 12" }

        hideAndShow()

        try await wait("the own key page with no words") { self.words("heading") == "Sign in" && self.part("phrase")?.value == "" }
        XCTAssertEqual(model.openSheetID, AccountSheet.id)
        XCTAssertNil(words("found-words"))
    }

    func testTheCreatePageEndsWithAHideOfThePanel() async throws {
        try await openSetup()

        hideAndShow()

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertNil(model.accountSheet)
    }

    func testShareOpensThePreparingPageBeforeItAsksToSign() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")

        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(host.sheetsDuringAsks, [SharedSpot.id])
    }

    func testASecondShareWhileOneRunsSignsOnce() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")
        let entry = try await hello()

        model.share(entry)
        model.share(entry)
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(host.asked, ["sign your spot"])
    }

    func testShareWithAKeyKeepsThePanelAndOpensTheReadyPage() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")
        try store.markBackedUp()

        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertNil(part("backup"))
        XCTAssertTrue(host.confirms.contains { $0.hasPrefix("Hello copied") })
    }

    func testShareAndSpotPublishSignTheSameReleaseOfTheSameFolderAndKey() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.words("heading") == "Ready to share" }
        defer { dropSharedFile() }
        let shared = try XCTUnwrap(SpotPackage(contentsOf: XCTUnwrap(model.sharedSpot?.file)).proof)
        let kept = model.files.proofs.url.appendingPathComponent("accounts/\(shared.owner.id)/spots/\(shared.last.spot).jsonl")
        try FileManager.default.removeItem(at: kept)

        let store = folder.appendingPathComponent("published", isDirectory: true)
        let app = FakeRunningApp()
        let api = CommandAPI(mac: Mac(), places: model.files, app: app)
        let answer = await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "publish", "hello", store.path], folder: folder.path))))()
        XCTAssertEqual(answer.code, 0, answer.errors)
        let published = try XCTUnwrap(SpotPackage(contentsOf: store.appendingPathComponent("hello.spot")).checkedProof())

        XCTAssertEqual(host.asked, ["sign your spot"])
        let asked = await app.asked
        XCTAssertEqual(asked, ["sign your spot"])
        XCTAssertEqual(published.accounts, shared.accounts)
        XCTAssertEqual(published.releases.map(\.event.tags), shared.releases.map(\.event.tags))
        XCTAssertEqual(published.releases.map(\.readme), shared.releases.map(\.readme))
        XCTAssertTrue(published.last.files.allSatisfy { FileHash.isName($0.hash) })
    }
}
