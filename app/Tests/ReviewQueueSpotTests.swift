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
        "local.\(alert(of: release))"
    }

    private func alert(of release: StoreRelease) -> String {
        "review.\(release.id.prefix(40))"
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

    func testEachWaitingReleaseIsAnAskThatOpensItsPageAndAReopenAddsNoSecondOne() async throws {
        let cups = try await publish("cups")
        let mugs = try await publish("mugs")

        try await openPanel()
        try await wait("an ask for each release") { Set(self.asks) == [self.ask(of: cups), self.ask(of: mugs)] }
        try await reopenPanel()
        try await wait("the end of the reads") { self.model.runsByID["review-queue"]?.calls.isEmpty == true }

        XCTAssertEqual(asks.count, 2)
        let face = try XCTUnwrap(model.runsByID["alerts"]?.state.face)
        XCTAssertEqual(face.node("\(ask(of: cups)).title")?.block.value("value"), "Approve Cups 1?")
        XCTAssertEqual(face.node("\(ask(of: cups)).link")?.block.value("action"), "store open \(cups.id)")
    }

    func testTheLinkOfAnAskOpensTheReleaseInTheStoreAndLeavesTheAskWaiting() async throws {
        let cups = try await publish("cups")
        try await openPanel()

        try await press("link", of: cups)

        try await wait("the page of the release") { self.model.isHubOpen && self.model.hub.tab == .store }
        XCTAssertNil(model.runsByID["alerts"]?.failure)
        XCTAssertEqual(asks, [ask(of: cups)])
        XCTAssertTrue(verdicts().isEmpty)
    }

    func testAReleaseProposedLaterAsksWhenTheStoreSaysSo() async throws {
        try await openPanel()
        try await wait("the empty queue") { self.count() == "0" }
        let cups = try await publish("cups")

        model.runs.raise(.named(EventName.storeProposal, value: nil, showsEachSpot: true))

        try await wait("the ask") { self.asks == [self.ask(of: cups)] }
        try await wait("the count") { self.count() == "1" }
    }

    func testApproveInTheAskApprovesTheRelease() async throws {
        let cups = try await publish("cups")
        try await openPanel()

        try await press("approve", of: cups)

        try await wait("the label") { self.verdicts().count == 1 }
        XCTAssertEqual(host.asked, ["approve a release of the Store"])
        try await wait("no ask") { self.asks.isEmpty }
    }

    func testRejectInTheAskAsksForTheReasonThenRejectsWithIt() async throws {
        let cups = try await publish("cups")
        try await openPanel()

        try await press("reject", of: cups)

        try await wait("the form of the reason") { self.model.form?.draft.form.title == "Reject Cups 1" }
        XCTAssertTrue(verdicts().isEmpty)
        model.setFormValue("It reads the clipboard.", for: "reason")
        model.submitForm()
        try await wait("the label") { self.verdicts().count == 1 }
        XCTAssertEqual(relay.stored(RelayFilter(kinds: [StoreLabel.kind])).first?.content, "It reads the clipboard.")
        try await wait("the sheet closes") { self.model.openSheetID == nil }
    }

    func testAReleaseWhoseTouchIDFailsAsksAgainAtTheNextOpen() async throws {
        let cups = try await publish("cups")
        host.allowsActs = false
        try await openPanel()
        try await press("approve", of: cups)
        try await wait("the failure") { !self.host.asked.isEmpty && self.asks.isEmpty && self.model.runsByID["review-queue"]?.calls.isEmpty == true }

        try await reopenPanel()

        try await wait("the ask again") { self.asks == [self.ask(of: cups)] }
        XCTAssertTrue(verdicts().isEmpty)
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
        try await wait("the label") { self.verdicts().count == 1 }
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
