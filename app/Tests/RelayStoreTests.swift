import XCTest
@testable import OpenspotCore

@MainActor
final class RelayStoreTests: XCTestCase {
    private var root: URL!
    private var relay: FakeRelay!
    private var server: FakeBlobServer!
    private var other: FakeRelay!

    override func setUp() async throws {
        root = try temporaryFolder()
        relay = FakeRelay(admins: [try DemoAccount.bob.key().publicKey])
        server = FakeBlobServer()
        other = FakeRelay(admins: [try DemoAccount.bob.key().publicKey])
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
        let (relay, server, other) = (relay!, server!, other!)
        let none = root.appendingPathComponent("none", isDirectory: true).path
        return AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("\(mac)/config").path, "OPENSPOT_SPOTS": spots(of: mac).path, "OPENSPOT_CORE": none,
            ],
            home: root.appendingPathComponent(mac, isDirectory: true), defaults: UserDefaults(suiteName: "openspot-test-\(UUID().uuidString)") ?? .standard,
            trash: { try FileManager.default.removeItem(at: $0) }, defaultConfig: nil,
            network: isOnline ? StoreNetwork(relay: { $0.host() == "other.test" ? other : relay }, blobs: { _ in server }) : nil
        )
    }

    private func call(_ words: [String], on mac: String, isOnline: Bool = true, app: FakeRunningApp = FakeRunningApp()) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places(mac, isOnline: isOnline), app: app)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private func approved() async throws -> StoreRelease {
        let release = try await publish()
        let answer = try await call(["store", "approve", release.id], on: "admin")
        XCTAssertEqual(answer.output, "Approved Cups Version 1 in relay.openspot.sh.\n", answer.errors)
        return release
    }

    private func publish(_ id: String = "cups", on mac: String = "author") async throws -> StoreRelease {
        let answer = try await call(["spot", "publish", id, "--store"], on: mac)
        XCTAssertEqual(answer.code, 0, answer.errors)
        return try StoreRelease(event: XCTUnwrap(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).last))
    }

    private func approve(_ release: StoreRelease) async throws -> StoreRelease {
        let answer = try await call(["store", "approve", release.id], on: "admin")
        XCTAssertEqual(answer.code, 0, answer.errors)
        return release
    }

    private func change(_ id: String, to words: String, on mac: String = "author", asking: Bool = false) throws {
        let title = id.prefix(1).uppercased() + id.dropFirst()
        let toml = "title = '\(title)'" + (asking ? "\nuses = { apps = '' }" : "")
        try "#!/bin/sh\necho 'title=\(words)'\n".writeScript(to: spots(of: mac).appendingPathComponent("\(id).spot/\(id).sh"), toml: toml)
    }

    private func hide(_ releases: [StoreRelease]) async throws -> [(hash: String, data: Data)] {
        var hidden: [(hash: String, data: Data)] = []
        for release in releases {
            let hash = try scriptHash(of: release, release.last.spot + ".sh")
            let data = try await server.blob(hash)
            hidden.append((hash, try XCTUnwrap(data)))
            server.drop(hash)
        }
        return hidden
    }

    private func source(of id: String, on mac: String = "reader") throws -> String? {
        try places(mac).lock.entries().first { $0.holds(id) }?.source
    }

    private func updatesOfTwo() async throws -> (cups: StoreRelease, mugs: StoreRelease, first: StoreRelease) {
        try "#!/bin/sh\necho 'title=Mugs'\n".writeScript(to: spots(of: "author").appendingPathComponent("mugs.spot/mugs.sh"), toml: "title = 'Mugs'")
        let first = try await approve(publish("cups"))
        _ = try await approve(publish("mugs"))
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        _ = try await call(["store", "get", "mugs", "--yes"], on: "reader")
        try change("cups", to: "Cups 2")
        try change("mugs", to: "Mugs 2")
        let cups = try await approve(publish("cups"))
        let mugs = try await approve(publish("mugs"))
        _ = try await listed(on: "reader")
        return (cups, mugs, first)
    }

    private func scriptHash(of release: StoreRelease, _ path: String) throws -> String {
        try FileHash.blobName(of: XCTUnwrap(release.last.files.first { $0.path == path }).hash)
    }

    private func listed(on mac: String) async throws -> [String] {
        let places = places(mac)
        try await places.defaultStore(in: places.config.read()).refresh(network: XCTUnwrap(places.network), now: Date(), within: 0)
        return StoreSource.relay(places.defaultStore(in: places.config.read())).spots().map(\.id)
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
        let local = Config(text: "[[stores]]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\ndefault = true\n")

        let standard = RelayStore.defaultStore(environment: [:], config: Config(), servers: .of(devState: "", choice: nil), keptIn: root)
        let configured = RelayStore.defaultStore(environment: [:], config: local, servers: .of(devState: "", choice: nil), keptIn: root)
        let given = RelayStore.defaultStore(environment: ["OPENSPOT_RELAY": "ws://relay.test", "OPENSPOT_BLOSSOM": "http://blobs.test"], config: local, servers: .of(devState: "", choice: nil), keptIn: root)

        XCTAssertEqual(local.faults, [])
        XCTAssertEqual([standard.relay, standard.blossom].map(\.absoluteString), ["wss://relay.openspot.sh", "https://blossom.openspot.sh"])
        XCTAssertEqual([configured.relay, configured.blossom].map(\.absoluteString), ["ws://localhost:8787", "http://localhost:8788"])
        XCTAssertEqual([given.relay, given.blossom].map(\.absoluteString), ["ws://relay.test", "http://blobs.test"])
    }

    func testADebugBuildsStoreIsLocalUnlessTheConfigOrTheEnvironmentNamesAnother() throws {
        let production = Config(text: "[[stores]]\nrelay = \"wss://relay.openspot.sh\"\nblossom = \"https://blossom.openspot.sh\"\ndefault = true\n")
        let debug = root.appendingPathComponent("dev-state").path

        let standard = RelayStore.defaultStore(environment: [:], config: Config(), servers: .of(devState: debug, choice: nil), keptIn: root)
        let configured = RelayStore.defaultStore(environment: [:], config: production, servers: .of(devState: debug, choice: nil), keptIn: root)
        let given = RelayStore.defaultStore(environment: ["OPENSPOT_RELAY": "ws://relay.test", "OPENSPOT_BLOSSOM": "http://blobs.test"], config: production, servers: .of(devState: debug, choice: nil), keptIn: root)

        XCTAssertEqual(production.faults, [])
        XCTAssertEqual([standard.relay, standard.blossom].map(\.absoluteString), ["ws://localhost:8787", "http://localhost:8787"])
        XCTAssertEqual([configured.relay, configured.blossom].map(\.absoluteString), ["wss://relay.openspot.sh", "https://blossom.openspot.sh"])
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

    func testPublishOfAReleaseTheStoreHoldsPostsNothingAndUploadsNothing() async throws {
        let release = try await publish()
        let uploads = server.uploaded.count

        let again = try await call(["spot", "publish", "cups", "--store"], on: "author")

        XCTAssertEqual(again.code, 0, again.errors)
        XCTAssertEqual(again.output, "Cups Version 1 is already in relay.openspot.sh. Its event is \(release.id).\n")
        XCTAssertEqual(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).map(\.id), [release.id])
        XCTAssertEqual(server.uploaded.count, uploads)
    }

    func testAStrangersListHidesAProposedReleaseItsAuthorSeesItAndAnApprovalListsIt() async throws {
        let release = try await publish()

        let before = try await listed(on: "reader")
        let proposed = try await call(["store", "proposed"], on: "admin")
        let own = try await call(["store", "proposed"], on: "author")
        let hidden = try await call(["store", "approve", release.id], on: "author")
        _ = try await call(["store", "approve", release.id], on: "admin")
        let after = try await listed(on: "reader")
        let refused = try await call(["store", "approve", release.id], on: "author")

        XCTAssertEqual(before, [])
        XCTAssertTrue(proposed.output.contains(release.id), proposed.output + proposed.errors)
        XCTAssertTrue(proposed.output.contains("@alice"), proposed.output)
        XCTAssertTrue(own.output.contains(release.id), own.output + own.errors)
        XCTAssertEqual(hidden.code, 1)
        XCTAssertEqual(after, ["cups"])
        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "relay.test refused it: restricted: only an admin approves or rejects a release.\n")
    }

    func testProposedSignsInWithNoTouchIDAndPrintsEachWaitingReleaseAsJSON() async throws {
        let release = try await publish()
        let app = FakeRunningApp()

        let answer = try await call(["store", "proposed", "--json"], on: "admin", app: app)
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(answer.output.utf8)) as? [[String: Any]], answer.output + answer.errors)
        let asked = await app.asked

        XCTAssertEqual(asked, [])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?["event"] as? String, release.id)
        XCTAssertEqual(rows.first?["title"] as? String, "Cups")
        XCTAssertEqual(rows.first?["author"] as? String, "@alice")
        XCTAssertEqual(rows.first?["created"] as? Int, release.event.createdAt)
        XCTAssertEqual(rows.first?["tests"] as? Bool, false)
    }

    func testProposedSaysThatAReleaseHasTests() async throws {
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: spots(of: "author").appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Cups'\ntest = 'sh tests/run.sh'")
        try "#!/bin/sh\ntrue\n".writeScript(to: spots(of: "author").appendingPathComponent("cups.spot/tests/run.sh"))
        _ = try await publish()

        let json = try await call(["store", "proposed", "--json"], on: "admin")
        let text = try await call(["store", "proposed"], on: "admin")
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.output.utf8)) as? [[String: Any]], json.output + json.errors)

        XCTAssertEqual(rows.first?["tests"] as? Bool, true)
        XCTAssertTrue(text.output.contains("tests=yes"), text.output)
    }

    func testARejectionHoldsAReleaseBackWithItsReasonAndAnApprovalAfterItListsIt() async throws {
        let release = try await publish()
        let app = FakeRunningApp()

        let empty = try await call(["store", "reject", release.id, " "], on: "admin")
        let rejected = try await call(["store", "reject", release.id, "It reads the clipboard without saying so."], on: "admin", app: app)
        let asked = await app.asked
        let waiting = try await call(["store", "proposed", "--json"], on: "admin")
        let held = try await listed(on: "reader")
        let byAuthor = try await call(["store", "reject", release.id, "No."], on: "author")
        _ = try await approve(release)
        let listedAgain = try await listed(on: "reader")

        XCTAssertEqual(empty.code, 2, empty.errors)
        XCTAssertEqual(rejected.output, "Rejected Cups Version 1 in relay.openspot.sh.\n", rejected.errors)
        XCTAssertEqual(asked, ["reject a release of the Store"])
        XCTAssertEqual(waiting.output, "[]\n")
        XCTAssertEqual(held, [])
        XCTAssertEqual(byAuthor.errors, "relay.test refused it: restricted: only an admin approves or rejects a release.\n")
        XCTAssertEqual(listedAgain, ["cups"])
    }

    func testReleasesListsEachOfYourReleasesWithItsStateAndTheReasonOfARejection() async throws {
        let release = try await publish()

        let waiting = try await call(["store", "releases", "--json"], on: "author")
        _ = try await call(["store", "reject", release.id, "It reads the clipboard | without saying so."], on: "admin")
        let rejected = try await call(["store", "releases"], on: "author")
        let stranger = try await call(["store", "releases", "--json"], on: "reader")
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(waiting.output.utf8)) as? [[String: Any]], waiting.output + waiting.errors)

        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?["spot"] as? String, "cups")
        XCTAssertEqual(rows.first?["title"] as? String, "Cups")
        XCTAssertEqual(rows.first?["version"] as? Int, 1)
        XCTAssertEqual(rows.first?["state"] as? String, "waiting")
        XCTAssertEqual(rows.first?["event"] as? String, release.id)
        XCTAssertEqual(rejected.output, "spot=cups\ntitle=Cups\nversion=1\nstate=rejected\nevent=\(release.id)\nreason=It reads the clipboard | without saying so.\n\n", rejected.errors)
        XCTAssertEqual(stranger.output, "[]\n", stranger.errors)
    }

    func testTheOwnerRemovesTheirSpotSoTheStoreListsItNoMoreAndReleasesSaysRemoved() async throws {
        let release = try await approved()
        let app = FakeRunningApp()

        let before = try await listed(on: "reader")
        let removed = try await call(["store", "remove", "cups"], on: "author", app: app)
        let asked = await app.asked
        let after = try await listed(on: "reader")
        let own = try await call(["store", "releases"], on: "author")

        XCTAssertEqual(before, ["cups"])
        XCTAssertEqual(removed.output, "Removed Cups from relay.openspot.sh.\n", removed.errors)
        XCTAssertEqual(asked, ["remove a spot from the Store"])
        XCTAssertEqual(after, [])
        XCTAssertEqual(own.output, "spot=cups\ntitle=Cups\nversion=1\nstate=removed\nevent=\(release.id)\n\n", own.errors)
    }

    func testAnAdminRemovesASpotWithAReasonItsAuthorReadsAndANewVersionIsListedOnceApproved() async throws {
        _ = try await approved()

        let bare = try await call(["store", "remove", "cups"], on: "admin")
        let removed = try await call(["store", "remove", "cups", "It reads the clipboard without saying so."], on: "admin")
        let held = try await listed(on: "reader")
        let own = try await call(["store", "releases", "--json"], on: "author")
        try change("cups", to: "Cups 2")
        let next = try await publish()
        let waiting = try await listed(on: "reader")
        _ = try await approve(next)
        let back = try await listed(on: "reader")
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(own.output.utf8)) as? [[String: Any]], own.output + own.errors)

        XCTAssertEqual(bare.code, 1)
        XCTAssertEqual(bare.errors, "Cups isn't your spot, so give the reason its author reads: `openspot store remove cups <reason>`.\n")
        XCTAssertEqual(removed.output, "Removed Cups from relay.openspot.sh.\n", removed.errors)
        XCTAssertEqual(held, [])
        XCTAssertEqual(rows.first?["state"] as? String, "removed")
        XCTAssertEqual(rows.first?["reason"] as? String, "It reads the clipboard without saying so.")
        XCTAssertEqual(waiting, [])
        XCTAssertEqual(back, ["cups"])
    }

    func testRemoveOfAnotherAccountsSpotOrOfASpotTheStoreDoesNotShowSaysSo() async throws {
        _ = try await approved()
        try places("reader").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))

        let stranger = try await call(["store", "remove", "cups", "Spam."], on: "reader")
        let unknown = try await call(["store", "remove", "plates"], on: "author")
        let still = try await listed(on: "reader")

        XCTAssertEqual(stranger.errors, "relay.test refused it: restricted: only the owner of the spot or an admin removes it.\n")
        XCTAssertEqual(unknown.errors, "relay.openspot.sh shows you no spot `plates`. Run `openspot store releases` to see yours.\n")
        XCTAssertEqual(still, ["cups"])
    }

    func testStoreOpenOfAnEventChecksTheReleaseOpensItsPageAndPrintsTheFolderOfItsFiles() async throws {
        let release = try await publish()
        let app = FakeRunningApp()

        let answer = try await call(["store", "open", release.id], on: "admin", app: app)
        let opened = await app.opened
        let asked = await app.asked
        let folder = URL(fileURLWithPath: answer.output.trimmingCharacters(in: .newlines))

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(asked, [])
        XCTAssertEqual(opened.count, 1)
        XCTAssertTrue(opened.first?.hasPrefix("store proposal \(release.id) ") == true, opened.description)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("cups.spot/cups.sh").path), folder.path)
        XCTAssertTrue(try places("admin").lock.entries().isEmpty)
    }

    func testStoreOpenOfAnEventItsKeyDoesNotSeeSaysSo() async throws {
        let release = try await publish()

        let answer = try await call(["store", "open", release.id], on: "reader")

        XCTAssertEqual(answer.code, 1)
    }

    func testTheAuthorReadsTheStatusOfItsNewestReleaseWithNoTouchID() async throws {
        let release = try await publish()
        let places = places("author")
        let own = OwnReleases(store: places.defaultStore(in: places.config.read()), network: try XCTUnwrap(places.network), account: Account(store: places.account, allows: { _ in false }))

        let waiting = try await own.read().first?.status
        _ = try await call(["store", "reject", release.id, "It reads the clipboard without saying so."], on: "admin")
        let rejected = try await own.read().first?.status
        _ = try await approve(release)
        let approved = try await own.read().first

        XCTAssertEqual(waiting, .waiting)
        XCTAssertEqual(rejected, .rejected(reason: "It reads the clipboard without saying so."))
        XCTAssertEqual(approved?.status, .approved)
        XCTAssertEqual(approved?.version, 1)
    }

    func testTheStorePublishesASpotOnce() async throws {
        let store = Store(places: places("author"))
        let author = Account(store: places("author").account, allows: { _ in true })

        async let first = store.publish("cups", by: author)
        async let second = store.publish("cups", by: author)
        let said = await [first, second]

        XCTAssertEqual(said.compactMap { $0?.prefix(46) }, ["Published Cups Version 1 to relay.openspot.sh."])
        XCTAssertEqual(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).count, 1)
        XCTAssertTrue(store.publishing.isEmpty)
    }

    func testRemovingASpotOnItsPageTakesItOffTheListOnceAndSaysSo() async throws {
        _ = try await approved()
        _ = try await listed(on: "author")
        var said: [String] = []
        let store = Store(places: places("author"), toast: { said.append($0.words) })
        await store.read()
        XCTAssertEqual(store.offered.map(\.id), ["cups"])
        let author = Account(store: places("author").account, allows: { _ in true })
        let listing = try XCTUnwrap(store.offered.first?.listing)

        async let first: Void = store.remove("cups", listed: listing, reason: "", by: author)
        async let second: Void = store.remove("cups", listed: listing, reason: "", by: author)
        _ = await (first, second)

        XCTAssertEqual(store.offered.map(\.id), [])
        XCTAssertEqual(said, ["Removed Cups from relay.openspot.sh."])
        XCTAssertTrue(store.removing.isEmpty)
    }

    func testAnAdminsRemovalWithNoReasonLeavesTheSpotListedAndSaysWhy() async throws {
        _ = try await approved()
        _ = try await listed(on: "admin")
        var said: [String] = []
        let store = Store(places: places("admin"), toast: { said.append($0.words) })
        await store.read()

        let listing = try XCTUnwrap(store.offered.first?.listing)
        await store.remove("cups", listed: listing, reason: " ", by: Account(store: places("admin").account, allows: { _ in true }))

        XCTAssertEqual(store.offered.map(\.id), ["cups"])
        XCTAssertEqual(said.count, 1)
        XCTAssertTrue(said[0].contains("give the reason its author reads"), said[0])
    }

    func testASpotAnotherAccountReleasedFirstIsNotYoursToPublish() async throws {
        _ = try await approved()
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try places("reader").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))
        let reader = Store(places: places("reader"))
        let author = Store(places: places("author"))
        await reader.read()
        await author.read()

        let refused = try await call(["spot", "publish", "cups", "--store"], on: "reader")

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "Cups isn't yours to publish. Change it first, and it publishes as your own.\n")
        XCTAssertEqual(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).count, 1)
        XCTAssertEqual(reader.mine["cups"]?.ownership, .others)
        XCTAssertEqual(author.mine["cups"]?.ownership, .yours)
    }

    private func team() async throws -> (carol: String, first: StoreRelease) {
        let carol = AccountRecord(key: try DemoAccount.carol.key(), isBackedUp: true, handle: "carol")
        try places("carol").account.keep(carol)
        let id = try XCTUnwrap(carol.account)
        let added = try await call(["author", "add", "cups", id, "--yes"], on: "author")
        XCTAssertEqual(added.code, 0, added.errors)
        let first = try await approved()
        for mac in ["carol", "reader"] { _ = try await call(["store", "get", "cups", "--yes"], on: mac) }
        return (id, first)
    }

    private func edit(_ words: String, on mac: String) throws {
        try Data("#!/bin/sh\necho 'title=\(words)'\n".utf8).write(to: spots(of: mac).appendingPathComponent("cups.spot/cups.sh"))
    }

    func testAnAuthorPublishesTheNextVersionOfTheOwnersSpotAndPeopleTakeItAsAnUpdate() async throws {
        let (_, first) = try await team()
        try edit("Carol's cups", on: "carol")

        let update = try await approve(publish("cups", on: "carol"))
        let listed = try await listed(on: "reader")
        let taken = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(update.last.version, 2)
        XCTAssertEqual(SpotListing(update), SpotListing(first))
        XCTAssertEqual(listed, ["cups"])
        XCTAssertEqual(taken.code, 0, taken.errors)
        XCTAssertEqual(SpotProof(installedIn: spots(of: "reader").appendingPathComponent("cups.spot"))?.version, 2)
        let owner = Store(places: places("carol"))
        await owner.read()
        XCTAssertEqual(owner.mine["cups"]?.ownership, .yours)
    }

    func testTheOwnerReadsAnAuthorsReleaseAmongItsOwnAndPublishesTheUnchangedSpotWithNoFault() async throws {
        _ = try await team()
        try edit("Carol's cups", on: "carol")
        let update = try await publish("cups", on: "carol")
        let places = places("author")
        let own = OwnReleases(store: places.defaultStore(in: places.config.read()), network: try XCTUnwrap(places.network), account: Account(store: places.account, allows: { _ in false }))

        let waiting = try await own.read().first
        _ = try await approve(update)
        _ = try await self.listed(on: "author")
        try FileManager.default.removeItem(at: spots(of: "author").appendingPathComponent("cups.spot"))
        _ = try await call(["store", "get", "cups", "--yes"], on: "author")
        let again = try await call(["spot", "publish", "cups", "--store"], on: "author")

        XCTAssertEqual(waiting?.version, 2)
        XCTAssertEqual(waiting?.status, .waiting)
        XCTAssertEqual(again.code, 0, again.errors)
        XCTAssertEqual(again.output, "Cups Version 2 is already in relay.openspot.sh. Its event is \(update.id).\n")
        XCTAssertEqual(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).count, 2)
    }

    func testAnAuthorCannotChangeTheListOfAuthors() async throws {
        let (carol, _) = try await team()
        let folder = spots(of: "carol").appendingPathComponent("cups.spot")

        let refused = try await call(["author", "remove", "cups", carol], on: "carol")
        try Manifest.remove(author: carol, in: folder)
        let published = try await call(["spot", "publish", "cups", "--store"], on: "carol")

        let alice = try XCTUnwrap(places("author").account.record()?.account)
        XCTAssertEqual(refused.errors, "Only @alice·\(AccountChain.suffix(of: alice)), who owns Cups, changes its authors.\n")
        XCTAssertEqual(published.code, 1)
        XCTAssertTrue(published.errors.hasPrefix("Only @alice·\(AccountChain.suffix(of: alice)), who owns Cups, changes its authors."), published.errors)
    }

    func testASignedForkIsYoursToPublish() async throws {
        _ = try await approved()
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try places("reader").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))
        try change("cups", to: "Carol's cups", on: "reader")
        let folder = root.appendingPathComponent("signed", isDirectory: true)
        let signed = try await call(["spot", "publish", "cups", folder.path], on: "reader")
        XCTAssertEqual(signed.code, 0, signed.errors)

        let fork = try await call(["spot", "publish", folder.appendingPathComponent("cups.spot").path, "--store"], on: "reader")

        XCTAssertEqual(fork.code, 0, fork.errors)
    }

    func testAnEditedSpotOfAnotherAccountPublishesAsAFork() async throws {
        _ = try await approved()
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try places("reader").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))
        try change("cups", to: "Carol's cups", on: "reader")
        let reader = Store(places: places("reader"))
        await reader.read()

        let fork = try await call(["spot", "publish", "cups", "--store"], on: "reader")

        XCTAssertEqual(reader.mine["cups"]?.ownership, .yours)
        XCTAssertEqual(fork.code, 0, fork.errors)
    }

    func testACopyOfASpotThatShipsWithOpenspotIsNotYoursToPublish() async throws {
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: root.appendingPathComponent("none/cups.spot/cups.sh"), toml: "title = 'Cups'")
        let author = Store(places: places("author"))
        await author.read()

        let refused = try await call(["spot", "publish", "cups", "--store"], on: "author")

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "Cups comes with Openspot, so it isn't yours to publish.\n")
        XCTAssertTrue(relay.stored(RelayFilter(kinds: [StoreRelease.kind])).isEmpty)
        XCTAssertEqual(author.mine["cups"]?.ownership, .shipped)
    }

    func testOnlyASpotThatShipsWithOpenspotOrThatAnotherAccountReleasedFirstIsRefused() {
        XCTAssertEqual(SpotOwnership(proof: nil, isShipped: false, isEdited: false, account: nil), .yours)
        XCTAssertEqual(SpotOwnership(proof: nil, isShipped: true, isEdited: true, account: "me"), .shipped)
    }

    func testAProposalOffersApproveUntilItIsJudged() {
        var item = HubListItem(id: "cups", kind: .store(HubStoreSpot(Spot(id: "cups", name: "Cups", url: URL(fileURLWithPath: "/cups.spot")))), title: "Cups", line: "")
        item.store?.isInstalled = true
        let offer = { (state: Proposal.State) in
            item.take(Proposal(event: "event", title: "Cups Version 1", item: "cups", state: state))
            return item.offer
        }

        XCTAssertEqual(offer(.waiting), .approve)
        XCTAssertNil(item.act)
        XCTAssertEqual(offer(.judging(.rejected)), .approve)
        XCTAssertEqual(item.act?.title, "Rejecting")
        XCTAssertEqual(offer(.judged(.rejected))?.title, "Rejected")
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
        XCTAssertEqual(entry.source, "store:wss://relay.openspot.sh#\(release.id)")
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
        XCTAssertEqual(store.offered.first?.version, 1)
        XCTAssertFalse(server.fetched.contains(FileHash.blobName(of: script.hash)))
        let card = places("reader").defaultStore(in: Config()).folder.appendingPathComponent("cups.spot")
        XCTAssertEqual(try Data(contentsOf: card.appendingPathComponent("cup.png")), Data("png".utf8))
        do {
            try await places("reader", isOnline: false).getStoreSpot("cups")
            XCTFail("Get took the spot with no network.")
        } catch {
            XCTAssertEqual(error as? ServerFault, .noNetwork)
        }
    }
    func testAListWithNoNetworkPrintsTheKeptSpotsAndSaysThatTheStoreCannotBeReached() async throws {
        _ = try await approved()
        _ = try await listed(on: "reader")

        let list = try await call(["store", "list"], on: "reader", isOnline: false)

        XCTAssertTrue(list.output.contains("item=cups"), list.output)
        XCTAssertEqual(list.errors, "Openspot has no network here, so it can't reach the store.\n")
        XCTAssertEqual(list.code, 1)
    }

    func testAPlainOpenOfTheStoreShowsTheRelayStore() async throws {
        _ = try await approved()
        _ = try await listed(on: "reader")
        let places = places("reader", isOnline: false)
        let store = Store(places: places)

        let plain = await store.show(nil, search: nil)

        XCTAssertTrue(plain)
        XCTAssertEqual(store.place, .source(.relay(places.defaultStore(in: places.config.read()))))
    }

    func testASpotsLockEntryOfTheStoreReadsTheStoreOfTheConfig() throws {
        let places = places("reader")
        try FileManager.default.createDirectory(at: places.config.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("[[stores]]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\ndefault = true\n".utf8).write(to: places.config.url)
        let source = SpotSource(recorded: "store:ws://localhost:8787#abc", fetched: places.config.keptStores)

        let store = try XCTUnwrap(places.lock.relayStore(for: source))

        XCTAssertEqual(source, .relay(event: "abc", store: "ws://localhost:8787"))
        XCTAssertEqual(source.text, "store:ws://localhost:8787#abc")
        XCTAssertEqual([store.relay, store.blossom].map(\.absoluteString), ["ws://localhost:8787", "http://localhost:8788"])
        XCTAssertNil(places.lock.relayStore(for: SpotSource(recorded: "store:abc", fetched: places.config.keptStores)))
    }

    private func configure(_ mac: String, _ text: String) throws {
        let url = places(mac).config.url
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func testAnAddedStoreListsItsSpotsApartAndGetInstallsFromIt() async throws {
        let own = "[[stores]]\nrelay = \"ws://other.test\"\nblossom = \"http://other.test\"\ndefault = true\n"
        try configure("author", own)
        try configure("admin", own)
        try configure("reader", "[[stores]]\nrelay = \"ws://other.test\"\nblossom = \"http://other.test\"\n")
        let published = try await call(["spot", "publish", "cups", "--store"], on: "author")
        XCTAssertEqual(published.code, 0, published.errors)
        let release = try await approve(StoreRelease(event: XCTUnwrap(other.stored(RelayFilter(kinds: [StoreRelease.kind])).last)))
        let places = places("reader")

        await places.refreshStores(now: Date(), within: 0)
        let found = places.foundStores(in: places.config.read())
        let answer = try await call(["store", "get", "cups", "--yes"], on: "reader")

        XCTAssertEqual(found.map(\.name), ["relay.openspot.sh", "other.test"])
        XCTAssertEqual(found.map { $0.spots().map(\.id) }, [[], ["cups"]])
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(try source(of: "cups"), "store:ws://other.test#\(release.id)")
        XCTAssertEqual(places.lock.relayStore(for: .relay(event: release.id, store: "ws://other.test"))?.name, "other.test")
    }

    func testASpotInTwoStoresIsRefusedUnlessAStoreIsNamed() async throws {
        try configure("reader", "[[stores]]\nrelay = \"ws://other.test\"\nblossom = \"http://other.test\"\n")
        _ = try await approved()
        try configure("author", "[[stores]]\nrelay = \"ws://other.test\"\nblossom = \"http://other.test\"\ndefault = true\n")
        try configure("admin", "[[stores]]\nrelay = \"ws://other.test\"\nblossom = \"http://other.test\"\ndefault = true\n")
        let published = try await call(["spot", "publish", "cups", "--store"], on: "author")
        XCTAssertEqual(published.code, 0, published.errors)
        _ = try await approve(StoreRelease(event: XCTUnwrap(other.stored(RelayFilter(kinds: [StoreRelease.kind])).last)))

        let answer = try await call(["store", "get", "cups", "--yes"], on: "reader")

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Cups is in 2 stores, relay.openspot.sh and other.test, so Openspot installed nothing. To get it, open it in the Store.\n")
    }

    func testAnInstallFromTheStoreWithNoListingIsRefused() throws {
        let places = places("reader")
        let store = places.defaultStore(in: places.config.read())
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
        let store = places.defaultStore(in: Config())
        let card = store.folder.appendingPathComponent("cups.spot")
        let blobs = card.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName)
        let read = { await StorePlace.source(.relay(store)).readPage("cups", in: places, opened: nil, tools: SwiftBuild(tools: self.root), now: Date()) }

        let shown = await read()
        XCTAssertEqual(SpotProof(installedIn: card), release.proof)
        XCTAssertFalse(FileManager.default.fileExists(atPath: blobs.path))
        XCTAssertEqual(shown?.isCard, true)
        XCTAssertEqual(shown?.history.releases.count, 1)
        try await places.getStoreSpot("cups")
        let fetched = server.fetched.count
        try await places.getStoreSpot("cups")

        XCTAssertEqual(server.fetched.count, fetched)
        XCTAssertTrue(FileManager.default.fileExists(atPath: blobs.path))
        let whole = await read()
        XCTAssertEqual(whole?.isCard, false)
    }
    func testACardOfAJavaScriptSpotIsListedAlsoWhereACopyLacksItsProgram() async throws {
        let folder = spots(of: "author").appendingPathComponent("mugs.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("title = 'Mugs'\nmain = 'mugs.js'\n".utf8).write(to: folder.appendingPathComponent("spot.toml"))
        try Data("export default { show: () => [{ frame: \"\", title: \"Mugs\" }] }\n".utf8).write(to: folder.appendingPathComponent("mugs.js"))
        _ = try await approve(publish("mugs"))

        let first = try await listed(on: "reader")
        XCTAssertEqual(first, ["mugs"])
        let store = try places("reader").defaultStore(in: Config())
        try FileManager.default.removeItem(at: store.folder.appendingPathComponent("mugs.spot/mugs.js"))

        let healed = try await listed(on: "reader")
        XCTAssertEqual(healed, ["mugs"])
    }

    func testOpeningTheStorePageOfACardFetchesItsFilesBehindALoader() async throws {
        _ = try await approved()
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))
        await store.read()

        let shown = await store.show("cups", search: nil)

        XCTAssertTrue(shown)
        XCTAssertTrue(store.isFetchingPage)
        try await wait("the page shows the fetched spot") { store.page?.isCard == false && !store.isFetchingPage }
        XCTAssertFalse(store.page?.trust.isEmpty ?? true)
        XCTAssertTrue(try places("reader").lock.entries().isEmpty)
    }

    func testTheFilesOfASpotAreFetchedEightAtOnce() async throws {
        for index in 0..<16 {
            try Data("picture \(index)".utf8).write(to: spots(of: "author").appendingPathComponent("cups.spot/\(index).png"))
        }
        _ = try await approved()
        _ = try await listed(on: "reader")
        let places = places("reader")
        let held = server.holdBlobs()
        defer { held.finish() }

        let download = Task { try await places.getStoreSpot("cups") }
        try await wait("eight files are asked for at once") { self.server.mostReadsAtOnce == 8 }
        held.finish()
        try await download.value

        XCTAssertEqual(server.mostReadsAtOnce, 8)
        XCTAssertFalse(RelayStore.isCard(places.defaultStore(in: Config()).folder.appendingPathComponent("cups.spot")))
    }

    func testAStorePageShowsWhileTheFilesOfAnEarlierVersionAreStillFetched() async throws {
        let earlier = try scriptHash(of: try await approved(), "cups.sh")
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        let held = server.holdBlobs(only: earlier)
        defer { held.finish() }
        let store = Store(places: places("reader"))
        await store.read()
        let blob = places("reader").defaultStore(in: Config()).folder.appendingPathComponent("cups.spot/\(SpotProof.folder)/\(SpotProof.blobsName)/\(earlier)")

        _ = await store.show("cups", search: nil)

        try await wait("the page shows the newest version") { store.page?.isCard == false && !store.isFetchingPage }
        XCTAssertFalse(FileManager.default.fileExists(atPath: blob.path))
        held.finish()
        try await wait("the earlier version's file follows") { FileManager.default.fileExists(atPath: blob.path) }
        XCTAssertEqual(store.page?.isCard, false)
    }

    func testAReleaseThatLandsWhileAnEarlierVersionIsFetchedIsFetchedToo() async throws {
        let earlier = try scriptHash(of: try await approved(), "cups.sh")
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))
        await store.read()
        let held = server.holdBlobs(only: earlier)
        defer { held.finish() }
        _ = await store.show("cups", search: nil)
        try await wait("the page shows version 2") { store.page?.isCard == false }
        try change("cups", to: "Cups 3")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        await store.read()

        try await wait("the page shows version 3") { store.page?.isCard == false && store.page?.history.releases.count == 3 }
    }

    func testAGetWhoseSpotANewerReleaseReplacesWhileAnEarlierVersionIsFetchedFails() async throws {
        let earlier = try scriptHash(of: try await approved(), "cups.sh")
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        let places = places("reader")
        let copy = places.defaultStore(in: Config())
        let network = try XCTUnwrap(places.network)
        let held = server.holdBlobs(only: earlier)
        defer { held.finish() }
        let download = Task { try await copy.get("cups.spot", network: network) }
        try await wait("the earlier version's file is asked for") { self.server.fetched.contains(earlier) }
        try change("cups", to: "Cups 3")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        held.finish()

        do {
            try await download.value
            XCTFail("the get passed on a spot it did not fetch")
        } catch {
            XCTAssertEqual(ServerFault(error).errorDescription, "The Store changed its release of Cups, so Openspot took nothing. Try again.")
        }
    }

    func testAnInstallAsksOnceForAnEarlierFileThatTheServerLacks() async throws {
        let earlier = try scriptHash(of: try await approved(), "cups.sh")
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        server.drop(earlier)

        let answer = try await call(["store", "get", "cups", "--yes"], on: "reader")

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(server.fetched.filter { $0 == earlier }.count, 1)
    }

    func testAnInstallWhileAnEarlierVersionIsFetchedKeepsItsFilesAndAsksForEachOnce() async throws {
        let earlier = try scriptHash(of: try await approved(), "cups.sh")
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))
        await store.read()
        let held = server.holdBlobs(only: earlier)
        defer { held.finish() }
        store.fetch("cups")
        try await wait("the earlier version's file is asked for") { self.server.fetched.contains(earlier) }

        let install = Task { await store.install("cups", at: PanelCell(row: 0, column: 0)) }
        held.finish()
        _ = await install.value

        XCTAssertEqual(try places("reader").lock.entries().count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots(of: "reader").appendingPathComponent("cups.spot/\(SpotProof.folder)/\(SpotProof.blobsName)/\(earlier)").path))
        XCTAssertEqual(server.fetched.filter { $0 == earlier }.count, 1)
    }

    func testADroppedCardFetchesItsFilesThenInstallsWithNoPageOpen() async throws {
        _ = try await approved()
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))
        await store.read()
        store.fetch("cups")

        await store.install("cups", at: PanelCell(row: 0, column: 0))

        XCTAssertEqual(try places("reader").lock.entries().count, 1)
        XCTAssertNil(store.page)
    }

    func testTheStorePageOfAFetchedSpotShowsNoLoaderWhileAHoverChecksIt() async throws {
        _ = try await approved()
        _ = try await listed(on: "reader")
        try await places("reader").getStoreSpot("cups")
        let store = Store(places: places("reader"))
        await store.read()
        _ = await store.show("cups", search: nil)

        store.fetch("cups")

        XCTAssertEqual(store.page?.isCard, false)
        XCTAssertFalse(store.isFetchingPage)
    }

    func testAHoveredStoreRowFetchesItsSpotWithNoPageOpen() async throws {
        _ = try await approved()
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))
        await store.read()
        let card = places("reader").defaultStore(in: Config()).folder.appendingPathComponent("cups.spot")

        store.fetch("cups")

        try await wait("the hovered spot is fetched") { !RelayStore.isCard(card) }
        XCTAssertNil(store.page)
        XCTAssertTrue(try places("reader").lock.entries().isEmpty)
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

    func testAnApprovedNewerReleaseOfTheSameAccountIsAnUpdateThatStoreUpdateInstalls() async throws {
        _ = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try change("cups", to: "Cups 2", asking: true)
        let next = try await approve(publish())
        let written = root.appendingPathComponent("written", isDirectory: true)
        let wrote = try await call(["spot", "publish", "cups", written.path], on: "author")
        _ = try await listed(on: "reader")

        let list = try await call(["store", "list"], on: "reader")
        let waiting = try await call(["store", "update"], on: "reader")
        let updated = try await call(["store", "update", "cups", "--yes"], on: "reader")

        XCTAssertEqual(waiting.output, "Cups waits for your yes. Run `openspot store update cups` to see what it adds.\n", waiting.errors)
        XCTAssertEqual(wrote.code, 0, wrote.errors)
        XCTAssertEqual(next.last.version, 2)
        XCTAssertTrue(list.output.contains("copy=update"), list.output)
        XCTAssertEqual(updated.code, 0, updated.errors)
        XCTAssertTrue(updated.output.hasPrefix("Updated Cups to its version of "), updated.output)
        XCTAssertEqual(try tree(spots(of: "reader").appendingPathComponent("cups.spot")), try tree(written.appendingPathComponent("cups.spot")))
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(next.id)")
    }

    func testANewerReleaseOfAnotherAccountIsNoUpdate() async throws {
        let first = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try places("other").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))
        try FileManager.default.createDirectory(at: spots(of: "other"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: spots(of: "reader").appendingPathComponent("cups.spot"), to: spots(of: "other").appendingPathComponent("cups.spot"))
        try change("cups", to: "Carol's cups", on: "other")
        let fork = try await approve(publish(on: "other"))
        _ = try await listed(on: "reader")

        let list = try await call(["store", "list"], on: "reader")
        let updated = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(fork.last.version, 2)
        XCTAssertNotEqual(fork.proof.owner.id, first.proof.owner.id)
        XCTAssertFalse(list.output.contains("copy="), list.output)
        XCTAssertEqual(updated.output, "Each spot is up to date.\n", updated.errors)
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
    }

    func testANewerReleaseNotApprovedIsNoUpdate() async throws {
        let first = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try change("cups", to: "Cups 2")
        _ = try await publish()
        _ = try await listed(on: "reader")

        let updated = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(updated.output, "Each spot is up to date.\n", updated.errors)
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
    }

    func testUpdateAllInstallsEachUpdateShownAndNothingThatChangedSince() async throws {
        try "#!/bin/sh\necho 'title=Mugs'\n".writeScript(to: spots(of: "author").appendingPathComponent("mugs.spot/mugs.sh"), toml: "title = 'Mugs'")
        _ = try await approve(publish("cups"))
        let mugs = try await approve(publish("mugs"))
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        _ = try await call(["store", "get", "mugs", "--yes"], on: "reader")
        try change("cups", to: "Cups 2")
        try change("mugs", to: "Mugs 2")
        let cups = try await approve(publish("cups"))
        let next = try await approve(publish("mugs"))
        _ = try await listed(on: "reader")
        var toasts: [String] = []
        let store = Store(places: places("reader"), toast: { toasts.append($0.words) })
        let hidden = try await hide([cups, next])
        await store.read()
        for blob in hidden { server.keep(blob.data, as: blob.hash) }
        let shown = store.updates.map(\.id)
        let waited = try source(of: "cups")
        try change("mugs", to: "Mugs 3", asking: true)
        _ = try await approve(publish("mugs"))
        _ = try await listed(on: "reader")

        await store.updateAll()

        XCTAssertEqual(shown, ["cups", "mugs"])
        XCTAssertNotEqual(waited, "store:wss://relay.openspot.sh#\(cups.id)")
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(cups.id)")
        XCTAssertEqual(try source(of: "mugs"), "store:wss://relay.openspot.sh#\(mugs.id)")
        XCTAssertEqual(toasts.count, 1)
        XCTAssertTrue(toasts.first?.contains("Updated Cups") == true, toasts.joined())
        XCTAssertTrue(toasts.first?.contains("Mugs changed after you looked at it") == true, toasts.joined())
    }

    func testWithNoNetworkTheStoreShowsNoUpdateAndNoFailure() async throws {
        let first = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        var toasts: [String] = []
        let store = Store(places: places("reader", isOnline: false), toast: { toasts.append($0.words) })

        await store.read()

        XCTAssertEqual(store.updates, [])
        XCTAssertEqual(toasts, [])
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
    }

    func testUpdateOfChosenRowsInstallsOnlyTheReleasesShown() async throws {
        let (cups, next, _) = try await updatesOfTwo()
        let mugs = try XCTUnwrap(try source(of: "mugs"))
        var toasts: [String] = []
        let store = Store(places: places("reader"), toast: { toasts.append($0.words) })
        let hidden = try await hide([cups, next])
        await store.read()
        for blob in hidden { server.keep(blob.data, as: blob.hash) }
        try change("mugs", to: "Mugs 3", asking: true)
        _ = try await approve(publish("mugs"))
        _ = try await listed(on: "reader")

        await store.update(["cups", "mugs"])

        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(cups.id)")
        XCTAssertEqual(try source(of: "mugs"), mugs)
        XCTAssertEqual(toasts.count, 1)
        XCTAssertTrue(toasts.first?.contains("Updated Cups") == true, toasts.joined())
        XCTAssertTrue(toasts.first?.contains("Mugs changed after you looked at it") == true, toasts.joined())
    }

    func testUpdateOfARelaySpotFetchesItBeforeItsAskAndInstallsNothingChangedSince() async throws {
        let first = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try change("cups", to: "Cups 2", asking: true)
        let next = try await approve(publish())
        _ = try await listed(on: "reader")
        var toasts: [String] = []
        let store = Store(places: places("reader"), toast: { toasts.append($0.words) })
        let card = places("reader").defaultStore(in: Config()).folder.appendingPathComponent("cups.spot")
        let hidden = try await hide([next])
        await store.read()
        for blob in hidden { server.keep(blob.data, as: blob.hash) }
        let wasCard = RelayStore.isCard(card)
        XCTAssertEqual(store.updates.map(\.id), ["cups"])
        XCTAssertEqual(store.offered.first { $0.id == "cups" }?.copy, .update)

        await store.update("cups")
        guard case .update? = store.ask else { return XCTFail("No ask of the update") }
        let isCard = RelayStore.isCard(card)
        try change("cups", to: "Cups 3", asking: true)
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        await store.confirm()

        XCTAssertTrue(wasCard)
        XCTAssertFalse(isCard)
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
        XCTAssertEqual(toasts, ["The file changed after you looked at it, so Openspot added nothing. Open it again to see it."])
        XCTAssertEqual(store.updates.map(\.id), ["cups"])
    }

    func testStoreUpdateWithAnUnreachableRelayPrintsItsLineAndUpdatesFromTheKeptCopy() async throws {
        let (cups, mugs, _) = try await updatesOfTwo()
        relay.goDown()

        let updated = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(updated.code, 1)
        XCTAssertTrue(updated.errors.hasSuffix("Openspot can't reach relay.test.\n"), updated.errors)
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(cups.id)")
        XCTAssertEqual(try source(of: "mugs"), "store:wss://relay.openspot.sh#\(mugs.id)")
    }

    func testStoreUpdateWithAMissingBlobPrintsItsLineAndUpdatesTheOthers() async throws {
        let (cups, mugs, first) = try await updatesOfTwo()
        server.drop(try scriptHash(of: cups, "cups.sh"))

        let updated = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(updated.code, 1)
        XCTAssertTrue(updated.errors.contains("Openspot did not update Cups. The store's Blossom server has no file cups.sh of Cups, so Openspot took nothing.\n"), updated.errors)
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
        XCTAssertEqual(try source(of: "mugs"), "store:wss://relay.openspot.sh#\(mugs.id)")
    }

    func testStoreUpdateWithAFileThatBreaksItsProofPrintsItsLineAndUpdatesTheOthers() async throws {
        let (cups, mugs, first) = try await updatesOfTwo()
        let hash = try scriptHash(of: cups, "cups.sh")
        server.keep(Data("#!/bin/sh\necho 'title=Not cups'\n".utf8), as: hash)

        let updated = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(updated.code, 1)
        XCTAssertTrue(updated.errors.contains("Openspot did not update Cups. The store's Blossom server gave a file whose sha256 is not \(hash), so Openspot took nothing.\n"), updated.errors)
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
        XCTAssertEqual(try source(of: "mugs"), "store:wss://relay.openspot.sh#\(mugs.id)")
    }

    func testARelayUpdateWithNoNewPowerInstallsOnRefresh() async throws {
        _ = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try change("cups", to: "Cups 2")
        let next = try await approve(publish())
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))

        await store.read()

        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(next.id)")
        XCTAssertEqual(store.updates, [])
    }

    func testARelayUpdateThatAddsAPowerWaitsAndShowsUpdate() async throws {
        let first = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try change("cups", to: "Cups 2", asking: true)
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))

        await store.read()
        await store.open("cups")

        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
        XCTAssertEqual(store.updates.map(\.id), ["cups"])
        XCTAssertEqual(store.page?.copy, .update)
    }

    func testAStoreReadHashesAnInstalledSpotAgainOnlyWhenItsFolderChanges() async throws {
        _ = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        let spots = spots(of: "reader")
        let store = Store(places: places("reader"))
        await store.read()
        let walks = SpotDigest.walks.withLock { $0[spots.path] }
        XCTAssertNotNil(walks)

        await store.read()
        XCTAssertEqual(SpotDigest.walks.withLock { $0[spots.path] }, walks)

        try "#!/bin/sh\necho edited\n".write(to: spots.appendingPathComponent("cups.spot/cups.sh"), atomically: true, encoding: .utf8)
        await store.read()
        XCTAssertEqual(store.mine["cups"]?.copy, .edited)
    }

    private func formerBuiltIn(_ id: String) throws -> URL {
        let folder = spots(of: "reader").appendingPathComponent("\(id).spot", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: spots(of: "author").appendingPathComponent("\(id).spot"), to: folder)
        let entry = SpotLock.Entry(source: "openspot:\(id).spot", commit: nil, paths: ["\(id).spot"], hash: nil, uses: [], revision: "2026-12-07T10:16Z-772cccc")
        let lock = places("reader").lock.url
        try FileManager.default.createDirectory(at: lock.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode([entry]).write(to: lock)
        return folder
    }

    func testASpotOfTheFormerBuiltInStoreIsNotEditedWhenItMatchesItsRelayRelease() async throws {
        _ = try await approve(publish())
        _ = try formerBuiltIn("cups")
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))

        await store.read()

        XCTAssertNotNil(store.mine["cups"])
        XCTAssertNotEqual(store.mine["cups"]?.copy, .edited)
    }

    func testASpotOfTheFormerBuiltInStoreShowsTheDayOfItsRelayRelease() async throws {
        let release = try await approve(publish())
        _ = try formerBuiltIn("cups")
        _ = try await listed(on: "reader")
        let store = Store(places: places("reader"))

        await store.read()

        let day = SpotRevision(date: Date(timeIntervalSince1970: TimeInterval(release.event.createdAt)), hash: "0000000").day(now: Date())
        XCTAssertEqual(store.mine["cups"]?.updated, day)
        XCTAssertNotEqual(day, SpotRevision(text: "2026-12-07T10:16Z-772cccc")?.day(now: Date()))
    }

    func testRevertOfAnEditedSpotOfTheFormerBuiltInStoreInstallsItsRelayRelease() async throws {
        let release = try await approve(publish())
        let folder = try formerBuiltIn("cups")
        let script = folder.appendingPathComponent("cups.sh")
        try "#!/bin/sh\necho mine\n".write(to: script, atomically: true, encoding: .utf8)
        _ = try await listed(on: "reader")
        var toasts: [String] = []
        let store = Store(places: places("reader"), toast: { toasts.append($0.words) })
        await store.read()
        let mark = store.mine["cups"]?.copy

        await store.revert("cups")
        guard case .revert? = store.ask else { return XCTFail("No ask of the revert: \(toasts)") }
        await store.confirm()

        XCTAssertEqual(mark, .edited)
        XCTAssertEqual(try String(contentsOf: script, encoding: .utf8), "#!/bin/sh\necho 'title=Cups'\n", toasts.joined(separator: "\n"))
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(release.id)")
        XCTAssertNotEqual(store.mine["cups"]?.copy, .edited)
    }

    func testAChangedProgramOfAViewIsAnEditAndAViewBuiltOnThisMacIsNone() async throws {
        let source = Data("struct Cup {}\n".utf8)
        let program = ViewSource(path: "cup.swift", text: source).libraryPath
        try source.write(to: spots(of: "author").appendingPathComponent("cups.spot/cup.swift"))
        try Data("built".utf8).write(to: spots(of: "author").appendingPathComponent("cups.spot").appendingPathComponent(program))
        let release = try await approve(publish())
        XCTAssertTrue(release.last.files.contains { $0.path == program })
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        let folder = spots(of: "reader").appendingPathComponent("cups.spot")
        let copy = { try await self.call(["store", "list"], on: "reader").output.split(separator: "\n").first { $0.hasPrefix("copy=") }.map(String.init) }

        let fresh = try await copy()
        try Data("mine".utf8).write(to: folder.appendingPathComponent(ViewSource(path: "cup.swift", text: Data("other".utf8)).libraryPath))
        let built = try await copy()
        try Data("changed".utf8).write(to: folder.appendingPathComponent(program))
        let changed = try await copy()

        XCTAssertEqual([fresh, built, changed], [nil, nil, "copy=edited"])
    }

    func testASpotMissingFromYourSpotsComesBackAtItsNewestRelease() async throws {
        _ = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        try FileManager.default.removeItem(at: spots(of: "reader").appendingPathComponent("cups.spot"))
        try change("cups", to: "Cups 2")
        let newer = try await approve(publish())
        _ = try await listed(on: "reader")

        let restored = try await call(["spot", "add"], on: "reader")

        XCTAssertEqual(restored.output, "Added cups.\n", restored.errors)
        XCTAssertEqual(try String(contentsOf: spots(of: "reader").appendingPathComponent("cups.spot/cups.sh"), encoding: .utf8), "#!/bin/sh\necho 'title=Cups 2'\n")
        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(newer.id)")
        let copy = try await call(["store", "update", "cups"], on: "reader")
        XCTAssertEqual(copy.output, "Cups is up to date.\n", copy.errors)
    }

    func testAMissingSpotThatTheStoreNoLongerListsIsAFault() async throws {
        _ = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        let before = try source(of: "cups")
        try FileManager.default.removeItem(at: spots(of: "reader").appendingPathComponent("cups.spot"))
        _ = try await call(["store", "remove", "cups"], on: "author")
        _ = try await listed(on: "reader")

        let restored = try await call(["spot", "add"], on: "reader")

        XCTAssertEqual(restored.code, 1)
        XCTAssertEqual(restored.output, "")
        XCTAssertEqual(restored.errors, "cups: The Store lists no release of it, so Openspot added nothing.\n")
        XCTAssertEqual(try source(of: "cups"), before)
    }

    private func publishOneIDTwice() async throws -> (alice: StoreRelease, carol: StoreRelease) {
        try places("carol").account.keep(AccountRecord(key: DemoAccount.carol.key(), isBackedUp: true, handle: "carol"))
        try change("cups", to: "Carol", on: "carol")
        return try await (approve(publish()), approve(publish(on: "carol")))
    }

    private func words(of id: String) throws -> String {
        try String(contentsOf: spots(of: "reader").appendingPathComponent("\(id).spot/cups.sh"), encoding: .utf8)
    }

    func testTwoAccountsWithOneSpotIDBothShowAndEachCopyTakesTheUpdateOfItsOwn() async throws {
        let releases = try await publishOneIDTwice()

        let shown = try await listed(on: "reader").sorted()
        XCTAssertEqual(shown, ["cups", "cups-2"])
        for id in shown {
            let got = try await call(["store", "get", id, "--yes"], on: "reader")
            XCTAssertEqual(got.code, 0, got.errors)
        }
        let carol = try XCTUnwrap(shown.first { try self.words(of: $0).contains("Carol") })
        let alice = try XCTUnwrap(shown.first { $0 != carol })
        XCTAssertTrue(try words(of: alice).contains("Cups"))
        XCTAssertEqual(try source(of: carol), "store:wss://relay.openspot.sh#\(releases.carol.id)")
        let list = try await call(["store", "list"], on: "reader")
        XCTAssertFalse(list.output.contains("copy="), list.output)

        try change("cups", to: "Carol 2", on: "carol")
        _ = try await approve(publish(on: "carol"))
        let again = try await listed(on: "reader").sorted()
        let updated = try await call(["store", "update"], on: "reader")

        XCTAssertEqual(again, shown)
        XCTAssertEqual(updated.code, 0, updated.errors)
        XCTAssertTrue(try words(of: carol).contains("Carol 2"))
        XCTAssertTrue(try words(of: alice).contains("Cups"))
        XCTAssertEqual(try places("reader").spots.scan().files.map(\.id).sorted(), shown)
    }

    func testAnAdminRemovesTheReleaseOfThePageAndNotTheOtherOfItsID() async throws {
        let releases = try await publishOneIDTwice()
        let shown = try await listed(on: "admin")
        var said: [String] = []
        let store = Store(places: places("admin"), toast: { said.append($0.words) })
        await store.read()
        let card = try XCTUnwrap(store.offered.first { $0.author?.hasPrefix("@carol") == true })
        let listing = try XCTUnwrap(card.listing)

        await store.remove(card.id, listed: listing, reason: "A copy.", by: Account(store: places("admin").account, allows: { _ in true }))

        XCTAssertEqual(listing.account, releases.carol.proof.owner.id)
        XCTAssertEqual(said, ["Removed Cups from relay.openspot.sh."])
        XCTAssertEqual(store.offered.map(\.id), shown.filter { $0 != card.id })
        XCTAssertTrue(store.offered.first?.author?.hasPrefix("@alice") == true)
    }

    func testACopyKeptBesideYoursIsNotEditedAndItsUpdateKeepsItsID() async throws {
        _ = try await approve(publish())
        try "#!/bin/sh\necho mine\n".writeScript(to: spots(of: "reader").appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Mine'")
        let got = try await call(["store", "get", "cups", "--yes", "--keep-both"], on: "reader")
        XCTAssertEqual(got.output, "Installed Cups as cups-2.\n", got.errors)
        let list = try await call(["store", "list"], on: "reader")
        XCTAssertFalse(list.output.contains("copy=edited"), list.output)
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())

        _ = try await call(["store", "update"], on: "reader")

        XCTAssertTrue(try words(of: "cups-2").contains("Cups 2"))
        XCTAssertEqual(try words(of: "cups"), "#!/bin/sh\necho mine\n")
        XCTAssertEqual(try places("reader").spots.scan().files.map(\.id).sorted(), ["cups", "cups-2"])
    }

    func testADownloadThatANewerReleaseOvertookTakesNothing() async throws {
        let (_, mugs, _) = try await updatesOfTwo()
        let places = places("reader")
        let copy = places.defaultStore(in: places.config.read())
        let network = try XCTUnwrap(places.network)
        let before = server.fetched.count
        let held = server.holdBlobs()
        let download = Task { try await copy.get("mugs.spot", network: network) }
        try await wait("the download asks for a file") { self.server.fetched.count > before }
        try change("mugs", to: "Mugs 3")
        let next = try await approve(publish("mugs"))
        let refresh = Task { try await self.listed(on: "reader") }
        try await wait("the Store lists the newer release") { copy.listing(event: next.id) != nil }
        held.finish()
        _ = try await refresh.value

        do {
            try await download.value
            XCTFail("the download put the older release in place")
        } catch {
            XCTAssertEqual(ServerFault(error).errorDescription, "The Store changed its release of Mugs, so Openspot took nothing. Try again.")
        }

        XCTAssertNotEqual(mugs.id, next.id)
        XCTAssertEqual(SpotProof(installedIn: copy.folder.appendingPathComponent("mugs.spot"))?.last.id, next.last.id)
        let updated = try await call(["store", "update", "mugs"], on: "reader")
        XCTAssertEqual(updated.code, 0, updated.errors)
        XCTAssertEqual(try source(of: "mugs"), "store:wss://relay.openspot.sh#\(next.id)")
    }

    func testAnotherDefaultStoreShowsItsOwnSpotsAndNotTheKeptOnesOfTheLast() async throws {
        _ = try await approve(publish())
        let first = try await call(["store", "list"], on: "reader")
        XCTAssertTrue(first.output.contains("item=cups"), first.output)
        try configure("reader", "[[stores]]\nrelay = \"wss://other.test\"\nblossom = \"https://blobs.test\"\ndefault = true\n")

        let offline = try await call(["store", "list"], on: "reader", isOnline: false)
        let other = try await call(["store", "list"], on: "reader")

        XCTAssertFalse(offline.output.contains("item=cups"), offline.output)
        XCTAssertEqual(other.output, "", other.errors)
    }

    func testAKeptCopyWithNoRelayIsReadAgain() async throws {
        _ = try await approve(publish())
        _ = try await listed(on: "reader")
        let places = places("reader")
        let copy = places.defaultStore(in: places.config.read())
        let file = copy.folder.deletingLastPathComponent().appendingPathComponent(".relay.json")
        var record = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        record["relay"] = nil
        try JSONSerialization.data(withJSONObject: record).write(to: file)
        XCTAssertFalse(copy.holds())

        let list = try await call(["store", "list"], on: "reader")

        XCTAssertTrue(list.output.contains("item=cups"), list.output)
        XCTAssertTrue(copy.holds())
    }

    func testAChosenUpdateThatFailsLeavesTheOthersToUpdateAndTheStoreReadsAgain() async throws {
        let (cups, mugs, first) = try await updatesOfTwo()
        var toasts: [String] = []
        var changes = 0
        let store = Store(places: places("reader"), changed: { changes += 1 }, toast: { toasts.append($0.words) })
        let hidden = try await hide([cups, mugs])
        await store.read()
        XCTAssertEqual(store.updates.map(\.id), ["cups", "mugs"])
        server.keep(hidden[1].data, as: hidden[1].hash)
        changes = 0

        await store.update(["cups", "mugs"])

        XCTAssertEqual(try source(of: "cups"), "store:wss://relay.openspot.sh#\(first.id)")
        XCTAssertEqual(try source(of: "mugs"), "store:wss://relay.openspot.sh#\(mugs.id)")
        XCTAssertEqual(toasts, ["Updated Mugs to its version of \(SpotRevision(of: mugs.last).day(now: Date())).\nOpenspot did not update Cups. The store's Blossom server has no file cups.sh of Cups, so Openspot took nothing."])
        XCTAssertGreaterThan(changes, 0)
        XCTAssertEqual(store.updates.map(\.id), ["cups"])
    }

    private func shareSetup() async throws -> URL {
        _ = try await approve(publish())
        let file = root.appendingPathComponent("Work.setup")
        try places("author").config.change { $0.arrangement.set(isOnPanel: true, of: "cups") }
        _ = try await call(["setup", "new", "Work"], on: "author")
        let shared = try await call(["setup", "share", "Work", file.path], on: "author")
        XCTAssertEqual(shared.code, 0, shared.errors)
        return file
    }

    func testAddingASetupReviewsTheReleaseThatTheStoreGives() async throws {
        let file = try await shareSetup()
        try change("cups", to: "Cups 2", asking: true)
        _ = try await approve(publish())

        let asked = try await call(["spot", "add", file.path], on: "reader")

        XCTAssertTrue(asked.errors.contains("From the Store."), asked.errors)
        XCTAssertTrue(asked.errors.contains("apps"), asked.errors)
        let added = try await call(["spot", "add", file.path, "--yes"], on: "reader")
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(try places("reader").lock.entries().map(\.uses), [[.apps]])
    }

    func testAReleaseNewerThanTheReviewOfASetupIsLeftOut() async throws {
        let file = try await shareSetup()
        let places = places("reader")
        let setup = try await IncomingSetup.read(file, in: places, themes: ThemeFolder(config: places.config))
        try change("cups", to: "Cups 2", asking: true)
        _ = try await approve(publish())
        _ = try await listed(on: "reader")

        let said = try await setup.add(nil)

        XCTAssertTrue(said.contains("Left out Cups: The file changed after you looked at it"), said)
        XCTAssertEqual(try places.lock.entries(), [])
    }

    func testASetupWhoseStoreFileCannotBeReadComesFromTheFile() async throws {
        let file = try await shareSetup()
        _ = try await listed(on: "reader")

        let asked = try await call(["spot", "add", file.path], on: "reader", isOnline: false)

        XCTAssertTrue(asked.errors.contains("From this file, with no updates."), asked.errors)
        let added = try await call(["spot", "add", file.path, "--yes"], on: "reader", isOnline: false)
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertFalse(added.output.contains("Left out"), added.output)
    }

    func testAnEditedCopyIsAForkThatTakesNoUpdate() async throws {
        _ = try await approve(publish())
        _ = try await call(["store", "get", "cups", "--yes"], on: "reader")
        let script = spots(of: "reader").appendingPathComponent("cups.spot/cups.sh")
        try "#!/bin/sh\necho mine\n".write(to: script, atomically: true, encoding: .utf8)
        try change("cups", to: "Cups 2")
        _ = try await approve(publish())
        _ = try await listed(on: "reader")

        let list = try await call(["store", "list"], on: "reader")
        let refused = try await call(["store", "update", "cups"], on: "reader")

        XCTAssertTrue(list.output.contains("copy=edited"), list.output)
        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "Cups is edited, so it takes no update. Run `openspot store revert cups` to replace it with the version of its store.\n")
        XCTAssertEqual(try String(contentsOf: script, encoding: .utf8), "#!/bin/sh\necho mine\n")
    }
}
