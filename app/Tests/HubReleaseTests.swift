import XCTest
@testable import OpenspotCore

@MainActor
final class HubReleaseTests: PanelCase {
    private var relay: FakeRelay!

    override var trash: @Sendable (URL) throws -> Void {
        { try FileManager.default.removeItem(at: $0) }
    }

    override func setUpFolder() throws {
        let (relay, server) = (FakeRelay(admins: [try DemoAccount.bob.key().publicKey]), FakeBlobServer())
        self.relay = relay
        storeNetwork = StoreNetwork(relay: { _ in relay }, blobs: { _ in server })
    }

    override func launch() {
        super.launch()
        takeCalls()
    }

    private func call(_ words: String...) async throws {
        let answer = try await callApp(words)
        XCTAssertEqual(answer.code, 0, answer.errors)
    }

    private func publish() async throws -> StoreRelease {
        try model.files.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
        try script("cups", toml: "title = 'Cups'", "echo 'title=Cups'")
        try await call("spot", "publish", "cups", "--store")
        return try StoreRelease(event: XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).last))
    }

    func testACopyKeptBesideYoursShowsTheStateOfItsRelease() async throws {
        let release = try await publish()
        try await relay.publish(StoreLabel.sign(.approved, on: release, reason: "", by: DemoAccount.bob.key(), at: Date()))
        try await call("store", "get", "cups", "--yes", "--keep-both")
        await model.reload()
        model.watchStore()
        model.openHub()

        try await wait("the state of the copy") { self.model.hub.items.first { $0.id == "cups-2" }?.own?.inStore == .released(1, .approved) }
        XCTAssertEqual(model.hub.items.first { $0.id == "cups" && $0.own?.location == .yours }?.own?.inStore, .released(1, .approved))
        XCTAssertEqual(model.hub.items.first { $0.id == "cups-2" }?.removalRight, .owner)
    }

    private func watched() async throws {
        try model.files.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
        model.watchStore()
        try await wait("the first read of your releases") { self.model.storeWatch?.record?.releases.items != nil }
    }

    func testAPublishByTheCommandShowsItsStateWithNoWait() async throws {
        try await watched()

        _ = try await publish()

        try await wait("the state of the release") { self.model.storeWatch?.releases.values.map(\.status) == [.waiting] }
    }

    func testAPublishFromTheShareSheetShowsItsStateWithNoWait() async throws {
        try await watched()
        try script("cups", toml: "title = 'Cups'", "echo 'title=Cups'")
        let signed = folder.appendingPathComponent("signed", isDirectory: true)
        try await call("spot", "publish", "cups", signed.path)
        var shared = SharedSpot(file: signed, symbol: "cup", author: Author(account: "", handle: nil, chop: .plain))
        shared.package = try SpotPackage(contentsOf: signed.appendingPathComponent("cups.spot"))
        shared.publication = Publication(places: model.files, account: Account(store: model.files.account, allows: { _ in true }))

        _ = try await shared.answer(["publish"])

        try await wait("the state of the release") { self.model.storeWatch?.releases.values.map(\.status) == [.waiting] }
    }
}
