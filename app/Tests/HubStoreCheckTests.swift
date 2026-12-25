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

        model.openHub()
        try await wait("the open Hub asks the relay", until: { self.relay.asks > 0 })
    }

    func testTheHubAsksTheRelayOnceItsCopyIsHalfAMinuteOld() async throws {
        let store = places().defaultStore(in: Config())
        let start = clock.time
        model.openHub()
        try await wait("the open Hub keeps a copy", until: { store.copy.readRecord()?.checked == start })
        model.closeHub(givesPanel: true)
        clock.advance(by: 29)
        model.openHub()
        try await wait("the Hub reads its kept store", until: { (self.model.hubStore?.reads ?? 0) > 0 })
        model.closeHub(givesPanel: true)
        clock.advance(by: 2)
        model.openHub()
        try await wait("the Hub asks again past 30 s", until: { store.copy.readRecord()?.checked == start.addingTimeInterval(31) })
    }

    func testAnOpenStoreShowsTheCopyThatAnotherRefreshKeptWhileItsCheckWaited() async throws {
        let relayStore = places().defaultStore(in: Config())
        let stores = relayStore.folder.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: stores, withIntermediateDirectories: true)
        let lock = open(stores.appendingPathComponent(".relay.lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        XCTAssertEqual(flock(lock, LOCK_EX), 0)
        model.openHub()
        try await wait("the open Hub reads its store") { (self.model.hubStore?.reads ?? 0) > 0 }
        let store = try XCTUnwrap(model.hubStore)
        let source = try XCTUnwrap(store.sources.first { $0.relay != nil })
        XCTAssertEqual(store.state(of: source), .loading)

        try FileManager.default.createDirectory(at: relayStore.folder, withIntermediateDirectories: true)
        let record = RelayCopy.Record(relay: relayStore.relay.absoluteString, blossom: relayStore.blossom.absoluteString, listings: [], checked: clock.time)
        try JSONEncoder().encode(record).write(to: stores.appendingPathComponent(".relay.json"))
        close(lock)

        try await wait("the store shows the kept copy as empty") { store.state(of: source) == .empty }
    }

    func testAnOpenStoreShowsTheNewerCopyThatAnotherRefreshKeptWhileItsCheckWaited() async throws {
        let relayStore = places().defaultStore(in: Config())
        let stores = relayStore.folder.deletingLastPathComponent()
        try relayStore.keepEachSpot(checked: clock.time)
        let lock = open(stores.appendingPathComponent(".relay.lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        XCTAssertEqual(flock(lock, LOCK_EX), 0)
        model.openHub()
        try await wait("the open Hub reads its store") { (self.model.hubStore?.reads ?? 0) > 0 }
        let store = try XCTUnwrap(model.hubStore)
        XCTAssertEqual(store.stores.first { $0.isRelay }?.spots, [])

        try "#!/bin/sh\necho one\n".writeScript(to: relayStore.folder.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try relayStore.keepEachSpot(checked: clock.time.addingTimeInterval(1))
        close(lock)

        try await wait("the store shows the spot of the newer copy") { store.stores.first { $0.isRelay }?.spots == ["clock"] }
    }

    func testRefreshesThatOverlapAskTheRelayOnce() async throws {
        let places = model.files
        let stores = places.config.keptStores
        try FileManager.default.createDirectory(at: stores, withIntermediateDirectories: true)
        let lock = open(stores.appendingPathComponent(".relay.lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        XCTAssertEqual(flock(lock, LOCK_EX), 0)
        let now = clock.time
        let first = Task { await places.refreshStores(now: now, within: 0) }
        let second = Task { await places.refreshStores(now: now, within: 0) }
        try await wait("both refreshes are running") { places.relayCopies.isRunning(places.defaultStore(in: Config()).copy) }
        close(lock)
        _ = await (first.value, second.value)

        XCTAssertEqual(relay.asks, 1)
    }

    func testAnOpenStoreShowsTheCopyOfARefreshThatItDidNotStart() async throws {
        let relayStore = places().defaultStore(in: Config())
        try relayStore.keepEachSpot(checked: clock.time)
        model.openHub()
        try await wait("the open Hub reads its store") { (self.model.hubStore?.reads ?? 0) > 0 }
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store shows the relay with no spot") { store.stores.first { $0.isRelay }?.spots == [] }

        try "#!/bin/sh\necho one\n".writeScript(to: relayStore.folder.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try relayStore.keepEachSpot(checked: clock.time.addingTimeInterval(1))
        await model.files.refreshStores(now: clock.time.addingTimeInterval(1))

        try await wait("the store shows the spot of the newer copy") { store.stores.first { $0.isRelay }?.spots == ["clock"] }
    }

    func testAnOpenStoreShowsTheFailureOfARefreshThatItDidNotStart() async throws {
        let relayStore = places().defaultStore(in: Config())
        try relayStore.keepEachSpot(checked: clock.time)
        model.openHub()
        try await wait("the open Hub reads its store") { (self.model.hubStore?.reads ?? 0) > 0 }
        let store = try XCTUnwrap(model.hubStore)
        let source = try XCTUnwrap(store.sources.first { $0.relay != nil })
        try await wait("the store shows the relay with no spot") { store.state(of: source) == .empty }

        relay.goDown()
        await model.files.refreshStores(now: clock.time, within: 0)

        try await wait("the store shows that it can't reach the relay") { store.state(of: source).line == "Can't reach this store right now" }
    }
}
