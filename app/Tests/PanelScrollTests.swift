import XCTest
@testable import OpenspotCore

@MainActor
final class PanelScrollTests: PanelCase {
    private let scroll: CGFloat = 100

    private func openScrolled() async throws -> SpotPlacement {
        for name in (1...24).map({ "card\($0)" }) { try script(name, toml: "title = '\(name)'", "true") }
        await openPanel()
        try await wait("the panel") { self.model.isShown }
        model.panelScrolled(to: scroll)
        return try XCTUnwrap(model.placements.first { $0.row > 1 })
    }

    private func corner(of placement: SpotPlacement) -> CGPoint {
        CGPoint(x: SpotTokens.halo + placement.rect.minX, y: model.panelTop - scroll + placement.rect.minY)
    }

    func testARightClickOnAScrolledPanelOpensTheMenuOfTheCardUnderThePointer() async throws {
        let placement = try await openScrolled()
        let corner = corner(of: placement)

        model.openMenu(at: CGPoint(x: corner.x + 4, y: corner.y + 4))

        XCTAssertEqual(model.menuTarget?.entry.id, model.visible[placement.index].id)
    }

    func testACardLiftedOnAScrolledPanelStartsWhereItShows() async throws {
        let placement = try await openScrolled()
        let corner = corner(of: placement)
        model.beginQuickArrange()

        model.dragSpot(model.visible[placement.index].id, by: CGSize(width: 2, height: 0))

        XCTAssertEqual(model.lift.origin, CGPoint(x: corner.x + 2, y: corner.y))
    }
}
