import XCTest
@testable import OpenspotCore

@MainActor
final class OneSpotLinkTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var owner = ""
    private var published: SpotProof?
    private let first = String(repeating: "a", count: 40)
    private let second = String(repeating: "b", count: 40)

    override func setUp() async throws {
        root = try temporaryFolder()
        owner = "friend\(UUID().uuidString.prefix(8).lowercased())"
        let trash = root.appendingPathComponent("trash", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        places = AppPlaces(
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": root.appendingPathComponent("core").path],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-one-spot-\(UUID().uuidString)") ?? .standard,
            trash: { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)) },
            defaultConfig: nil,
            fetch: Fetch(configuration: FakeWeb.configuration, wait: 30)
        )
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }

    private func answer(_ url: String, _ status: Int, _ body: Data = Data()) {
        FakeWeb.answers.withLock { $0[url] = .init(status: status, body: body, headers: [:]) }
    }

    private func clock(_ toml: String, signed: Bool = true) throws -> URL {
        let folder = root.appendingPathComponent("made-\(UUID().uuidString)/clock.spot", isDirectory: true)
        try "#!/bin/sh\necho clock\n".writeScript(to: folder.appendingPathComponent("clock.sh"), toml: toml)
        if signed { published = try folder.signSpot(over: published) }
        return folder
    }

    private func push(_ toml: String, at commit: String) async throws {
        answer("https://api.github.com/repos/\(owner)/spots/commits/main", 200, Data(commit.utf8))
        let work = root.appendingPathComponent("push-\(UUID().uuidString)", isDirectory: true)
        let top = work.appendingPathComponent("spots-\(commit)/examples", isDirectory: true)
        try FileManager.default.createDirectory(at: top, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: try clock(toml), to: top.appendingPathComponent("clock.spot"))
        let archive = work.appendingPathComponent("archive.tar.gz")
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/tar"), arguments: ["-czf", archive.path, "-C", work.path, "spots-\(commit)"])
        answer("https://codeload.github.com/\(owner)/spots/tar.gz/\(commit)", 200, try Data(contentsOf: archive))
    }

    private func serve(_ folder: URL, at url: String) throws {
        let file = root.appendingPathComponent("served-\(UUID().uuidString).spot")
        try SpotPackage(contentsOf: folder).zip(to: file)
        answer(url, 200, try Data(contentsOf: file))
    }

    private func run(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path), input: { "" })))()
    }

    private func installed() -> Bool {
        FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot/clock.sh").path)
    }

    func testAddTakesALinkToOneSpotFolderOnGitHubAndRecordsItsStore() async throws {
        try await push("title = 'Clock'", at: first)

        let added = try await run(["spot", "add", "https://github.com/\(owner)/spots/tree/main/examples/clock.spot"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertTrue(installed())
        XCTAssertEqual(try places.lock.entries().map(\.source), ["github:\(owner)/spots@main:examples/clock.spot#clock.spot"])
    }

    func testAddOfALinkWhoseIDYouHaveAsksToReplaceOrKeepBoth() async throws {
        try await push("title = 'Clock'", at: first)
        let link = "https://github.com/\(owner)/spots/tree/main/examples/clock.spot"
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Mine'")

        let refused = try await run(["spot", "add", link])
        let kept = try await run(["spot", "add", link, "--keep-both"])

        XCTAssertNotEqual(refused.code, 0)
        XCTAssertTrue(refused.errors.contains("`openspot spot add \(link) --replace`"), refused.errors)
        XCTAssertEqual(kept.code, 0, kept.errors)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock-2.spot").path))
        XCTAssertEqual(places.config.read().arrangement.isOnPanel(of: "clock-2"), false)
    }

    func testAPushedChangeReachesASpotAddedFromItsLink() async throws {
        try await push("title = 'Clock'", at: first)
        _ = try await run(["spot", "add", "github.com/\(owner)/spots/tree/main/examples/clock.spot"])
        try await push("title = 'Clock'\ndetail = 'New'", at: second)
        let record = places.config.keptStores.appendingPathComponent(".\(owner)-spots-examples-clock.spot-at-main.json")
        try String(contentsOf: record, encoding: .utf8).replacingOccurrences(of: #""checked":[0-9.e+-]+"#, with: #""checked":0"#, options: .regularExpression)
            .write(to: record, atomically: true, encoding: .utf8)

        let updated = try await run(["store", "update", "clock"])

        XCTAssertEqual(updated.code, 0, updated.errors)
        XCTAssertTrue(try String(contentsOf: spots.appendingPathComponent("clock.spot/spot.toml"), encoding: .utf8).contains("New"), updated.output)
    }

    func testAddTakesASignedSpotFileFromAnyHttpsAddress() async throws {
        try serve(try clock("title = 'Clock'"), at: "https://example.com/share/clock.spot")

        let added = try await run(["spot", "add", "https://example.com/share/clock.spot"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertTrue(installed())
    }

    func testAddRefusesASpotFileThatNoOneSigned() async throws {
        try serve(try clock("title = 'Clock'", signed: false), at: "https://example.com/plain/clock.spot")

        let added = try await run(["spot", "add", "https://example.com/plain/clock.spot"])

        XCTAssertNotEqual(added.code, 0)
        XCTAssertTrue(added.errors.contains("No one signed"), added.errors)
        XCTAssertFalse(installed())
    }

    func testAddRefusesAnAddressThatIsNotHttps() async throws {
        let added = try await run(["spot", "add", "http://example.com/clock.spot"])

        XCTAssertNotEqual(added.code, 0)
        XCTAssertTrue(added.errors.contains("only over https"), added.errors)
        XCTAssertTrue(FakeWeb.asked.withLock { $0.allSatisfy { $0.url?.absoluteString != "http://example.com/clock.spot" } })
    }

    func testALinkOpensTheReviewOfTheSpotAndOnlyItsInstallAddsIt() async throws {
        try await push("title = 'Clock'", at: first)
        let store = Store(places: places)

        let shown = await store.show(source: "https://github.com/\(owner)/spots/tree/main/examples/clock.spot")

        XCTAssertTrue(shown)
        XCTAssertEqual(store.page?.id, "clock")
        XCTAssertEqual(store.page?.link?.absoluteString, "https://openspot.sh/install?from=https%3A%2F%2Fgithub.com%2F\(owner)%2Fspots%2Ftree%2Fmain%2Fexamples%2Fclock.spot")
        XCTAssertFalse(installed())
        XCTAssertEqual(try places.lock.entries(), [])
        await store.installPage()
        XCTAssertTrue(installed())
        XCTAssertEqual(try places.lock.entries().map(\.source), ["github:\(owner)/spots@main:examples/clock.spot#clock.spot"])
    }

    func testALinkToShareNamesASpotOfTheBuiltInStoreOrOfAOneSpotLink() {
        let kept = root.appendingPathComponent("kept", isDirectory: true)
        let one = GitHubStore(link: GitHubLink(owner: "o", repo: "r", ref: "main", path: "examples/clock.spot"), folder: kept)
        let many = GitHubStore(link: GitHubLink(owner: "o", repo: "r", ref: "main", path: "examples"), folder: kept)

        XCTAssertEqual(StoreSource.builtIn(kept).link(of: kept.appendingPathComponent("ports.spot"))?.absoluteString, "https://openspot.sh/spot/ports")
        XCTAssertEqual(
            StoreSource.github(one).link(of: kept.appendingPathComponent("clock.spot"))?.absoluteString,
            "https://openspot.sh/install?from=https%3A%2F%2Fgithub.com%2Fo%2Fr%2Ftree%2Fmain%2Fexamples%2Fclock.spot"
        )
        XCTAssertNil(StoreSource.github(many).link(of: kept.appendingPathComponent("clock.spot")))
        XCTAssertNil(StoreSource(url: kept).link(of: kept.appendingPathComponent("clock.spot")))
    }

    func testOnlyALinkThatNamesOneSpotIsRemote() {
        XCTAssertTrue(StoreSource.namesOneSpot("https://github.com/o/r/tree/main/clock.spot"))
        XCTAssertTrue(StoreSource.namesOneSpot("https://example.com/clock.spot"))
        XCTAssertFalse(StoreSource.namesOneSpot("https://github.com/o/r"))
        XCTAssertFalse(StoreSource.namesOneSpot("https://github.com/o/r/tree/main/examples"))
        XCTAssertFalse(StoreSource.namesOneSpot("git@github.com:o/r.git"))
        XCTAssertFalse(StoreSource.namesOneSpot("~/Downloads/clock.spot"))
    }
}
