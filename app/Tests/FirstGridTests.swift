import XCTest
@testable import OpenspotCore

final class FirstGridTests: XCTestCase {
    @MainActor
    func testANewMacOpensToTheStartingGridInOrder() async throws {
        let root = try temporaryFolder()
        let suite = "openspot-grid-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let host = FakeHost()
        let files = AppPlaces(
            environment: [
                "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_CONFIG": root.appendingPathComponent("config").path,
                "OPENSPOT_CORE": Repo.root.appendingPathComponent("core").path, "OPENSPOT_STORE": Repo.root.appendingPathComponent("store").path
            ],
            home: root,
            defaults: defaults,
            defaultConfig: Repo.root.appendingPathComponent("app/defaults.toml")
        )
        let model = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2))
        host.model = model
        addTeardownBlock { @MainActor in
            model.quit()
            defaults.removePersistentDomain(forName: suite)
        }

        await model.beginFirstLaunch()

        let shown = model.cards.filter(\.isOnGrid).filter { $0.id != "openspot/updates" }.map { "\($0.id) \($0.size.name)" }
        XCTAssertEqual(shown, [
            "start wide", "openspot/store small", "openspot/new small", "system large", "apps wide", "files wide", "openspot/timeline wide",
            "links wide", "emoji wide", "snippets wide"
        ])
        let kept = files.config.read().arrangement
        let onGrid = model.cards.filter(\.isOnGrid).filter { $0.id != "openspot/updates" }
        XCTAssertEqual(kept.choices.prefix(onGrid.count).map(\.id), onGrid.map(\.id))
        for card in onGrid {
            XCTAssertEqual(kept.isOnGrid(of: card.id), true, card.id)
            XCTAssertEqual(kept.size(of: card.id), card.size, card.id)
        }
        XCTAssertEqual(kept.isOnGrid(of: "openspot/spots"), false)
        XCTAssertNil(kept.isOnGrid(of: "openspot/updates"))
        XCTAssertTrue(model.entries.contains { $0.spot.id == "calculator" })
        XCTAssertNotEqual(kept.isOnGrid(of: "calculator"), true)
        XCTAssertTrue(model.newCards.isEmpty)
    }
}
