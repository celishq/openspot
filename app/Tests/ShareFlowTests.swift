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

    private func openSetup() async throws {
        model.share(try await hello())
        try await wait("the setup page") { self.model.openSheetID == ShareSetup.id && self.part("stamp") != nil }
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
        XCTAssertEqual(part("heading")?.title, "Publish as yourself")
        XCTAssertEqual(part("sign")?.title, "Your stamp")
        XCTAssertEqual(part("sign")?.detail, "It shows that the spot comes from you.")
        XCTAssertEqual(part("claim")?.title, "Your handle")
        XCTAssertEqual(part("own")?.title, "I Already Have an Account")
        XCTAssertEqual(part("stamp")?.detail?.count, 6)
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
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("stamp") != nil }
        defer { dropSharedFile() }

        let record = try XCTUnwrap(try store.record())
        XCTAssertEqual(AccountChain.suffix(of: record.account ?? ""), shown)
        XCTAssertEqual(record.handle, "kolom")
        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(part("heading")?.title, "Ready to share")
        XCTAssertEqual(part("file")?.title, "Hello.spot")
        XCTAssertNil(part("done")?.key)
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(part("stamp")?.detail, shown)
        XCTAssertNil(part("backup"))
    }

    func testAFileStillBeingBuiltShowsThePreparingPageThenTheReadyPageInItsPlace() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        defer { dropSharedFile() }
        var shared = try XCTUnwrap(model.sharedSpot)

        shared.isReady = false
        await model.showSharedAgain(shared)
        try await wait("the preparing page") { self.part("heading")?.title == "Preparing to share" }
        XCTAssertEqual(part("file")?.title, "Hello.spot")
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(model.openSheetID, SharedSpot.id)

        shared.isReady = true
        await model.showSharedAgain(shared)
        try await wait("the Ready to share page again") { self.part("heading")?.title == "Ready to share" }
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
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("stamp") != nil }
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
        try await wait("the rule") { self.part("problem")?.title == AccountHandle.rule }

        XCTAssertNil(try store.key())
        XCTAssertEqual(model.openSheetID, ShareSetup.id)
    }

    func testACancelledTouchIDKeepsTheNewKeyAndTheSetupPage() async throws {
        host.allowsActs = false
        try await openSetup()

        try await create(handle: "kolom")
        try await wait("the failure") { self.host.notes.contains { $0.hasPrefix("Hello was not copied.") } }

        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(model.openSheetID, ShareSetup.id)
    }

    func testAPressOnAPartThatOnlyShowsFailsNothing() async throws {
        try await openSetup()
        let setup = try XCTUnwrap(model.shareSetup)
        for part in ["claim", "sign", "stamp"] { _ = try await setup.answer([part], input: nil) }

        _ = try store.keyMadeOnce(handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("stamp") != nil }
        defer { dropSharedFile() }
        let shared = try XCTUnwrap(model.sharedSpot)
        for part in ["file", "stamp"] { XCTAssertNoThrow(try shared.answer([part])) }
    }

    func testAnUnchangedSpotSharedFromANewAccountNamesTheKeyThatSignedIt() async throws {
        let first = try store.keyMadeOnce(handle: "kolom")
        let entry = try await hello()
        model.share(entry)
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        dropSharedFile()
        model.closeSheet(moving: false)
        try store.remove()
        let second = try store.keyMadeOnce(handle: "anna")
        XCTAssertNotEqual(first.npub, second.npub)

        model.share(try XCTUnwrap(model.entries.first { $0.id == "hello" && $0.item == nil }))
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(part("stamp")?.detail, AccountChain.suffix(of: try XCTUnwrap(first.account)))
    }

    func testASignInWithNoHandleTakesTheHandleOfASpotThatItsKeySignedOnThisMac() async throws {
        let phrase = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"
        let book = model.settingsBook
        let first = await book.signIn(phrase, handle: "kolom")
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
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
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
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
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertNil(model.shareSetup)
        XCTAssertNil(try store.key())
        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertEqual(part("stamp")?.detail, AccountChain.suffix(of: try XCTUnwrap(first.account)))
        XCTAssertTrue(host.confirms.contains { $0.hasPrefix("Hello copied") })
    }

    func testAnUnchangedSpotIsSharedAgainByItsSignerWithNoTouchID() async throws {
        _ = try await shareOnce(as: "kolom")

        model.share(try XCTUnwrap(helloEntry))
        try await wait("the Ready to share page again") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
    }

    func testASpotChangedSinceItsReleaseAsksForAnAccountWhenThereIsNone() async throws {
        _ = try await shareOnce(as: "kolom")
        try store.remove()
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello again\\n'")
        await model.reload()

        model.share(try XCTUnwrap(helloEntry))

        try await wait("the setup page") { self.model.openSheetID == ShareSetup.id && self.part("stamp") != nil }
        XCTAssertNil(try store.key())
    }

    private static let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"

    private func openOwnKey() async throws {
        try await openSetup()
        model.focusPart(try XCTUnwrap(part("handle")))
        model.pressPart(try XCTUnwrap(part("own")))
        try await wait("the sign-in page") { self.part("heading")?.title == "Sign in" }
    }

    func testIAlreadyHaveAKeyOpensItsPageInThePanelAndCreateANewKeyGoesBack() async throws {
        try await openOwnKey()

        XCTAssertEqual(model.openSheetID, ShareSetup.id)
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(part("phrase")?.isMultiline, true)
        XCTAssertEqual(model.openParts?.selectedPart?.id, "phrase")
        XCTAssertEqual(part("own-handle")?.value, "")
        XCTAssertEqual(part("heading")?.title, "Sign in")
        XCTAssertEqual(part("sign-in")?.title, "Sign In and Share")
        XCTAssertEqual(part("new")?.title, "Create a New Account")
        XCTAssertNil(part("create"))

        model.pressPart(try XCTUnwrap(part("new")))
        try await wait("the create page") { self.part("heading")?.title == "Publish as yourself" }
        XCTAssertNotNil(part("create"))
    }

    func testTheTypedWordsSayWhichKeyTheySignInAsThenSignInAndShare() async throws {
        try await openOwnKey()
        let key = try AccountKey(words: Self.words.split(separator: " ").map(String.init))

        model.setPart(try XCTUnwrap(part("phrase")), to: "abandon qqq ")
        try await wait("the wrong word") { self.part("found")?.title == "qqq isn't a recovery word" }
        model.setPart(try XCTUnwrap(part("phrase")), to: Self.words)
        try await wait("the key of the words") { self.part("found")?.title == "Signs in as \(AccountKey.short(key.npub))" }
        XCTAssertNil(part("found")?.detail)
        XCTAssertNil(try store.key())

        model.setPart(try XCTUnwrap(part("own-handle")), to: "kolom")
        try await wait("the handle") { self.part("own-handle")?.value == "kolom" }
        model.pressPart(try XCTUnwrap(part("sign-in")))
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        defer { dropSharedFile() }

        XCTAssertEqual(try store.record()?.key.npub, key.npub)
        XCTAssertEqual(try store.record()?.handle, "kolom")
        XCTAssertEqual(host.asked, ["sign in and sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
    }

    func testWordsThatAreNoAccountSayWhyAndKeepNoKey() async throws {
        try await openOwnKey()

        model.setPart(try XCTUnwrap(part("phrase")), to: "abandon abandon")
        try await wait("the count") { self.part("found")?.title == "2 of 12" }
        model.pressPart(try XCTUnwrap(part("sign-in")))
        try await wait("the reason") { self.part("problem")?.title == "Type all 12 words first." }

        XCTAssertNil(try store.key())
        XCTAssertEqual(model.openSheetID, ShareSetup.id)
    }

    func testTheHandleOfASpotThatTheTypedKeySignedFillsTheHandle() async throws {
        let key = try AccountKey(words: Self.words.split(separator: " ").map(String.init))
        try store.keep(AccountRecord(key: key, handle: "kolom"))
        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("heading")?.title == "Ready to share" }
        dropSharedFile()
        model.closeSheet(moving: false)
        try store.remove()
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello again\\n'")
        await model.reload()
        model.share(try XCTUnwrap(helloEntry))
        try await wait("the setup page") { self.model.openSheetID == ShareSetup.id && self.part("own") != nil }
        model.pressPart(try XCTUnwrap(part("own")))
        try await wait("the sign-in page") { self.part("heading")?.title == "Sign in" }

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
        try await wait("the count") { self.part("found")?.title == "2 of 12" }

        hideAndShow()

        try await wait("the own key page with no words") { self.part("heading")?.title == "Sign in" && self.part("phrase")?.value == "" }
        XCTAssertEqual(model.openSheetID, ShareSetup.id)
        XCTAssertNil(part("found"))
    }

    func testTheCreatePageEndsWithAHideOfThePanel() async throws {
        try await openSetup()

        hideAndShow()

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertNil(model.shareSetup)
    }

    func testShareWithAKeyKeepsThePanelAndOpensTheReadyPage() async throws {
        _ = try store.keyMadeOnce(handle: "kolom")
        try store.markBackedUp()

        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("stamp") != nil }
        defer { dropSharedFile() }

        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(host.asked, ["sign your spot"])
        XCTAssertEqual(part("stamp")?.title, "@kolom")
        XCTAssertNil(part("backup"))
        XCTAssertTrue(host.confirms.contains { $0.hasPrefix("Hello copied") })
    }
}
