import XCTest
@testable import OpenspotCore

@MainActor
final class HubStoreCheckTests: PanelCase {
    private let relay = FakeRelay()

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
}
