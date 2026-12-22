import XCTest
@testable import OpenspotCore

@MainActor
final class FirstLaunchTests: PanelCase {
    private var fresh: URL {
        folder.appendingPathComponent("fresh", isDirectory: true)
    }

    private lazy var file = ConfigFile(url: folder.appendingPathComponent("config.toml"))

    private var isFirst: Bool {
        SpotsFolder(url: fresh).isFirstLaunch(config: file)
    }

    func testOnlyNoConfigAndNoSpotInTheFolderIsAFirstLaunch() throws {
        XCTAssertTrue(isFirst, "no config and no folder")

        try FileManager.default.createDirectory(at: fresh, withIntermediateDirectories: true)
        XCTAssertTrue(isFirst, "no config and an empty folder")

        try "#!/bin/sh\n".writeScript(to: fresh.spotFile("mine"))
        XCTAssertFalse(isFirst, "a spot in the folder")

        try FileManager.default.removeItem(at: fresh)
        try file.begin(naming: [])
        XCTAssertFalse(isFirst, "a config with no spots")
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

    func testEveryCoreSpotLoads() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

        let scan = try SpotsFolder(url: fresh, core: repo.appendingPathComponent("core")).scan()

        XCTAssertEqual(scan.refused, [])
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

    func testTheFirstLaunchShowsTheWelcomeBeforeItSetsUpThePanelBehindIt() async throws {
        try TestSpot(toml: "title = 'Apps'", body: "\(TestSpot.frame)").write(to: core.spotFile("apps"))
        let (model, host) = try await firstLaunch(toml: "title = 'Hello'\nstarts = 'first-launch'")
        var seen: (sheet: String?, named: Bool)?
        host.atPresent = {
            seen = (model.flow.current?.spot, model.files.config.read().arrangement.names("apps"))
        }

        await model.beginFirstLaunch()

        XCTAssertEqual(seen?.sheet, "openspot/hello")
        XCTAssertEqual(seen?.named, false)
        XCTAssertTrue(model.files.config.read().arrangement.names("apps"))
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
            answeredAtPresent = model.runsByID["openspot/hello"]?.shownAnswer?.time != nil
        }

        await model.beginFirstLaunch()

        try await wait("the panel's present") { host.presents == 1 }
        XCTAssertEqual(openAtPresent, "openspot/hello")
        XCTAssertTrue(answeredAtPresent)
        XCTAssertEqual(host.shows, shows)
    }
}
