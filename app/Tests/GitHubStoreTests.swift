import XCTest
@testable import OpenspotCore

@MainActor
final class GitHubStoreTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var owner = ""
    private var published: [String: SpotProof] = [:]
    private let first = String(repeating: "a", count: 40)
    private let second = String(repeating: "b", count: 40)

    override func setUp() async throws {
        root = try temporaryFolder()
        owner = "friend\(UUID().uuidString.prefix(8).lowercased())"
        let trash = root.appendingPathComponent("trash", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        places = AppPlaces(
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": core.path],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-github-\(UUID().uuidString)") ?? .standard,
            trash: { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)) },
            defaultConfig: nil,
            fetch: Fetch(configuration: FakeWeb.configuration, wait: 30)
        )
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("timer.spot/timer.sh"), toml: "title = 'Timer'")
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var core: URL { root.appendingPathComponent("core", isDirectory: true) }

    private func answer(_ url: String, _ status: Int, _ body: Data = Data()) {
        FakeWeb.answers.withLock { $0[url] = .init(status: status, body: body, headers: [:]) }
    }

    private func branch(_ ref: String, at commit: String?) {
        let url = "https://api.github.com/repos/\(owner)/spots/commits/\(ref)"
        if let commit { answer(url, 200, Data(commit.utf8)) } else { answer(url, 422) }
    }

    private func publish(_ files: [String: String], at commit: String) async throws {
        let work = root.appendingPathComponent("publish-\(commit.prefix(4))-\(UUID().uuidString)", isDirectory: true)
        let top = work.appendingPathComponent("spots-\(commit)", isDirectory: true)
        for (path, toml) in files {
            let name = (path as NSString).lastPathComponent
            try "#!/bin/sh\necho \(name)\n".writeScript(to: top.appendingPathComponent(path).appendingPathComponent(SpotID(path: name).name + ".sh"), toml: toml)
            published[path] = try top.appendingPathComponent(path).signSpot(over: published[path])
        }
        let archive = work.appendingPathComponent("archive.tar.gz")
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/tar"), arguments: ["-czf", archive.path, "-C", work.path, top.lastPathComponent])
        answer("https://codeload.github.com/\(owner)/spots/tar.gz/\(commit)", 200, try Data(contentsOf: archive))
    }

    private func run(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path), input: { "" })))()
    }

    private func listed() -> [String] {
        places.foundStores(in: places.config.read()).filter { $0.link != nil }.flatMap { $0.spots().map(\.id) }.sorted()
    }

    func testEachFormOfALinkReadsTheSameRepositoryAndFolder() {
        let folder = GitHubLink(owner: "celishq", repo: "openspot", path: "examples")
        let branch = GitHubLink(owner: "celishq", repo: "openspot", ref: "main", path: "examples")

        XCTAssertEqual(GitHubLink.readings(of: "celishq/openspot/examples"), [folder])
        XCTAssertEqual(GitHubLink.readings(of: "github.com/celishq/openspot/examples"), [folder])
        XCTAssertEqual(GitHubLink.readings(of: "https://github.com/celishq/openspot.git"), [GitHubLink(owner: "celishq", repo: "openspot")])
        XCTAssertEqual(GitHubLink.readings(of: "https://github.com/celishq/openspot/tree/main/examples").first, branch)
        XCTAssertEqual(
            GitHubLink.readings(of: "https://github.com/celishq/openspot/tree/feat/x/examples").map(\.ref), ["feat", "feat/x", "feat/x/examples"]
        )
        XCTAssertEqual(
            GitHubLink.readings(of: "https://github.com/celishq/openspot/blob/main/examples/clock.spot/clock.sh").first,
            GitHubLink(owner: "celishq", repo: "openspot", ref: "main", path: "examples/clock.spot")
        )
        XCTAssertEqual(GitHubLink.readings(of: "/Users/me/Spots"), [])
        XCTAssertEqual(GitHubLink.readings(of: "openspot"), [])
    }

    func testASummaryNamesTheRepositoryItsFolderAndItsBranch() {
        XCTAssertEqual(GitHubLink.readings(of: "github.com/celishq/openspot/tree/main/examples").first?.summary, "celishq/openspot · examples · branch main")
        XCTAssertEqual(GitHubLink.readings(of: "celishq/openspot").first?.summary, "celishq/openspot · default branch")
    }

    func testAFolderNarrowsALinkWithinItsOwnFolder() throws {
        let repo = try XCTUnwrap(GitHubLink.readings(of: "celishq/openspot").first)
        let branch = try XCTUnwrap(GitHubLink.readings(of: "github.com/celishq/openspot/tree/main/examples").first)

        XCTAssertEqual(repo.narrowed(to: " /examples/ "), GitHubLink(owner: "celishq", repo: "openspot", path: "examples"))
        XCTAssertEqual(repo.narrowed(to: ""), repo)
        XCTAssertEqual(branch.narrowed(to: "clock.spot/clock.sh"), GitHubLink(owner: "celishq", repo: "openspot", ref: "main", path: "examples/clock.spot"))
        XCTAssertEqual(GitHubLink.readings(of: repo.narrowed(to: "examples").text).first?.path, "examples")
    }

    func testAnUnknownBranchIsRefusedWithItsReasonFromTheWindow() async throws {
        branch("nope", at: nil)
        let store = Store(places: places)

        let failure = await store.addSource("https://github.com/\(owner)/spots/tree/nope")

        XCTAssertEqual(failure, "GitHub has no public repository or branch at https://github.com/\(owner)/spots/tree/nope.")
        XCTAssertEqual(places.config.read().stores, [])
    }

    func testARepositoryStoreListsEachSpotAtAnyDepthAndNothingInsideASpot() async throws {
        branch("HEAD", at: first)
        try await publish([
            "examples/clock.spot": "title = 'Clock'", "docs/deep/paste.spot": "title = 'Paste'", "box.spot": "title = 'Box'", "box.spot/inner.spot": "title = 'Inner'",
            ".hidden/secret.spot": "title = 'Secret'",
        ], at: first)

        let added = try await run(["store", "add", "\(owner)/spots"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(added.output, "Added the store spots with 3 spots.\n")
        XCTAssertEqual(listed(), ["box", "clock", "paste"])
    }

    func testALinkWithAFolderListsOnlyTheSpotsUnderIt() async throws {
        branch("main", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'", "docs/paste.spot": "title = 'Paste'"], at: first)

        let added = try await run(["store", "add", "https://github.com/\(owner)/spots/tree/main/examples"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(listed(), ["clock"])
        XCTAssertTrue(try String(contentsOf: places.config.url, encoding: .utf8).contains("ref = \"main\""))
        let folders = try await run(["store", "folders"])
        XCTAssertTrue(folders.output.contains("https://github.com/\(owner)/spots/tree/main/examples"), folders.output)
    }

    func testTwoSpotsOfOneNameBothListAndTheSecondTakesANewID() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'", "tests/seed/clock.spot": "title = 'Seed clock'"], at: first)

        _ = try await run(["store", "add", "\(owner)/spots"])

        XCTAssertEqual(listed(), ["clock", "clock-2"])
        let copy = try XCTUnwrap(places.foundStores(in: places.config.read()).first { $0.link != nil }?.fetch("clock-2"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: copy.appendingPathComponent("clock.sh").path))
    }

    func testGetInstallsASpotOfAGitHubStore() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        _ = try await run(["store", "add", "\(owner)/spots"])

        let got = try await run(["store", "get", "clock"])

        XCTAssertEqual(got.code, 0, got.errors)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot/clock.sh").path))
    }

    func testTheLockRecordsTheStoreAndTheFolderOfASpotAndItsPageNamesTheStore() async throws {
        branch("main", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        _ = try await run(["store", "add", "https://github.com/\(owner)/spots/tree/main/examples"])

        _ = try await run(["store", "get", "clock"])

        XCTAssertEqual(try places.lock.entries().map(\.source), ["github:\(owner)/spots@main:examples#clock.spot"])
        let store = Store(places: places)
        await store.open("clock")
        XCTAssertEqual(store.page?.from, "From spots · examples")
    }

    func testAFetchThatFailsKeepsTheCopyItHad() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        _ = try await run(["store", "add", "\(owner)/spots"])
        branch("HEAD", at: second)
        answer("https://codeload.github.com/\(owner)/spots/tar.gz/\(second)", 404)
        let source = try XCTUnwrap(places.foundStores(in: places.config.read()).first { $0.link != nil })

        do {
            try await source.github?.refresh(fetch: places.fetch, now: Date(timeIntervalSince1970: 0), force: true)
            XCTFail("a fetch with no archive took its place")
        } catch {}

        XCTAssertEqual(listed(), ["clock"])
    }

    func testAFolderWithNoSpotIsNoStore() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)

        let added = try await run(["store", "add", "\(owner)/spots/missing"])

        XCTAssertNotEqual(added.code, 0)
        XCTAssertTrue(added.errors.contains("has no folder missing"), added.errors)
        XCTAssertEqual(listed(), [])
    }

    func testAnUnknownBranchSaysThatGitHubHasNoSuchBranch() async throws {
        for ref in ["nope", "nope/examples"] { branch(ref, at: nil) }

        let added = try await run(["store", "add", "https://github.com/\(owner)/spots/tree/nope/examples"])

        XCTAssertNotEqual(added.code, 0)
        XCTAssertTrue(added.errors.contains("GitHub has no public repository or branch"), added.errors)
    }

    func testRemoveDropsTheStoreByItsLink() async throws {
        branch("HEAD", at: first)
        try await publish(["clock.spot": "title = 'Clock'"], at: first)
        _ = try await run(["store", "add", "\(owner)/spots"])

        let removed = try await run(["store", "remove", "github.com/\(owner)/spots"])

        XCTAssertEqual(removed.code, 0, removed.errors)
        XCTAssertEqual(removed.output, "Removed the store spots.\n")
        XCTAssertEqual(listed(), [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: places.config.keptStores.path), [], "the kept copy of a removed store stayed on disk")
    }

    private func asked(_ url: String) -> Int {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == url }.count }
    }

    private var commits: String { "https://api.github.com/repos/\(owner)/spots/commits/HEAD" }

    private func installedClock() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        _ = try await run(["store", "add", "\(owner)/spots"])
        _ = try await run(["store", "get", "clock"])
        branch("HEAD", at: second)
        try await publish(["examples/clock.spot": "title = 'Clock'\ndetail = 'New'"], at: second)
        let record = places.config.keptStores.appendingPathComponent(".\(owner)-spots.json")
        try String(contentsOf: record, encoding: .utf8).replacingOccurrences(of: #""checked":[0-9.e+-]+"#, with: #""checked":0"#, options: .regularExpression)
            .write(to: record, atomically: true, encoding: .utf8)
    }

    func testAPushedChangeReachesAnInstalledCopyThatYouDidNotEdit() async throws {
        try await installedClock()

        let updated = try await run(["store", "update", "clock"])

        XCTAssertEqual(updated.code, 0, updated.errors)
        XCTAssertTrue(try String(contentsOf: spots.appendingPathComponent("clock.spot/spot.toml"), encoding: .utf8).contains("New"), updated.output)
    }

    func testAnEditedCopyTakesNoPushedChange() async throws {
        try await installedClock()
        try "main = 'clock.sh'\ntitle = 'My clock'".write(to: spots.appendingPathComponent("clock.spot/spot.toml"), atomically: true, encoding: .utf8)

        _ = try await run(["store", "update", "clock"])

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("clock.spot/spot.toml"), encoding: .utf8), "main = 'clock.sh'\ntitle = 'My clock'")
    }

    func testAStoreIsCheckedAtMostOnceAnHourAndAnUnchangedCommitDownloadsNothing() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        _ = try await run(["store", "add", "\(owner)/spots"])
        let source = try XCTUnwrap(places.foundStores(in: places.config.read()).first { $0.link != nil })
        let copy = try XCTUnwrap(source.github)
        let checked = try XCTUnwrap(copy.readRecord()?.checked)

        let soon = try await copy.refresh(fetch: places.fetch, now: checked.addingTimeInterval(60))
        let later = try await copy.refresh(fetch: places.fetch, now: checked.addingTimeInterval(2 * 3600))

        XCTAssertFalse(soon)
        XCTAssertFalse(later)
        XCTAssertEqual(asked(commits), 3)
        XCTAssertEqual(asked("https://codeload.github.com/\(owner)/spots/tar.gz/\(first)"), 1)
    }

    func testListChecksTheStoreAndShowsThePushedSpot() async throws {
        try await installedClock()
        try await publish(["examples/clock.spot": "title = 'Clock'", "examples/paste.spot": "title = 'Paste'"], at: second)

        let list = try await run(["store", "list"])

        XCTAssertTrue(list.output.contains("item=paste"), list.output)
    }

    func testARestoreFetchesTheCopyOfAStoreWhoseCopyIsGone() async throws {
        try await installedClock()
        try FileManager.default.removeItem(at: places.config.keptStores)
        try FileManager.default.removeItem(at: spots.appendingPathComponent("clock.spot"))

        let restored = try await run(["spot", "add", "--yes"])

        XCTAssertEqual(restored.code, 0, restored.errors)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot/clock.sh").path))
    }

    func testAddSourceTakesALinkAndShowsTheStoreByItsRepository() async throws {
        branch("main", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        let store = Store(places: places)
        await store.read()

        await store.addSource("https://github.com/\(owner)/spots/tree/main/examples")

        let source = try XCTUnwrap(store.sources.first { $0.link != nil })
        XCTAssertEqual(store.place, .source(source))
        XCTAssertEqual(source.name, "spots · examples")
        XCTAssertEqual(store.cards.map(\.id), ["clock"])
        await store.open("clock")
        XCTAssertEqual(store.page?.from, "From \(owner)/spots")
        await store.removeSource(source)
        XCTAssertEqual(places.config.read().stores, [])
    }

    func testAStoreNeverFetchedIsMissingUntilTryAgainFetchesIt() async throws {
        let link = GitHubLink(owner: owner, repo: "spots")
        _ = try places.config.change { $0.add(store: .github(GitHubStore(link: link, folder: places.config.keptStores.appendingPathComponent(link.folderName, isDirectory: true)))) }
        answer(commits, 503)
        let store = Store(places: places)
        await store.read()
        let source = try XCTUnwrap(store.sources.first { $0.link != nil })
        XCTAssertEqual(store.state(of: source), .unfetched)
        branch("HEAD", at: first)
        try await publish(["clock.spot": "title = 'Clock'"], at: first)

        await store.retry(source)

        XCTAssertEqual(store.state(of: source), .ready)
        store.choose(.source(source))
        XCTAssertEqual(store.cards.map(\.id), ["clock"])
    }
}
