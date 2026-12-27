import XCTest
@testable import OpenspotCore

@MainActor
final class IncomingSetupTests: PanelCase {
    private var file: URL { folder.appendingPathComponent("Work.setup") }

    override var trash: @Sendable (URL) throws -> Void {
        { try FileManager.default.removeItem(at: $0) }
    }

    override func launch() {
        super.launch()
        takeCalls()
    }

    private func call(_ words: [String], in places: AppPlaces, app: FakeRunningApp = FakeRunningApp()) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(theme: Repo.theme), places: places, app: app)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: folder.path))))()
    }

    private func add(_ more: String...) async throws -> CommandAnswer {
        try await call(["spot", "add", file.path] + more, in: model.files)
    }

    private func send(_ names: [String] = ["agenda", "rss"]) async throws {
        let sender = folder.appendingPathComponent("sender")
        let places = AppPlaces.test(["OPENSPOT_CONFIG": sender.appendingPathComponent("config").path, "OPENSPOT_SPOTS": sender.appendingPathComponent("spots").path])
        for name in names {
            try "#!/bin/sh\necho 'title=\(name)'\n".writeScript(to: sender.appendingPathComponent("spots/\(name).spot/\(name).sh"), toml: "title = '\(name.capitalized)'\nuses = { apps = 'Copies.' }")
        }
        try places.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
        try places.config.change { config in
            for name in names { config.arrangement.set(isOnPanel: true, of: name) }
            config.set(columns: 8)
            config.set(theme: "Dusk")
        }
        let theme = sender.appendingPathComponent("config/themes/Dusk.theme/theme.toml")
        try FileManager.default.createDirectory(at: theme.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "[dark]\nfill = 0.3\n".write(to: theme, atomically: true, encoding: .utf8)
        _ = try await call(["setup", "new", "Work"], in: places)
        let sent = try await call(["setup", "share", "Work", file.path], in: places)
        XCTAssertEqual(sent.code, 0, sent.errors)
    }

    private var installed: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: spots.path)) ?? []).filter { $0.hasSuffix(".spot") }.sorted()
    }

    func testTheReviewComesFirstAndAddsNothing() async throws {
        try await send()

        let answer = try await add()

        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.contains("Signed by @alice"), answer.errors)
        XCTAssertTrue(answer.errors.contains("apps"), answer.errors)
        XCTAssertTrue(answer.errors.contains("Openspot added nothing."), answer.errors)
        XCTAssertEqual(installed, [])
    }

    func testAddPutsTheSetupBesideMineAndMyPanelStaysAsItIs() async throws {
        try await send()
        let before = model.files.config.read()

        let answer = try await add("--yes")

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(installed, ["agenda.spot", "rss.spot"])
        let now = model.files.config.read()
        XCTAssertEqual(now.setupName, "Main")
        XCTAssertEqual(now.theme, before.theme)
        XCTAssertEqual(now.setting("enabled", of: "agenda"), "false")
        let setups = SetupFolder(places: model.files)
        XCTAssertEqual(setups.scan().items.map(\.name), ["Main", "Work"])

        _ = try await call(["setup", "use", "Work"], in: model.files)
        let work = model.files.config.read()
        XCTAssertNil(work.setting("enabled", of: "agenda"))
        XCTAssertEqual(work.arrangement.isOnPanel(of: "agenda"), true)
        XCTAssertEqual(work.panel.columns, 8)
        XCTAssertEqual(work.theme, "Dusk")
        XCTAssertEqual(try String(contentsOf: ThemeFolder(config: model.files.config).file(of: "Dusk"), encoding: .utf8), "[dark]\nfill = 0.3\n")
    }

    func testAnotherSpotOfTheSameNameAsksAndKeepBothRenamesTheirs() async throws {
        try await send()
        try script("agenda", toml: "title = 'My Agenda'", ":")

        let asked = try await add("--yes")
        XCTAssertEqual(asked.code, 1)
        XCTAssertTrue(asked.errors.contains("--keep-both"), asked.errors)
        XCTAssertEqual(installed, ["agenda.spot"])

        let answer = try await add("--keep-both", "--yes")
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(installed.count, 3)
        XCTAssertNil(model.files.config.read().setting("enabled", of: "agenda"))
        let work = try SetupFolder(places: model.files).read("Work")
        let theirs = try XCTUnwrap(installed.first { $0 != "agenda.spot" && $0 != "rss.spot" }).replacingOccurrences(of: ".spot", with: "")
        XCTAssertEqual(work.arrangement.choices.filter { $0.isOnPanel == true && ["agenda", "rss", theirs].contains($0.id) }.map(\.id), [theirs, "rss"])
    }

    func testASpotThatCannotBeCheckedNeverBlocksTheRest() async throws {
        try await send()
        let zip = try XCTUnwrap(try ZipFile(contentsOf: file))
        let files = try zip.entries.map { entry in
            SpotPackage.File(path: entry.path, isExecutable: false, contents: entry.path == "spots/rss.spot" ? Data("broken".utf8) : try zip.contents(of: entry))
        }
        try ZipFile.data(of: files).write(to: file)

        let answer = try await add("--yes")

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertTrue(answer.output.contains("Left out rss"), answer.output)
        XCTAssertEqual(installed, ["agenda.spot"])
        XCTAssertEqual(try SetupFolder(places: model.files).read("Work").missing(from: ["agenda"]), ["rss"])
    }

    func testASpotIHaveStaysAndASecondAddTakesAFreeName() async throws {
        try await send()
        _ = try await add("--yes")
        let again = try await add("--yes")

        XCTAssertEqual(again.code, 0, again.errors)
        XCTAssertEqual(installed, ["agenda.spot", "rss.spot"])
        XCTAssertEqual(SetupFolder(places: model.files).scan().items.map(\.name), ["Main", "Work", "Work 2"])
    }

    func testAnOpenedFileShowsItsPageAndAddSetupAddsIt() async throws {
        try await send()

        model.openInStore([file])
        try await wait("the page of the setup") { self.model.openSheetID == SetupReview.id && self.model.openParts?.parts.contains { $0.id == "add" } == true }
        XCTAssertEqual(model.openParts?.tree.node("heading")?.value, "Work")
        XCTAssertEqual(model.openParts?.parts.first { $0.id == "add" }?.title, "Add Setup")
        model.pressPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "add" }))

        try await wait("the setup") { SetupFolder(places: self.model.files).scan().items.count == 2 }
        XCTAssertEqual(installed, ["agenda.spot", "rss.spot"])
    }

    func testASpotThatTheStoreHasComesFromTheStore() async throws {
        try await send(["agenda"])
        let sent = try SetupFile(contentsOf: file).parts[0].package.get()
        storeNetwork = .test()
        try sent.write(to: storeCopy)
        try FileManager.default.createDirectory(at: storeCopy.appendingPathComponent("agenda.spot/.openspot/blobs"), withIntermediateDirectories: true)
        let record = RelayStore.Record(relay: places().defaultStore(in: Config()).relay.absoluteString, blossom: "http://localhost", listings: [StoreListing(folder: "agenda.spot", event: String(repeating: "a", count: 64))], checked: Date())
        try JSONEncoder().encode(record).write(to: storeCopy.deletingLastPathComponent().appendingPathComponent(".\(storeCopy.lastPathComponent).json"))
        relaunch()

        let setup = try await IncomingSetup.read(file, in: model.files, themes: ThemeFolder(config: model.files.config, builtIn: Repo.theme))
        XCTAssertEqual(setup.spots.map { $0.new?.isFromStore }, [true])
        _ = try await setup.add(nil)

        XCTAssertEqual(try model.files.lock.entries().map { $0.source.hasPrefix("store:") }, [true])
    }
}
