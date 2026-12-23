import XCTest
@testable import OpenspotCore

final class RunVariableTests: XCTestCase {
    func testTheTableOfTheLinkHoldsEachVariableThatARunGets() throws {
        let folder = try temporaryFolder()
        let resources = folder.appendingPathComponent("Contents/Resources", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try "".write(to: resources.appendingPathComponent("openspot.sh"), atomically: true, encoding: .utf8)
        let base = ["HOME": folder.path, "TMPDIR": folder.path + "/", "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path]
        let own = ScriptProcess.environment(base: base, app: folder.appendingPathComponent("Contents/MacOS/Openspot").path, dataName: "cups").keys
        let sites = SiteProxy.Pass(port: 1, token: "a").variables.keys.map { $0.lowercased() }
        let listed = try RepoDoc("docs/reference/protocol.md").table("Variable", under: "The link").codes(of: "Variable")

        XCTAssertEqual(
            Set(listed),
            Set(own).subtracting(["HOME"]).subtracting(ScriptProcess.appVariables)
                .union(ScriptProcess.Mode.stays.variables.keys).union([CallWords.spotVariable]).union(sites)
        )
    }

    func testTheTableOfTheAppsOwnWordsHoldsEachVariableOfAnAppSpot() throws {
        let rows = try RepoDoc("core/AGENTS.md").table("Word", under: "The app's own words").rows.filter { $0["Where"] == "a variable" }

        XCTAssertEqual(Set(rows.flatMap { DocTable.codes(in: $0["Word"] ?? "") }), ScriptProcess.appVariables)
    }
}
