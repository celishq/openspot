import XCTest
@testable import OpenspotCore

@MainActor
final class FolderEventsTests: SpotRunsCase {
    private func listener(_ name: String, on folders: [String], more: String = "") throws {
        try script(name, toml: """
        [settings]
        folders = { type = "[file]", takes = ["folder"], title = "Folders" }
        other = { type = "[file]", title = "Files" }
        [on]
        "openspot.folder.change" = true
        \(more)
        """, "\(TestSpot.event)\n[ \"$1\" = openspot.folder.change ] && echo \"\(name) $val\" >> '\(path("told"))'\nexit 0")
        kept.append(KeptSetting(spot: name, key: "folders", value: folders.joined(separator: "\n")))
    }

    private var kept: [KeptSetting] = []

    private func watched(_ name: String) throws -> String {
        let url = folder.appendingPathComponent("watched-\(name)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url.path
    }

    private func start() async throws {
        runs.take(settings: kept)
        _ = try scanned()
        await runs.folderWatch?.ready()
    }

    private func add(_ name: String, to folder: String) throws {
        try Data("x".utf8).write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
    }

    func testAFileThatComesToAChosenFolderRunsOnlyTheSpotsThatChoseIt() async throws {
        let (shots, downloads) = (try watched("shots"), try watched("downloads"))
        try listener("one", on: [shots, downloads])
        try listener("two", on: [downloads])
        try await start()

        try add("Screenshot.png", to: shots)
        try await wait("the run of the first spot") { self.log("told") == ["one \(shots)"] }
        try add("report.pdf", to: downloads)

        try await wait("a run of each spot") { Set(self.log("told")) == ["one \(shots)", "one \(downloads)", "two \(downloads)"] }
        try await allEnded()
        XCTAssertEqual(log("told").count, 3)
    }

    func testAHiddenFileBringsNoEvent() async throws {
        let (shots, downloads) = (try watched("shots"), try watched("downloads"))
        try listener("one", on: [shots, downloads])
        try await start()

        try add(".DS_Store", to: shots)
        try add("report.pdf", to: downloads)

        try await wait("the run of the file that shows") { !self.log("told").isEmpty }
        try await allEnded()
        XCTAssertEqual(log("told"), ["one \(downloads)"])
    }

    func testAChangeOfTheChosenFoldersMovesTheWatch() async throws {
        let (shots, downloads) = (try watched("shots"), try watched("downloads"))
        try listener("one", on: [shots])
        try await start()
        XCTAssertEqual(runs.folderWatch?.folders, [shots])

        runs.take(settings: [KeptSetting(spot: "one", key: "folders", value: downloads), KeptSetting(spot: "one", key: "other", value: shots)])
        await runs.folderWatch?.ready()

        XCTAssertEqual(runs.folderWatch?.folders, [downloads])
        try add("report.pdf", to: downloads)
        try await wait("the run of the new folder") { self.log("told") == ["one \(downloads)"] }
        runs.take(settings: [])
        XCTAssertNil(runs.folderWatch)
    }

    func testTheShowAfterAnEventKeepsTheSearchOfTheSheet() async throws {
        try listener("one", on: [], more: "\"openspot.sheet.open\" = true\n\"openspot.sheet.text\" = true")
        let run = try sheet("one")
        run.open {}
        try await wait("the sheet") { !run.isShowing }
        run.search("report")
        try await wait("the search") { self.log().contains("openspot.sheet.text") && !run.isShowing }
        let count = log().count

        run.showOnce()

        try await wait("the show") { self.log().count > count && !run.isShowing }
        XCTAssertEqual(log().last, "openspot.sheet.text")
    }
}
