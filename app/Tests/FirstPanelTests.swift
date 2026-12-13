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

    private let news: Set<String> = ["openspot/updates", "openspot/your-releases", "openspot/store-updates"]

    func testANewMacOpensToTheStartingPanelInOrder() async throws {
        await model.beginFirstLaunch()

        let shown = model.cards.filter(\.isOnPanel).filter { !news.contains($0.id) }.map { "\($0.id) \($0.size.name)" }
        XCTAssertEqual(shown, [
            "openspot/new strip", "openspot/store wide", "openspot/spots wide", "start strip"
        ])
        let kept = model.files.config.read().arrangement
        let onPanel = model.cards.filter(\.isOnPanel).filter { !news.contains($0.id) }
        XCTAssertEqual(kept.choices.prefix(onPanel.count).map(\.id), onPanel.map(\.id))
        for card in onPanel {
            XCTAssertEqual(kept.isOnPanel(of: card.id), true, card.id)
            XCTAssertEqual(kept.size(of: card.id), card.size, card.id)
        }
        for id in news {
            XCTAssertNil(kept.isOnPanel(of: id), id)
        }
        for id in ["emoji", "snippets", "apps", "files", "links", "openspot/timeline"] {
            XCTAssertTrue(model.entries.contains { $0.spot.id == id }, id)
            XCTAssertEqual(kept.isOnPanel(of: id), false, id)
        }
        XCTAssertTrue(model.newCards.isEmpty)
    }
}
