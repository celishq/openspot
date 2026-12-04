import XCTest
@testable import OpenspotCore

final class FirstLaunchTests: XCTestCase {
    private var root: URL!
    private var spots: URL!
    private var file: ConfigFile!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-first-\(UUID().uuidString)")
        spots = root.appendingPathComponent("spots")
        file = ConfigFile(url: root.appendingPathComponent("config.toml"))
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var isFirst: Bool {
        SpotsFolder(url: spots).isFirstLaunch(config: file)
    }

    func testNoConfigAndNoFolderIsAFirstLaunch() {
        XCTAssertTrue(isFirst)
    }

    func testNoConfigAndAnEmptyFolderIsAFirstLaunch() throws {
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)

        XCTAssertTrue(isFirst)
    }

    func testAConfigWithNoSpotsIsNotAFirstLaunch() throws {
        try file.begin(naming: [])

        XCTAssertFalse(isFirst)
    }

    func testASpotInTheFolderIsNotAFirstLaunch() throws {
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("mine"))

        XCTAssertFalse(isFirst)
    }

    func testBeginNamesTheStartingSpotsAndKeepsAnOldFile() throws {
        try file.begin(naming: ["apps", "files"])
        XCTAssertEqual(file.read().faults, [])
        XCTAssertEqual(file.read().arrangement.choices.map(\.id), ["apps", "files"])

        try file.set("panel-key", to: "option+space")
        try file.begin(naming: ["links"])
        XCTAssertEqual(file.read().panelKey, Shortcut(text: "option+space"))
        XCTAssertEqual(file.read().arrangement.choices.map(\.id), ["apps", "files"])
    }

    func testEveryRepoSpotIsQuiet() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

        let scan = try SpotsFolder(url: spots, core: repo.appendingPathComponent("core")).scan()

        XCTAssertEqual(scan.refused, [])
        XCTAssertFalse(scan.scripts.contains { $0.triggers.every != nil })
    }

    func testTheKeyToastNamesTheKeyInUse() throws {
        XCTAssertEqual(Shortcut.standard.openHint, "Press `⌃Space` to open Openspot")
        XCTAssertEqual(try XCTUnwrap(Shortcut(text: "option+k")).openHint, "Press `⌥K` to open Openspot")
    }

    @MainActor
    private func firstLaunch(toml: String?, body: String = "printf 'text=a\\ntitle=A\\n'") async throws -> (SpotsModel, FakeHost) {
        let core = root.appendingPathComponent("core", isDirectory: true)
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: core.appendingPathComponent("openspot.spot"), withIntermediateDirectories: true)
        if let toml { try TestSpot(toml: toml, body: body).write(to: core.spotFile("openspot/hello")) }
        let suite = "openspot-first-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let host = FakeHost()
        let files = AppPlaces(
            environment: [
                "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_CORE": core.path,
                "OPENSPOT_STORE": root.appendingPathComponent("store").path
            ],
            home: root,
            defaults: defaults
        )
        let model = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2))
        host.model = model
        addTeardownBlock { @MainActor in
            model.quit()
            defaults.removePersistentDomain(forName: suite)
        }
        return (model, host)
    }

    @MainActor
    func testTheFirstLaunchOpensTheSpotThatStartsIt() async throws {
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'\nstarts = 'first-launch'")

        await model.beginFirstLaunch()

        try await wait("the first sheet") { model.openSheetID == "openspot/hello" }
        XCTAssertEqual(host.presents, 1)
    }

    @MainActor
    func testWithNoSpotThatStartsItTheFirstLaunchShowsThePanel() async throws {
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'")

        await model.beginFirstLaunch()

        XCTAssertEqual(host.presents, 1)
        XCTAssertNil(model.openSheetID)
    }

    @MainActor
    func testAFirstLaunchInstallsEachStartingSpotOfTheStoreOnThePanel() async throws {
        let store = root.appendingPathComponent("store")
        try TestSpot(toml: "title = 'System'", body: "printf 'text=a\\ntitle=A\\n'").write(to: store.spotFile("system"))
        try TestSpot(toml: "title = 'Pen'", body: "printf 'text=a\\ntitle=A\\n'").write(to: store.spotFile("pen"))
        let (model, host) = try await firstLaunch(toml: nil)

        await model.beginFirstLaunch()

        XCTAssertEqual(host.presents, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.spotFile("system").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.spotFile("pen").path))
        let arrangement = model.files.config.read().arrangement
        XCTAssertEqual(arrangement.choices.map(\.id), ["system"])
        XCTAssertNotEqual(arrangement.isOnPanel(of: "system"), false)
    }

    @MainActor
    func testTheFirstLaunchShowsTheWelcomeBeforeItSetsUpThePanelBehindIt() async throws {
        let store = root.appendingPathComponent("store")
        try TestSpot(toml: "title = 'System'", body: "printf 'text=a\\ntitle=A\\n'").write(to: store.spotFile("system"))
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'\nstarts = 'first-launch'")
        var seen: (sheet: String?, installed: Bool, named: Bool)?
        host.atPresent = { [spots] in
            seen = (model.flow.current?.spot, FileManager.default.fileExists(atPath: spots.spotFile("system").path), model.files.config.read().arrangement.names("system"))
        }

        await model.beginFirstLaunch()

        XCTAssertEqual(seen?.sheet, "openspot/hello")
        XCTAssertEqual(seen?.installed, false)
        XCTAssertEqual(seen?.named, false)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.spotFile("system").path))
        XCTAssertEqual(model.cards.first { $0.id == "system" }?.isOnPanel, true)
        try await wait("the first sheet") { model.openSheetID == "openspot/hello" }
    }

    @MainActor
    func testAFirstLaunchInAHiddenPanelShowsThePanelOnlyOnceTheWelcomeHasLanded() async throws {
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'\nstarts = 'first-launch'", body: "sleep 1\nprintf 'text=a\\ntitle=A\\n'")
        model.isWarming = true
        model.panelWillShow()
        let shows = host.shows
        var openAtPresent: String?
        var answeredAtPresent = false
        host.atPresent = {
            openAtPresent = model.openSheetID
            answeredAtPresent = model.sheets["openspot/hello"]?.answered != nil
        }

        await model.beginFirstLaunch()

        try await wait("the panel's present") { host.presents == 1 }
        XCTAssertEqual(openAtPresent, "openspot/hello")
        XCTAssertTrue(answeredAtPresent)
        XCTAssertEqual(host.shows, shows)
    }
}
