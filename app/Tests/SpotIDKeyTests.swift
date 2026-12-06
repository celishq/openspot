import XCTest
@testable import OpenspotCore

@MainActor
final class SpotIDKeyTests: SpotRunsCase {
    func testASpotKeepsItsConfigAndItsDataAfterItsFolderIsRenamed() async throws {
        try script("cups", toml: "id = 'cups'\n[settings]\nmood = 'text'", "{ grep '^setting\\.'; cat \"$OPENSPOT_DATA/kept\"; } > '\(path("env"))'")
        try FileManager.default.moveItem(at: folder.appendingPathComponent("cups.spot"), to: folder.appendingPathComponent("mugs.spot"))
        let data = URL(fileURLWithPath: try XCTUnwrap(ScriptProcess.environment(base: ProcessInfo.processInfo.environment, app: "", dataName: "cups")["OPENSPOT_DATA"]), isDirectory: true)
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try "warm\n".write(to: data.appendingPathComponent("kept"), atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: data) }
        let sheet = try sheet("cups")
        runs.take(settings: [KeptSetting(spot: "cups", key: "mood", value: "calm")])

        sheet.show(need: .change)

        try await wait("the call") { ((try? String(contentsOfFile: self.path("env"), encoding: .utf8)) ?? "").hasSuffix("warm\n") }
        XCTAssertEqual(try String(contentsOfFile: path("env"), encoding: .utf8), "setting.mood=calm\nwarm\n")
    }

    func testASpotWithNoIdTakesTheNameOfItsFolder() throws {
        try script("cups", toml: "title = 'Cups'")

        XCTAssertEqual(try scanned().scripts.map(\.id), ["cups"])
    }

    func testASecondSpotWithTheSameIdIsRefused() throws {
        try script("cups", toml: "id = 'cups'")
        try script("mugs", toml: "id = 'cups'")

        let scan = try SpotsFolder(url: folder).scan()

        XCTAssertEqual(scan.scripts.map(\.id), ["cups"])
        XCTAssertEqual(scan.refused.map(\.reason), ["mugs.spot has the id cups of another spot. Give it an id of its own in its spot.toml."])
    }
}
