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
        XCTAssertEqual(part("heading")?.title, "Create your account")
        XCTAssertEqual(part("sign")?.title, "Your key and its stamp")
        XCTAssertEqual(part("sign")?.detail, "It signs each spot you share. Back it up in Settings › Account.")
        XCTAssertEqual(part("claim")?.title, "Your handle")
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
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("stamp") != nil }
        defer { dropSharedFile() }

        let record = try XCTUnwrap(try store.record())
        XCTAssertEqual(AccountKey.short(record.key.npub), shown)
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
        for (npub, finish) in [(key.npub, "none"), ("npub1other", "sheen")] {
            let own = model.files.chop(of: npub).url
            try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
            try "finish = \"\(finish)\"\n".write(to: own.appendingPathComponent("chop.toml"), atomically: true, encoding: .utf8)
        }

        model.share(try await hello())
        try await wait("the Ready to share page") { self.model.openSheetID == SharedSpot.id && self.part("stamp") != nil }
        defer { dropSharedFile() }

        XCTAssertEqual(model.sharedSpot?.signer.chop.finish, Chop.Finish.none)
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
        XCTAssertEqual(part("stamp")?.detail, AccountKey.short(first.npub))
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
