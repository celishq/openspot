import XCTest
@testable import OpenspotCore

@MainActor
final class StoreWatchTests: XCTestCase {
    private var root: URL!
    private var relay: FakeRelay!
    private let clock = FakeClock()
    private var raised: [String] = []
    private var hears = false

    override func setUp() async throws {
        root = try temporaryFolder()
        relay = FakeRelay(admins: [try DemoAccount.bob.key().publicKey])
        let folder = root.appendingPathComponent("author/spots/cups.spot", isDirectory: true)
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: folder.appendingPathComponent("cups.sh"), toml: "title = 'Cups'")
        try places("author").account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
        try places("admin").account.keep(AccountRecord(key: DemoAccount.bob.key(), isBackedUp: true, handle: "bob"))
    }

    private func places(_ mac: String) -> AppPlaces {
        let (relay, server) = (relay!, FakeBlobServer())
        return AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("\(mac)/config").path,
                "OPENSPOT_SPOTS": root.appendingPathComponent("\(mac)/spots").path,
                "OPENSPOT_CORE": root.appendingPathComponent("none").path,
            ],
            home: root.appendingPathComponent(mac, isDirectory: true), defaults: UserDefaults(suiteName: "openspot-test-\(UUID().uuidString)") ?? .standard,
            trash: { try FileManager.default.removeItem(at: $0) }, defaultConfig: nil,
            network: StoreNetwork(relay: { _ in relay }, blobs: { _ in server }),
            servers: .test
        )
    }

    private func watch(on mac: String) -> StoreWatch {
        let places = places(mac)
        return StoreWatch(
            places: places, clock: clock.value, account: { Account(store: places.account, allows: { _ in true }) },
            hearsProposals: { [unowned self] in hears }, raise: { [unowned self] name, value in raised.append([name, value].compactMap { $0 }.joined(separator: " ")) }
        )
    }

    private func call(_ words: [String], on mac: String) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places(mac), app: FakeRunningApp())
        let answer = await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
        XCTAssertEqual(answer.code, 0, answer.errors)
        return answer
    }

    private func publish() async throws -> StoreRelease {
        _ = try await call(["spot", "publish", "cups", "--store"], on: "author")
        return try StoreRelease(event: XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).last))
    }

    func testAVerdictAfterTheFirstReadRaisesItsEventAndMarksItsSpotUntilSeen() async throws {
        let release = try await publish()
        let cups = SpotListing(release)
        let watch = watch(on: "author")
        let first = await watch.check()
        XCTAssertEqual(raised, [])
        XCTAssertEqual(first, clock.time.addingTimeInterval(StoreWatch.pendingEvery))

        clock.advance(by: 100)
        _ = try await call(["store", "approve", release.id], on: "admin")
        let next = await watch.check()
        XCTAssertEqual(raised, ["openspot.store.verdict cups"])
        XCTAssertEqual(watch.unseen, [cups])
        XCTAssertEqual(watch.releases[cups]?.status, .approved)
        XCTAssertEqual(next, clock.time.addingTimeInterval(StoreWatch.storeEvery))

        watch.see(cups)
        XCTAssertEqual(watch.unseen, [])
        try await wait("the watch keeps that you saw the verdict", until: { StoreWatch.readRecord(in: self.places("author"))?.unseen == [] })
        let later = self.watch(on: "author")
        _ = await later.check()
        XCTAssertEqual(later.unseen, [])
        XCTAssertEqual(raised, ["openspot.store.verdict cups"])
    }

    func testAVerdictSeenWhileACheckReadsStaysSeen() async throws {
        let release = try await publish()
        let watch = watch(on: "author")
        _ = await watch.check()
        _ = try await approve(release)
        _ = await watch.check()
        XCTAssertEqual(watch.unseen.count, 1)
        let asks = relay.asks
        let held = relay.holdAsks()
        let check = Task { await watch.check() }
        try await wait("the check asks the relay") { self.relay.asks > asks }

        for spot in watch.unseen { watch.see(spot) }
        held.finish()
        _ = await check.value

        XCTAssertEqual(watch.unseen.count, 0)
        try await wait("the watch keeps that you saw the verdict") { StoreWatch.readRecord(in: self.places("author"))?.unseen.isEmpty == true }
    }

    func testTheFirstReadOnAMacRaisesNoVerdictThatCameBefore() async throws {
        let release = try await publish()
        _ = try await call(["store", "reject", release.id, "No."], on: "admin")

        let next = await watch(on: "author").check()

        XCTAssertEqual(raised, [])
        XCTAssertEqual(next, clock.time.addingTimeInterval(StoreWatch.storeEvery))
    }

    func testASignOutStopsTheWatchAndForgetsWhatItKept() async throws {
        _ = try await publish()
        let watch = watch(on: "author")
        _ = await watch.check()
        try places("author").account.remove()

        let next = await watch.check()

        XCTAssertNil(next)
        XCTAssertNil(watch.record)
        XCTAssertFalse(FileManager.default.fileExists(atPath: StoreWatch.file(in: places("author")).path))
    }

    func testAnAdminWhoseSpotHearsProposalsLearnsOfANewOneEveryFiveMinutes() async throws {
        hears = true
        let watch = watch(on: "admin")
        let first = await watch.check()
        _ = try await publish()

        _ = await watch.check()

        XCTAssertEqual(first, clock.time.addingTimeInterval(StoreWatch.queueEvery))
        XCTAssertEqual(raised, ["openspot.store.proposal"])
    }

    func testTheOwnerMayRemoveTheirSpotUntilItIsRemovedAndAnotherAccountMayNot() async throws {
        let cups = SpotListing(try await approve(publish()))
        try places("reader").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))
        let author = watch(on: "author")
        let reader = watch(on: "reader")
        _ = await author.check()
        _ = await reader.check()
        XCTAssertEqual(author.removals.right(toRemove: cups), .owner)
        XCTAssertNil(reader.removals.right(toRemove: cups))
        XCTAssertNil(author.removals.right(toRemove: SpotListing(spot: "cups", account: "another")))

        _ = try await call(["store", "remove", "cups"], on: "author")
        _ = await author.check()

        XCTAssertNil(author.removals.right(toRemove: cups))
    }

    func testAnAccountThatJudgedAReleaseMayRemoveEachSpot() async throws {
        let release = try await publish()
        let cups = SpotListing(release)
        let admin = watch(on: "admin")
        _ = await admin.check()
        XCTAssertNil(admin.removals.right(toRemove: cups))

        _ = try await approve(release)
        _ = await admin.check()

        XCTAssertEqual(admin.removals.right(toRemove: cups), .admin)
        XCTAssertEqual(raised, [])
    }

    private func approve(_ release: StoreRelease) async throws -> StoreRelease {
        _ = try await call(["store", "approve", release.id], on: "admin")
        return release
    }

    func testACheckReadsThePublicListAndTheLedgerOnceEach() async throws {
        hears = true
        _ = try await publish()
        let asks = relay.asks

        _ = await watch(on: "admin").check()

        XCTAssertEqual(relay.asks - asks, 2)
    }

    func testTheWatchSleepsUntilItsDueAndChecksAgain() async throws {
        let release = try await publish()
        let watch = watch(on: "author")
        watch.wake()
        try await wait("the watch sleeps toward its due", until: { self.clock.isSleeping(for: StoreWatch.pendingEvery) })
        _ = try await call(["store", "approve", release.id], on: "admin")

        clock.advance(by: StoreWatch.pendingEvery)

        try await wait("the watch checks again at its due", until: { self.raised == ["openspot.store.verdict cups"] })
        watch.stop()
    }
}
