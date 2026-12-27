import XCTest
@testable import OpenspotCore

final class StartSpotTests: XCTestCase {
    func testEachActionThatTheCardSaysToChooseIsInTheMenuOfACardOnThePanel() async throws {
        let core = Repo.root.appendingPathComponent("core")
        let app = core.appendingPathComponent("openspot.spot")
        let manifest = Manifest(text: try String(contentsOf: app.appendingPathComponent(Manifest.fileName), encoding: .utf8), folder: "openspot")
        let menu = try manifest.script("actions.js").actions.filter { $0.offers.contains { $0.hasPrefix("actions on-panel") } }.compactMap(\.title)

        let shown = try await ScriptProcess.output(url: core.appendingPathComponent("start.spot/start.sh"), arguments: ["show"], limit: 10)

        let named = RepoDoc.matches("choose ([^.,]+)", in: shown).map { $0[1] }
        XCTAssertFalse(named.isEmpty, shown)
        XCTAssertEqual(named.filter { !menu.contains($0) }, [])
    }
}
