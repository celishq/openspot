import XCTest
@testable import OpenspotCore

@MainActor
final class HubStoreCheckTests: PanelCase {
    private let relay = FakeRelay()
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override func setUpFolder() throws {
        let relay = relay
        storeNetwork = StoreNetwork(relay: { _ in relay }, blobs: { _ in FakeBlobServer() })
    }

    func testAPanelOpenReadsTheKeptStoreAndOnlyTheHubAsksTheRelay() async throws {
        model.panelWillShow()
        let store = try XCTUnwrap(model.storeAhead)
        try await wait("the store reads its shelves ahead", until: { store.reads > 0 })
        XCTAssertEqual(relay.asks, 0)

        model.arrange()
        try await wait("the open Hub asks the relay", until: { self.relay.asks > 0 })
    }

    func testTheHubAsksTheRelayOnceItsCopyIsHalfAMinuteOld() async throws {
        let store = places().defaultStore(in: Config())
        let start = clock.time
        model.arrange()
        try await wait("the open Hub keeps a copy", until: { store.readRecord()?.checked == start })
        model.endArranging()
        clock.advance(by: 29)
        model.arrange()
        try await wait("the Hub reads its kept store", until: { (self.model.hubStore?.reads ?? 0) > 0 })
        model.endArranging()
        clock.advance(by: 2)
        model.arrange()
        try await wait("the Hub asks again past 30 s", until: { store.readRecord()?.checked == start.addingTimeInterval(31) })
    }
}
