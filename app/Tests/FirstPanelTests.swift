import XCTest
@testable import OpenspotCore

final class FirstPanelTests: XCTestCase {
    @MainActor
    func testANewMacOpensToTheStartingPanelInOrder() async throws {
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

        let shown = model.cards.filter(\.isOnPanel).filter { $0.id != "openspot/updates" }.map { "\($0.id) \($0.size.name)" }
        XCTAssertEqual(shown, [
            "start wide", "openspot/new wide", "openspot/store wide", "openspot/spots wide", "apps wide", "files wide", "openspot/timeline wide",
            "links wide", "system large"
        ])
        let kept = files.config.read().arrangement
        let onPanel = model.cards.filter(\.isOnPanel).filter { $0.id != "openspot/updates" }
        XCTAssertEqual(kept.choices.prefix(onPanel.count).map(\.id), onPanel.map(\.id))
        for card in onPanel {
            XCTAssertEqual(kept.isOnPanel(of: card.id), true, card.id)
            XCTAssertEqual(kept.size(of: card.id), card.size, card.id)
        }
        XCTAssertNil(kept.isOnPanel(of: "openspot/updates"))
        for id in ["emoji", "snippets", "calculator"] {
            XCTAssertTrue(model.entries.contains { $0.spot.id == id }, id)
            XCTAssertEqual(kept.isOnPanel(of: id), false, id)
        }
        XCTAssertTrue(model.newCards.isEmpty)
    }
}
