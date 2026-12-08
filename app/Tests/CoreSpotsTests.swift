import XCTest
@testable import OpenspotCore

final class CoreSpotsTests: XCTestCase {
    private var root: URL!
    private var folder: URL!
    private var core: URL!

    override func setUpWithError() throws {
        root = try temporaryFolder()
        folder = root.appendingPathComponent("spots")
        core = root.appendingPathComponent("core")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
    }

    private func write(_ name: String, in place: URL, toml: String = "") throws {
        try "#!/bin/sh\n".writeScript(to: place.appendingPathComponent(name.inSpotFolder), toml: toml)
    }

    private func names() throws -> [String] {
        try SpotsFolder(url: folder, core: core).scan().spots.map(\.name)
    }

    func testEachCoreSpotAndEachSpotOfTheFolderIsOnWithNoChoice() throws {
        try write("apps.sh", in: core)
        try write("files.sh", in: core)
        try write("standup.sh", in: folder, toml: "[on]\nschedule = ['30 9 * * 1-5']")

        XCTAssertEqual(try names(), ["Standup", "Apps", "Files"])
    }

    func testAFileInTheSpotsFolderWinsOverACoreSpot() throws {
        try write("apps.sh", in: core, toml: "title = 'Core apps'")
        try write("apps.sh", in: folder, toml: "title = 'My apps'")

        XCTAssertEqual(try names(), ["My apps"])
    }

    func testTheFolderOfACoreSpotHoldsItsFilesAndIsNoSpot() throws {
        let files = core.appendingPathComponent("party", isDirectory: true)
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        try write("party.sh", in: core, toml: "title = 'Party'")
        try write("shared.sh", in: files)

        let scan = try SpotsFolder(url: folder, core: core).scan()

        XCTAssertEqual(scan.spots.map(\.id), ["party"])
        XCTAssertEqual(scan.spots.map(\.name), ["Party"])
        XCTAssertEqual(scan.refused, [])
    }

    func testEachSpotOfTheDefaultConfigIsASpotThatShips() throws {
        let repo = Repo.root
        let config = Config(text: try String(contentsOf: repo.appendingPathComponent("app/defaults.toml"), encoding: .utf8))
        let spots = try ["core", "store"].flatMap { try FileManager.default.contentsOfDirectory(atPath: repo.appendingPathComponent($0).path) }
        let app = try SpotsFolder(url: folder, core: repo.appendingPathComponent("core")).scan().spots.filter(\.isBuiltIn).map(\.id)

        XCTAssertEqual(config.faults, [])
        for choice in config.arrangement.choices {
            XCTAssertTrue(app.contains(choice.id) || spots.contains { $0.hasPrefix("\(choice.id).") }, choice.id)
        }
    }

    func testEmojisAreFoundByTheirNameAndTheirItemsStartOutOfTheSearch() throws {
        let repo = Repo.root
        let defaults = Config(text: try String(contentsOf: repo.appendingPathComponent("app/defaults.toml"), encoding: .utf8)).arrangement
        let emoji = try XCTUnwrap(SpotsFolder(url: folder, core: repo.appendingPathComponent("core")).scan().spots.first { $0.id == "emoji" })

        XCTAssertTrue(emoji.showsRowsInSearch)
        XCTAssertTrue(emoji.places.contains(.panel))
        XCTAssertTrue(SpotChoices().isInSearch(of: "emoji", over: defaults))
        XCTAssertEqual(SpotChoices().isOn(.searchItems, of: "emoji", over: defaults), false)
    }

    func testACoreSpotRunsInPlaceFromItsFolderInTheApp() throws {
        try write("apps.sh", in: core)

        let apps = try XCTUnwrap(SpotsFolder(url: folder, core: core).scan().spots.first)

        XCTAssertEqual(apps.url.resolvingSymlinksInPath().path, core.appendingPathComponent("apps.spot/apps.sh").resolvingSymlinksInPath().path)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
    }

    func testAFaultInACoreSpotIsRefused() throws {
        try write("bad.sh", in: core, toml: "detail = { a = 1 }")

        XCTAssertEqual(try SpotsFolder(url: folder, core: core).scan().refused.map(\.file), ["bad"])
    }

    func testWithNoCoreFolderOrNoSpotsFolderAScanGivesTheOther() throws {
        try write("mine.sh", in: folder)
        let gone = root.appendingPathComponent("gone")

        XCTAssertEqual(try SpotsFolder(url: folder, core: gone).scan().spots.map(\.name), ["Mine"])

        try write("apps.sh", in: core)
        XCTAssertEqual(try SpotsFolder(url: gone, core: core).scan().spots.map(\.name), ["Apps"])
    }

    func testAScanRunsNoCoreSpot() throws {
        let mark = root.appendingPathComponent("ran")
        try "#!/bin/sh\ntouch \"\(mark.path)\"\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))

        _ = try SpotsFolder(url: folder, core: core).scan()

        XCTAssertFalse(FileManager.default.fileExists(atPath: mark.path))
    }

    func testTheChoicesLeaveOutSpotsWithAClock() throws {
        try write("cpu.sh", in: core, toml: "[on]\nevery = 5")
        try write("apps.sh", in: core)

        XCTAssertEqual(SpotsFolder(url: folder, core: core).coreChoices().map(\.name), ["Apps"])
    }

    func testACoreSpotCannotBeRemovedAndStaysOnTheDisk() throws {
        try write("apps.sh", in: core)
        try write("mine.sh", in: folder)
        let place = SpotsFolder(url: folder, core: core)
        let spots = try place.scan().spots
        let apps = try XCTUnwrap(spots.first { $0.id == "apps" })

        XCTAssertTrue(place.isCore(apps))
        XCTAssertFalse(place.isCore(try XCTUnwrap(spots.first { $0.id == "mine" })))
        XCTAssertThrowsError(try place.remove(apps, discard: { _ in XCTFail("It discarded a core file.") }))
    }

    @MainActor func testACoreSpotSitsOnThePanelOnlyOnceTheConfigNamesIt() throws {
        try write("apps.sh", in: core)
        try write("files.sh", in: core)
        try write("mine.sh", in: folder)
        let place = SpotsFolder(url: folder, core: core)
        let spots = try place.scan().spots
        let named = SpotChoices(choices: [SpotChoices.Choice(id: "apps")])

        let panel = spots.map { SpotsModel.Entry(spot: $0, run: nil, choice: named, isCore: place.isCore($0)).isOnPanel }

        XCTAssertEqual(spots.map(\.id), ["mine", "apps", "files"])
        XCTAssertEqual(panel, [true, true, false])
    }

    func testEachRepoSpotHasASubtitle() throws {
        let repo = Repo.root
        let place = SpotsFolder(url: folder, core: repo.appendingPathComponent("core"))

        XCTAssertEqual(place.coreChoices().filter { $0.subtitle == nil }.map(\.name), [])
    }
}
