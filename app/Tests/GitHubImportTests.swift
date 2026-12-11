import XCTest
@testable import OpenspotCore

@MainActor
final class GitHubImportTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var owner = ""
    private var published: [String: SpotProof] = [:]
    private var toasts: [String] = []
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
    private var repository: String { "https://github.com/\(owner)/spots" }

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
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private func store() -> Store {
        Store(places: places, toast: { [weak self] in self?.toasts.append($0.words) })
    }

    private func askedOfOwner() -> Int {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString.contains(owner) == true }.count }
    }

    private func installed(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: spots.appendingPathComponent("\(name).spot/\(name).sh").path)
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

    func testStoreAddRefusesAGitHubLinkAndSaysToImportIt() async throws {
        let added = try await run(["store", "add", repository])

        XCTAssertEqual(added.code, 1)
        XCTAssertTrue(added.errors.contains("`openspot store open --file \(repository)`"), added.errors)
        XCTAssertEqual(places.config.read().stores, [])
        XCTAssertEqual(askedOfOwner(), 0)
    }

    func testAnImportOfARepositoryListsEachSpotAtAnyDepthAndInstallsOnlyAfterTheReview() async throws {
        branch("HEAD", at: first)
        try await publish([
            "examples/clock.spot": "title = 'Clock'", "docs/deep/paste.spot": "title = 'Paste'", "box.spot": "title = 'Box'", "box.spot/inner.spot": "title = 'Inner'",
            ".hidden/secret.spot": "title = 'Secret'",
        ], at: first)
        let store = store()

        let shown = await store.show(source: repository)

        XCTAssertTrue(shown, toasts.joined())
        XCTAssertEqual(store.cards.map(\.id).sorted(), ["box", "clock", "paste"])
        XCTAssertEqual(store.page?.id, "box")
        await store.open("clock")
        XCTAssertFalse(installed("clock"))
        XCTAssertEqual(try places.lock.entries(), [])
        XCTAssertEqual(places.config.read().stores, [])
        await store.installPage()
        XCTAssertTrue(installed("clock"), toasts.joined())
        XCTAssertEqual(try places.lock.entries().map(\.source), ["github:\(owner)/spots#clock.spot"])
    }

    func testAnImportWithAFolderListsOnlyTheSpotsUnderIt() async throws {
        branch("main", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'", "docs/paste.spot": "title = 'Paste'"], at: first)
        let store = store()

        let shown = await store.show(source: "\(repository)/tree/main/examples")

        XCTAssertTrue(shown, toasts.joined())
        XCTAssertEqual(store.cards.map(\.id), ["clock"])
        XCTAssertEqual(store.page?.from, "From \(owner)/spots")
    }

    func testTwoSpotsOfOneNameBothListAndTheSecondTakesANewID() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'", "tests/seed/clock.spot": "title = 'Seed clock'"], at: first)
        let store = store()

        _ = await store.show(source: repository)

        XCTAssertEqual(store.cards.map(\.id).sorted(), ["clock", "clock-2"])
    }

    func testAnImportOfAFolderWithNoSpotIsRefused() async throws {
        branch("HEAD", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        let store = store()

        let shown = await store.show(source: "\(repository)/tree/HEAD/missing")

        XCTAssertFalse(shown)
        XCTAssertTrue(toasts.joined().contains("has no folder missing"), toasts.joined())
    }

    func testAnUnknownBranchSaysThatGitHubHasNoSuchBranch() async throws {
        for ref in ["nope", "nope/examples"] { branch(ref, at: nil) }
        let store = store()

        let shown = await store.show(source: "\(repository)/tree/nope/examples")

        XCTAssertFalse(shown)
        XCTAssertTrue(toasts.joined().contains("GitHub has no public repository or branch"), toasts.joined())
    }

    private func importedClock() async throws {
        branch("main", at: first)
        try await publish(["examples/clock.spot": "title = 'Clock'"], at: first)
        let added = try await run(["spot", "add", "\(repository)/tree/main/examples/clock.spot"])
        XCTAssertEqual(added.code, 0, added.errors)
        branch("main", at: second)
        try await publish(["examples/clock.spot": "title = 'Clock'\ndetail = 'New'"], at: second)
    }

    func testStoreUpdateAsksGitHubNothingForAnImportedSpot() async throws {
        try await importedClock()
        let asked = askedOfOwner()

        let updated = try await run(["store", "update", "clock"])
        let all = try await run(["store", "update"])
        let list = try await run(["store", "list"])
        await places.refreshStores(now: Date().addingTimeInterval(7200))

        XCTAssertEqual(askedOfOwner(), asked)
        XCTAssertEqual(updated.errors, "Clock did not come from a store, so it takes no update.\n")
        XCTAssertEqual(all.output, "Each spot is up to date.\n")
        XCTAssertEqual(list.code, 0, list.errors)
        XCTAssertFalse(try String(contentsOf: spots.appendingPathComponent("clock.spot/spot.toml"), encoding: .utf8).contains("New"))
    }

    func testARestoreOfAnImportedSpotAsksGitHubNothingAndSaysToImportItAgain() async throws {
        try await importedClock()
        try FileManager.default.removeItem(at: places.config.url.deletingLastPathComponent().appendingPathComponent("fetched"))
        try FileManager.default.removeItem(at: spots.appendingPathComponent("clock.spot"))
        let asked = askedOfOwner()

        let restored = try await run(["spot", "add", "--yes"])

        XCTAssertEqual(askedOfOwner(), asked)
        XCTAssertEqual(restored.code, 1)
        XCTAssertTrue(restored.errors.contains("`openspot store open --file \(repository)/tree/main/examples/clock.spot`"), restored.errors)
        XCTAssertFalse(installed("clock"))
    }
}
