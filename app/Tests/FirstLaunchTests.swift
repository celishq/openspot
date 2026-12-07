import XCTest
@testable import OpenspotCore

@MainActor
final class FirstLaunchTests: PanelCase {
    private var fresh: URL {
        folder.appendingPathComponent("fresh", isDirectory: true)
    }

    private lazy var file = ConfigFile(url: folder.appendingPathComponent("config.toml"))

    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_STORE": folder.appendingPathComponent("store").path]) { _, new in new }
    }

    private var isFirst: Bool {
        SpotsFolder(url: fresh).isFirstLaunch(config: file)
    }

    func testNoConfigAndNoFolderIsAFirstLaunch() {
        XCTAssertTrue(isFirst)
    }

    func testNoConfigAndAnEmptyFolderIsAFirstLaunch() throws {
        try FileManager.default.createDirectory(at: fresh, withIntermediateDirectories: true)

        XCTAssertTrue(isFirst)
    }

    func testAConfigWithNoSpotsIsNotAFirstLaunch() throws {
        try file.begin(naming: [])

        XCTAssertFalse(isFirst)
    }

    func testASpotInTheFolderIsNotAFirstLaunch() throws {
        try FileManager.default.createDirectory(at: fresh, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: fresh.spotFile("mine"))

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

        let scan = try SpotsFolder(url: fresh, core: repo.appendingPathComponent("core")).scan()

        XCTAssertEqual(scan.refused, [])
        XCTAssertFalse(scan.scripts.contains { $0.triggers.every != nil })
    }

    func testTheKeyToastNamesTheKeyInUse() throws {
        XCTAssertEqual(Shortcut.standard.openHint, "Press `⌃Space` to open Openspot")
        XCTAssertEqual(try XCTUnwrap(Shortcut(text: "option+k")).openHint, "Press `⌥K` to open Openspot")
    }

    private func firstLaunch(toml: String?, body: String = "\(TestSpot.frame)") async throws -> (SpotsModel, FakeHost) {
        try FileManager.default.createDirectory(at: core.appendingPathComponent("openspot.spot"), withIntermediateDirectories: true)
        if let toml { try TestSpot(toml: toml, body: body).write(to: core.spotFile("openspot/hello")) }
        return (model, host)
    }

    func testTheFirstLaunchOpensTheSpotThatStartsIt() async throws {
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'\nstarts = 'first-launch'")

        await model.beginFirstLaunch()

        try await wait("the first sheet") { model.openSheetID == "openspot/hello" }
        XCTAssertEqual(host.presents, 1)
    }

    func testWithNoSpotThatStartsItTheFirstLaunchShowsThePanel() async throws {
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'")

        await model.beginFirstLaunch()

        XCTAssertEqual(host.presents, 1)
        XCTAssertNil(model.openSheetID)
    }

    func testAFirstLaunchInstallsEachStartingSpotOfTheStoreOnThePanel() async throws {
        let store = folder.appendingPathComponent("store")
        try TestSpot(toml: "title = 'System'", body: "\(TestSpot.frame)").write(to: store.spotFile("system"))
        try TestSpot(toml: "title = 'Pen'", body: "\(TestSpot.frame)").write(to: store.spotFile("pen"))
        let (model, host) = try await firstLaunch(toml: nil)

        await model.beginFirstLaunch()

        XCTAssertEqual(host.presents, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.spotFile("system").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.spotFile("pen").path))
        let arrangement = model.files.config.read().arrangement
        XCTAssertEqual(arrangement.choices.map(\.id), ["system"])
        XCTAssertNotEqual(arrangement.isOnPanel(of: "system"), false)
    }

    func testTheFirstLaunchShowsTheWelcomeBeforeItSetsUpThePanelBehindIt() async throws {
        let store = folder.appendingPathComponent("store")
        try TestSpot(toml: "title = 'System'", body: "\(TestSpot.frame)").write(to: store.spotFile("system"))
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

    func testAFirstLaunchInAHiddenPanelShowsThePanelOnlyOnceTheWelcomeHasLanded() async throws {
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'\nstarts = 'first-launch'", body: "sleep 1\n\(TestSpot.frame)")
        model.isWarming = true
        model.panelWillShow()
        let shows = host.shows
        var openAtPresent: String?
        var answeredAtPresent = false
        host.atPresent = {
            openAtPresent = model.openSheetID
            answeredAtPresent = model.runsByID["openspot/hello"]?.answered != nil
        }

        await model.beginFirstLaunch()

        try await wait("the panel's present") { host.presents == 1 }
        XCTAssertEqual(openAtPresent, "openspot/hello")
        XCTAssertTrue(answeredAtPresent)
        XCTAssertEqual(host.shows, shows)
    }
}
