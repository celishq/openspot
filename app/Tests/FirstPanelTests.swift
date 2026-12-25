import XCTest
@testable import OpenspotCore

@MainActor
final class FirstPanelTests: PanelCase {
    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_CORE": Repo.root.appendingPathComponent("core").path]) { _, new in new }
    }

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    func testANewMacOpensToTheStartingPanelInOrder() async throws {
        await model.beginFirstLaunch()

        let shown = model.cards.filter(\.wantsPanel).filter { $0.id != "openspot/updates" }.map { "\($0.id) \($0.size.name)" }
        XCTAssertEqual(shown, [
            "alerts strip", "openspot/new strip", "openspot/store wide", "openspot/spots wide", "start strip"
        ])
        let kept = model.files.config.read().arrangement
        let onPanel = model.cards.filter(\.wantsPanel).filter { $0.id != "openspot/updates" }
        XCTAssertEqual(kept.choices.prefix(onPanel.count).map(\.id), onPanel.map(\.id))
        for card in onPanel {
            XCTAssertEqual(kept.isOnPanel(of: card.id), true, card.id)
            XCTAssertEqual(kept.size(of: card.id), card.size, card.id)
        }
        XCTAssertNil(kept.isOnPanel(of: "openspot/updates"))
        for id in ["openspot/your-releases", "openspot/store-updates", "openspot/hub", "openspot/aliases", "openspot/feedback", "emoji", "snippets", "apps", "files", "links", "openspot/timeline"] {
            XCTAssertTrue(model.entries.contains { $0.spot.id == id }, id)
            XCTAssertEqual(kept.isOnPanel(of: id), false, id)
        }
        XCTAssertTrue(model.newCards.isEmpty)
    }
}
