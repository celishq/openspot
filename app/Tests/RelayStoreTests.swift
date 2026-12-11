import XCTest
@testable import OpenspotCore

@MainActor
final class RelayStoreTests: XCTestCase {
    private var root: URL!
    private var relay: FakeRelay!
    private var server: FakeBlobServer!

    override func setUp() async throws {
        root = try temporaryFolder()
        relay = FakeRelay(admins: [try DemoAccount.bob.key().publicKey])
        server = FakeBlobServer()
        let folder = spots(of: "author").appendingPathComponent("cups.spot", isDirectory: true)
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: folder.appendingPathComponent("cups.sh"), toml: "title = 'Cups'")
        try Data("# Cups\n\n![Cup](cup.png)\n".utf8).write(to: folder.appendingPathComponent("readme.md"))
        try Data("png".utf8).write(to: folder.appendingPathComponent("cup.png"))
        try places("author").account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
        try places("admin").account.keep(AccountRecord(key: DemoAccount.bob.key(), isBackedUp: true, handle: "bob"))
    }

    private func spots(of mac: String) -> URL {
        root.appendingPathComponent("\(mac)/spots", isDirectory: true)
    }

    private func places(_ mac: String, isOnline: Bool = true) -> AppPlaces {
        let (relay, server) = (relay!, server!)
        let none = root.appendingPathComponent("none", isDirectory: true).path
        return AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("\(mac)/config").path, "OPENSPOT_SPOTS": spots(of: mac).path, "OPENSPOT_STORE": none, "OPENSPOT_CORE": none,
            ],
            home: root.appendingPathComponent(mac, isDirectory: true), defaults: UserDefaults(suiteName: "openspot-test-\(UUID().uuidString)") ?? .standard,
            trash: { try FileManager.default.removeItem(at: $0) }, defaultConfig: nil,
            network: isOnline ? StoreNetwork(relay: { _ in relay }, blobs: { _ in server }) : nil
        )
    }

    private func call(_ words: [String], on mac: String) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places(mac), app: FakeRunningApp())
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private func published() async throws -> StoreRelease {
        let answer = try await call(["spot", "publish", "cups", "--store"], on: "author")
        XCTAssertEqual(answer.code, 0, answer.errors)
        return try StoreRelease(event: XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).last))
    }

    private func approved() async throws -> StoreRelease {
        let release = try await published()
        let answer = try await call(["store", "approve", release.id], on: "admin")
        XCTAssertEqual(answer.output, "Approved Cups Version 1 in relay.openspot.sh.\n", answer.errors)
        return release
    }

    private func listed(on mac: String) async throws -> [String] {
        let places = places(mac)
        try await places.relayStore(in: places.config.read()).refresh(network: XCTUnwrap(places.network), now: Date(), force: true)
        return StoreSource.relay(places.relayStore(in: places.config.read())).spots().map(\.id)
    }

    private func tree(_ folder: URL) throws -> [String: String] {
        var found: [String: String] = [:]
        let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey])
        while let url = walk?.nextObject() as? URL {
            guard (try url.resourceValues(forKeys: [.isDirectoryKey])).isDirectory != true else { continue }
            let path = String(url.standardizedFileURL.path.dropFirst(folder.standardizedFileURL.path.count))
            found[path] = FileHash.hex(of: try Data(contentsOf: url)) + (FileManager.default.isExecutableFile(atPath: url.path) ? " 755" : " 644")
        }
        return found
    }

    func testTheStoreIsProductionUnlessTheConfigOrTheEnvironmentNamesAnother() throws {
        let local = Config(text: "[store]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\n")

        let standard = RelayStore.standard(environment: [:], config: Config(), keptIn: root)
        let configured = RelayStore.standard(environment: [:], config: local, keptIn: root)
        let given = RelayStore.standard(environment: ["OPENSPOT_RELAY": "ws://relay.test", "OPENSPOT_BLOSSOM": "http://blobs.test"], config: local, keptIn: root)

        XCTAssertEqual(local.faults, [])
        XCTAssertEqual([standard.relay, standard.blossom].map(\.absoluteString), ["wss://relay.openspot.sh", "https://blossom.openspot.sh"])
        XCTAssertEqual([configured.relay, configured.blossom].map(\.absoluteString), ["ws://localhost:8787", "http://localhost:8788"])
        XCTAssertEqual([given.relay, given.blossom].map(\.absoluteString), ["ws://relay.test", "http://blobs.test"])
    }

    func testPublishUploadsOnlyTheMissingFilesAndPostsAReleaseWhoseXIsTheProofsSha256() async throws {
        let picture = Data("png".utf8)
        server.keep(picture, as: FileHash.hex(of: picture))

        let answer = try await call(["spot", "publish", "cups", "--store"], on: "author")

        XCTAssertEqual(answer.code, 0, answer.errors)
        let event = try XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).first)
        let release = try StoreRelease(event: event)
        XCTAssertEqual(answer.output, "Published Cups Version 1 to relay.openspot.sh. Its event is \(event.id).\n")
        XCTAssertEqual(event.value(of: "x"), FileHash.hex(of: Data(release.proof.text.utf8)))
        XCTAssertEqual(event.value(of: "proof"), release.proof.text)
        XCTAssertEqual(event.value(of: "m"), "application/x-ndjson")
        XCTAssertEqual(event.value(of: "url"), "https://blossom.openspot.sh/\(FileHash.hex(of: Data(release.proof.text.utf8)))")
        XCTAssertEqual(event.value(of: "i"), "cups")
        XCTAssertEqual(event.value(of: "version"), "1")
        XCTAssertEqual(event.publicKey, release.last.event.publicKey)
        let wanted = Set(release.last.files.map { FileHash.blobName(of: $0.hash) } + [FileHash.hex(of: Data(release.proof.text.utf8))])
        XCTAssertEqual(Set(server.uploaded), wanted.subtracting([FileHash.hex(of: picture)]))
        XCTAssertEqual(server.uploaded.count, wanted.count - 1)
    }

    func testAStrangersListHidesAProposedReleaseAndAnApprovalListsIt() async throws {
        let release = try await published()

        let before = try await listed(on: "reader")
        let proposed = try await call(["store", "proposed"], on: "admin")
        let stranger = try await call(["store", "proposed"], on: "author")
        let hidden = try await call(["store", "approve", release.id], on: "author")
        _ = try await call(["store", "approve", release.id], on: "admin")
        let after = try await listed(on: "reader")
        let refused = try await call(["store", "approve", release.id], on: "author")

        XCTAssertEqual(before, [])
        XCTAssertTrue(proposed.output.contains(release.id), proposed.output + proposed.errors)
        XCTAssertTrue(proposed.output.contains("@alice"), proposed.output)
        XCTAssertTrue(stranger.output.hasPrefix("relay.openspot.sh shows no proposed release to your key"), stranger.output + stranger.errors)
        XCTAssertEqual(hidden.code, 1)
        XCTAssertEqual(after, ["cups"])
        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "relay.test refused it: restricted: only an admin approves a release.\n")
    }

    func testGetInstallsAByteIdenticalFolderAndRecordsItsRelease() async throws {
        let release = try await approved()
        let written = root.appendingPathComponent("written", isDirectory: true)
        let wrote = try await call(["spot", "publish", "cups", written.path], on: "author")

        let got = try await call(["store", "get", "cups", "--yes"], on: "reader")

        XCTAssertEqual(wrote.code, 0, wrote.errors)
        XCTAssertEqual(got.code, 0, got.errors)
        let installed = try tree(spots(of: "reader").appendingPathComponent("cups.spot"))
        XCTAssertEqual(installed, try tree(written.appendingPathComponent("cups.spot")))
        XCTAssertNotNil(installed["/\(SpotProof.folder)/\(SpotProof.fileName)"])
        let entry = try XCTUnwrap(places("reader").lock.entries().first { $0.holds("cups") })
        XCTAssertEqual(entry.source, "store:\(release.id)")
    }

    func testABlobWithAWrongHashIsRefused() async throws {
        let release = try await approved()
        let script = try XCTUnwrap(release.last.files.first { $0.path == "cups.sh" })
        server.keep(Data("#!/bin/sh\necho 'title=Not cups'\n".utf8), as: FileHash.blobName(of: script.hash))

        let got = try await call(["store", "get", "cups", "--yes"], on: "reader")

        XCTAssertEqual(got.code, 1)
        XCTAssertTrue(got.errors.contains("gave a file whose sha256 is not \(FileHash.blobName(of: script.hash))"), got.errors)
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots(of: "reader").appendingPathComponent("cups.spot").path))
    }

    func testTheStoreShowsTheKeptCopyOfferedWithNoNetwork() async throws {
        let release = try await approved()
        _ = try await listed(on: "reader")
        let script = try XCTUnwrap(release.last.files.first { $0.path == "cups.sh" })

        let store = Store(places: places("reader", isOnline: false))
        await store.read()

        XCTAssertEqual(store.offered.map(\.id), ["cups"])
        XCTAssertEqual(store.offered.first?.version, "1")
        XCTAssertFalse(server.fetched.contains(FileHash.blobName(of: script.hash)))
        let card = places("reader").relayStore(in: Config()).folder.appendingPathComponent("cups.spot")
        XCTAssertEqual(try Data(contentsOf: card.appendingPathComponent("cup.png")), Data("png".utf8))
        do {
            try await places("reader", isOnline: false).getStoreSpot("cups")
            XCTFail("Get took the spot with no network.")
        } catch {
            XCTAssertEqual(error as? StoreFault, .noNetwork)
        }
    }
    func testASpotsLockEntryOfTheStoreReadsTheStoreOfTheConfig() throws {
        let places = places("reader")
        try FileManager.default.createDirectory(at: places.config.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("[store]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\n".utf8).write(to: places.config.url)
        let source = SpotSource(recorded: "store:abc", builtIn: nil, keptStores: places.config.keptStores)

        let store = try XCTUnwrap(places.lock.relayStore(for: source))

        XCTAssertEqual(source, .relay(event: "abc"))
        XCTAssertEqual(source.text, "store:abc")
        XCTAssertEqual([store.relay, store.blossom].map(\.absoluteString), ["ws://localhost:8787", "http://localhost:8788"])
    }

    func testAnInstallFromTheStoreWithNoListingIsRefused() throws {
        let places = places("reader")
        let store = places.relayStore(in: places.config.read())
        let folder = store.folder.appendingPathComponent("cups.spot", isDirectory: true)
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: folder.appendingPathComponent("cups.sh"), toml: "title = 'Cups'")
        try Data(#"{"blossom":"http://blobs.test","listings":[],"checked":0}"#.utf8).write(to: store.folder.deletingLastPathComponent().appendingPathComponent(".relay.json"))
        let catalog = SpotCatalog(places: places, config: places.config.read(), stores: [.relay(store)])

        XCTAssertThrowsError(try catalog.install("cups", in: places, from: .relay(store))) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "The store lists no release of Cups, so Openspot installed nothing. Open the Store again, then try again.")
        }
    }
    func testACardCarriesItsProofAndNoBlobsAndGetFetchesItsSpotOnce() async throws {
        let release = try await approved()
        _ = try await listed(on: "reader")
        let places = places("reader")
        let store = places.relayStore(in: Config())
        let card = store.folder.appendingPathComponent("cups.spot")
        let blobs = card.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName)
        let read = { await StorePlace.source(.relay(store)).readPage("cups", in: places, opened: nil, tools: SwiftBuild(tools: self.root), now: Date()) }

        let shown = await read()
        XCTAssertEqual(SpotProof(installedIn: card), release.proof)
        XCTAssertFalse(FileManager.default.fileExists(atPath: blobs.path))
        XCTAssertEqual(shown?.isCard, true)
        XCTAssertEqual(shown?.releases.count, 1)
        try await places.getStoreSpot("cups")
        let fetched = server.fetched.count
        try await places.getStoreSpot("cups")

        XCTAssertEqual(server.fetched.count, fetched)
        XCTAssertTrue(FileManager.default.fileExists(atPath: blobs.path))
        let whole = await read()
        XCTAssertEqual(whole?.isCard, false)
    }
    func testSharePublishesThePackageItShared() async throws {
        let places = places("author")
        let record = try XCTUnwrap(places.account.record())
        let spot = try XCTUnwrap(places.spots.scan().spots.first { $0.id == "cups" })
        let release = try await NextRelease(spot, in: places.spots, owner: record.account, places: places)
        let signed = try await release.signed { (record, try DemoAccount.alice.key()) }
        let (package, proof) = try XCTUnwrap(signed)
        try "#!/bin/sh\necho 'title=Mugs'\n".writeScript(to: spot.url, toml: "title = 'Cups'")
        var shared = SharedSpot(file: root.appendingPathComponent("cups.spot.zip"), symbol: "cup", author: places.readAuthor(account: proof.last.account, handle: "alice"))
        shared.package = package
        shared.publication = Publication(places: places, account: Account(store: places.account, allows: { _ in true }))

        _ = try await shared.answer(["publish"])

        let published = try StoreRelease(event: XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).last))
        XCTAssertEqual(published.proof, proof)
    }
}
