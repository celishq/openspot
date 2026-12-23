import XCTest
@testable import OpenspotCore

final class ReviewQueueSpotTests: PanelCase {
    private var relay: FakeRelay!
    private var server: FakeBlobServer!
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    override func setUpFolder() throws {
        let (relay, server) = (FakeRelay(admins: [try DemoAccount.bob.key().publicKey]), FakeBlobServer())
        self.relay = relay
        self.server = server
        storeNetwork = StoreNetwork(relay: { _ in relay }, blobs: { _ in server })
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/alerts.spot"), to: core.appendingPathComponent("alerts.spot"))
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("admin/review-queue.spot"), to: spots.appendingPathComponent("review-queue.spot"))
        try places().account.keep(AccountRecord(key: DemoAccount.bob.key(), isBackedUp: true, handle: "bob"))
        try author.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
    }

    private var author: AppPlaces {
        let home = folder.appendingPathComponent("author", isDirectory: true)
        return AppPlaces(
            environment: ["OPENSPOT_CONFIG": home.appendingPathComponent("config").path, "OPENSPOT_SPOTS": home.appendingPathComponent("spots").path, "OPENSPOT_CORE": home.appendingPathComponent("none").path],
            home: home, defaults: defaults, trash: trash, defaultConfig: nil, network: storeNetwork, servers: .test
        )
    }

    private func publish(_ id: String) async throws -> StoreRelease {
        let source = folder.appendingPathComponent("author/spots/\(id).spot", isDirectory: true)
        try "#!/bin/sh\necho 'title=\(id.capitalized)'\n".writeScript(to: source.appendingPathComponent("\(id).sh"), toml: "title = '\(id.capitalized)'")
        let api = CommandAPI(mac: Mac(), places: author, app: FakeRunningApp())
        let answer = await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "publish", id, "--store"], folder: folder.path))))()
        XCTAssertEqual(answer.code, 0, answer.errors)
        return try StoreRelease(event: XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).last { (try? StoreRelease(event: $0))?.last.spot == id }))
    }

    private func openPanel() async throws {
        takeCalls()
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "review-queue") }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    private func reopenPanel() async throws {
        model.isShown = false
        model.panelDidHide()
        clock.advance(by: 60)
        model.isShown = true
        model.panelWillShow()
    }

    private var asks: [String] {
        model.runsByID["alerts"]?.state.face.stack?.pages ?? []
    }

    private func ask(of release: StoreRelease) -> String {
        "local.\(release.id)"
    }

    private func press(_ button: String, of release: StoreRelease) async throws {
        let part = "\(ask(of: release)).\(button)"
        try await wait("the button \(button)") { self.model.runsByID["alerts"]?.state.face.node(part)?.part != nil }
        model.pressCardPart("alerts", part)
    }

    private func verdicts() -> [StoreLabel] {
        relay.stored(RelayFilter(kinds: [StoreLabel.kind])).compactMap { StoreLabel($0) }
    }

    @discardableResult
    private func queue(_ handler: String, _ inputs: [String: String]) async throws -> Frame? {
        let run = try XCTUnwrap(model.runsByID["review-queue"])
        return try await run.answer(to: Message(handler, inputs: inputs.map { .init(key: $0.key, value: $0.value) }), key: "test:\(handler)")
    }

    private func rows(_ inputs: [String: String] = [:]) async throws -> [TextBlock] {
        return TextBlock.blocks(in: try await model.runs.answer(of: try XCTUnwrap(model.runsByID["review-queue"]?.spot), "show", input: inputs.map { "input.\($0.key)=\($0.value)\n" }.joined(), limit: 60))
    }

    private func count() -> String? {
        model.runsByID["review-queue"]?.state.face.node("count")?.block.value("value")
    }

    func testEachWaitingReleaseIsAnAskWithOpenAndLaterAndAReopenAddsNoSecondOne() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")

        try await openPanel()
        try await wait("an ask for each release") { Set(self.asks) == [self.ask(of: cups), self.ask(of: mugs)] }
        try await reopenPanel()
        try await wait("the end of the reads") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }

        XCTAssertEqual(asks.count, 2)
        let face = try XCTUnwrap(model.runsByID["alerts"]?.state.face)
        XCTAssertEqual(face.node("\(ask(of: cups)).title")?.block.value("value"), "Review Cups 1?")
        XCTAssertEqual(["reject", "approve"].map { face.node("\(ask(of: cups)).\($0)")?.block.value("title") }, ["Later", "Open"])
    }

    func testOpenShowsTheReleaseInTheStoreAndItAsksAgainAtTheNextOpenWhileItWaits() async throws {
        let cups = try await publish("cups")
        try await openPanel()

        try await press("approve", of: cups)

        try await wait("the page of the release") { self.model.isHubOpen && self.model.hub.tab == .store }
        try await wait("no ask") { self.asks.isEmpty }
        XCTAssertTrue(verdicts().isEmpty)
        XCTAssertEqual(host.asked, [])
        try await reopenPanel()
        try await wait("the ask again") { self.asks == [self.ask(of: cups)] }
    }

    func testOpenShowsTheNameOfTheReleaseBeforeItsFilesLand() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")
        try await openPanel()
        let files = server.holdBlobs()

        try await press("approve", of: mugs)

        try await wait("the window with the name") { self.model.isHubOpen && self.model.hub.opening?.title == "Mugs Version 1" }
        XCTAssertEqual(model.hub.proposals.filter { !$0.isOpening }, [])
        files.finish()
        try await wait("the page of the release") { self.model.hub.pickedItem?.proposal?.event == mugs.id && self.model.hub.opening == nil }
        XCTAssertEqual(model.hub.picked, "mugs")
        XCTAssertNotEqual(cups.id, mugs.id)
    }

    func testAReleaseWhoseFilesDoNotLandSaysWhyInItsWindow() async throws {
        let cups = try await publish("cups")
        try await openPanel()
        let files = server.holdBlobs()
        try await press("approve", of: cups)
        try await wait("the window") { self.model.hub.opening != nil }

        cups.last.files.forEach { server.drop(FileHash.blobName(of: $0.hash)) }
        files.finish()

        try await wait("why") { if case .failed(let reason)? = self.model.hub.opening?.state { !reason.isEmpty } else { false } }
        XCTAssertEqual(model.hub.proposals.filter { !$0.isOpening }, [])
    }

    func testAPickWhileAReleaseOpensKeepsWhatThePersonPicked() async throws {
        let cups = try await publish("cups")
        try await openPanel()
        let files = server.holdBlobs()
        try await press("approve", of: cups)
        try await wait("the window") { self.model.hub.opening != nil }

        model.show(tab: .spots)
        files.finish()

        try await wait("the end of the open") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }
        XCTAssertNil(model.hub.opening)
        XCTAssertEqual(model.hub.proposals.filter { !$0.isOpening }, [])
        XCTAssertEqual(model.hub.tab, .spots)
    }

    private func openPage(of release: StoreRelease) async throws {
        try await openPanel()
        try await press("approve", of: release)
        try await wait("the page of the release") { self.model.hub.pickedItem?.proposal?.state == .waiting }
    }

    func testThePageOfAReleaseShowsItsVerdictUntilItIsLeft() async throws {
        let cups = try await publish("cups")
        try await openPage(of: cups)

        model.takeOffer()

        XCTAssertEqual(model.hub.pickedItem?.act, .judging(.approved))
        try await wait("the verdict") { self.model.hub.pickedItem?.offer == .judged(.approved) }
        XCTAssertEqual(verdicts().count, 1)
        model.show(tab: .spots)
        XCTAssertEqual(model.hub.proposals, [])
    }

    func testAVerdictThatFailsLeavesTheReleaseToJudge() async throws {
        let cups = try await publish("cups")
        try await openPage(of: cups)
        host.allowsActs = false

        model.rejectProposal(reason: "No.")

        XCTAssertEqual(model.hub.pickedItem?.act, .judging(.rejected))
        try await wait("the release to judge") { self.model.hub.pickedItem?.proposal?.state == .waiting }
        XCTAssertNil(model.hub.pickedItem?.act)
        XCTAssertTrue(verdicts().isEmpty)
    }

    func testAReleaseThatWaitsKeepsItsApproveWhileAnotherOneIsOpenedAndLeft() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")
        try await openPage(of: cups)
        let page = try XCTUnwrap(model.hub.picked)

        let opening = Task { [model] in try await model?.showStore(proposal: mugs.id, title: nil) { throw ServerFault.noNetwork } }
        _ = await opening.result
        model.choose([page])

        XCTAssertNil(model.hub.opening)
        XCTAssertEqual(model.hub.pickedItem?.offer, .approve)
    }

    func testLaterKeepsAReleaseFromAskingUntilOpenspotStartsAgain() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")
        try await openPanel()
        try await press("reject", of: cups)
        try await wait("the other ask") { self.asks == [self.ask(of: mugs)] }
        try await wait("the end of the answer") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }
        model.runs.dropScript(of: "review-queue")

        try await reopenPanel()
        try await wait("the end of the reads") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }

        XCTAssertEqual(asks, [ask(of: mugs)])
        XCTAssertEqual(count(), "2")
        XCTAssertTrue(verdicts().isEmpty)
        relaunch()
        takeCalls()
        await model.reload()
        model.runs.launched()
        try await wait("the end of the launch") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }
        clock.advance(by: 60)
        try await openPanel()
        try await wait("both asks") { Set(self.asks) == [self.ask(of: cups), self.ask(of: mugs)] }
    }

    func testAReleaseProposedLaterAsksWhenTheStoreSaysSo() async throws {
        try await openPanel()
        try await wait("the empty queue") { self.count() == "0" }
        let cups = try await publish("cups")

        model.runs.raise(.named(EventName.storeProposal, value: nil, showsEachSpot: true))

        try await wait("the ask") { self.asks == [self.ask(of: cups)] }
        try await wait("the count") { self.count() == "1" }
    }

    func testAReleaseJudgedElsewhereTakesItsAskAwayAtTheNextOpen() async throws {
        let cups = try await publish("cups")
        try await openPanel()
        try await wait("the ask") { self.asks == [self.ask(of: cups)] }
        let api = CommandAPI(mac: Mac(), places: model.files, app: FakeRunningApp())
        let approved = await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "approve", cups.id], folder: folder.path))))()
        XCTAssertEqual(approved.code, 0, approved.errors)

        try await reopenPanel()

        try await wait("no ask") { self.asks.isEmpty }
    }

    func testAnAskSurvivesTheUnloadOfItsSender() async throws {
        let cups = try await publish("cups")
        try await openPanel()
        try await wait("the ask") { self.asks == [self.ask(of: cups)] }

        model.runs.dropScript(of: "review-queue")

        XCTAssertEqual(asks, [ask(of: cups)])
        try await press("approve", of: cups)
        try await wait("the page of the release") { self.model.isHubOpen && self.model.hub.tab == .store }
    }

    func testTheSheetListsTheNewestReleaseFirstAndMarksOneItApprovedUntilTheNextOpen() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")
        try await openPanel()
        try await wait("the count") { self.count() == "2" }

        try await queue("approve", ["openspot.item": cups.id])
        let shown = try await rows()

        XCTAssertEqual(Set(shown.compactMap { $0.value("item") }), [cups.id, mugs.id])
        let row = try XCTUnwrap(shown.first { $0.value("item") == cups.id })
        XCTAssertEqual(row.value("title"), "Cups 1")
        XCTAssertEqual(row.value("detail"), "0 min ago · @alice · No tests")
        XCTAssertEqual([row.value("icon"), row.value("color"), row.value("hides")], ["checkmark.circle", "good", "remove"])
        XCTAssertEqual(shown.first { $0.value("number") == "count" }?.value("value"), "1")
        try await wait("the ask of the other") { self.asks == [self.ask(of: mugs)] }
        let reopened = try await rows(["openspot.event": "openspot.sheet.open"])
        XCTAssertNil(reopened.first { $0.value("item") == cups.id })
    }

    func testAVerdictSaysWhatItDoesKeepsThePanelOpenAndAnswersWithItsMark() async throws {
        let cups = try await publish("cups")
        try await openPanel()

        let buttons = try await rows().filter { ["approve", "reject", "remove"].contains($0.value("button")) }
        let form = try await queue("reject", ["openspot.item": cups.id]).flatMap(ItemForm.init(output:))
        let approved = try await queue("approve", ["openspot.item": cups.id])

        XCTAssertEqual(buttons.map { $0.value("close") }, ["false", "false", "false"])
        XCTAssertEqual(buttons.first?.value("wait"), "Approving")
        XCTAssertEqual(form?.wait, "Rejecting")
        XCTAssertEqual(approved?.items.first { $0.run == cups.id }?.picture, .symbol("checkmark.circle"))
    }

    func testAnApprovalReadsTheRelayOnceForItsLabelsAndNeverTheWholeQueue() async throws {
        let cups = try await publish("cups")
        try await openPanel()
        try await wait("the count") { self.count() == "1" }
        try await wait("the end of the reads") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }
        let asks = relay.asks

        try await queue("approve", ["openspot.item": cups.id])
        let shown = try await rows()

        XCTAssertEqual(relay.asks - asks, 1)
        XCTAssertEqual(shown.first { $0.value("number") == "count" }?.value("value"), "0")
        XCTAssertEqual(verdicts().count, 1)
    }

    func testANewProposalKeepsTheMarkOfAJudgedRelease() async throws {
        let cups = try await publish("cups")
        try await openPanel()
        try await wait("the count") { self.count() == "1" }
        try await queue("approve", ["openspot.item": cups.id])
        let mugs = try await publish("mugs")

        let shown = try await queue("openspot.store.proposal", [:])

        XCTAssertEqual(shown?.items.first { $0.run == cups.id }?.picture, .symbol("checkmark.circle"))
        XCTAssertEqual(shown?.items.first { $0.run == mugs.id }?.picture, .symbol("shippingbox"))
        try await wait("the ask of the new one alone") { self.asks == [self.ask(of: mugs)] }
    }

    func testTheSheetListsEachSpotOfTheStoreUnderTheReleases() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")
        try await openPanel()
        try await wait("the count") { self.count() == "2" }
        try await queue("approve", ["openspot.item": cups.id])
        let places = try places()
        try await places.defaultStore(in: places.config.read()).copy.refresh(network: XCTUnwrap(places.network), now: Date(), within: 0)

        let shown = try await rows()
        let row = try XCTUnwrap(shown.first { $0.value("detail") == "In the Store" })
        XCTAssertEqual(row.value("item"), "cups")
        XCTAssertEqual(row.value("title"), "Cups")
        XCTAssertTrue(shown.contains { $0.value("item") == mugs.id })
    }

    func testRejectAndRemoveWithNoReasonAskForItAndSendNothing() async throws {
        let cups = try await publish("cups")
        try await openPanel()

        let reject = try await queue("reject", ["openspot.item": cups.id]).flatMap(ItemForm.init(output:))
        let remove = try await queue("remove", ["openspot.item": "cups"]).flatMap(ItemForm.init(output:))

        XCTAssertEqual(reject?.action, "reject")
        XCTAssertEqual(remove?.action, "remove")
        XCTAssertEqual([reject, remove].map { $0?.fields.map(\.required) }, [[true], [true]])
        XCTAssertTrue(verdicts().isEmpty)
    }
}
