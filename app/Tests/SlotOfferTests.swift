import XCTest
@testable import OpenspotCore

@MainActor
final class SlotOfferTests: PanelCase {
    private func arrange(off: [String]) async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        try script("gamma", toml: "title = 'Gamma'", "")
        _ = try model.files.config.change { config in
            for id in off { config.arrangement.set(isOnPanel: false, of: id) }
        }
        await model.reload()
        model.arrange()
    }

    private func place(of id: String) -> SpotPlacement? {
        model.visible.firstIndex { $0.id == id }.map { model.placements[$0] }
    }

    private var lastFree: PanelCell {
        get throws { try XCTUnwrap(model.freeCells.last) }
    }

    func testAPickFromASlotsOfferLandsTheSpotInThatCellAndClosesTheOffer() async throws {
        try await arrange(off: ["beta"])
        let cell = try lastFree

        model.offerSlot(cell)
        XCTAssertEqual(model.slotOffer?.cell, cell)
        model.pickSlot("beta")

        XCTAssertEqual(place(of: "beta")?.cell, cell)
        XCTAssertNil(model.slotOffer)
    }

    func testTheOfferListsOnlyTheSpotsOffThePanelAndReturnPicksItsFirstMatch() async throws {
        try await arrange(off: ["beta", "gamma"])
        let cell = try lastFree

        model.offerSlot(cell)
        XCTAssertEqual(model.slotOffer?.choices.map(\.id), ["beta", "gamma"])
        XCTAssertNil(model.slotOffer?.note)
        model.searchSlot("gam")
        XCTAssertEqual(model.slotOffer?.choices.map(\.id), ["gamma"])
        model.pickSlot()

        XCTAssertEqual(place(of: "gamma")?.cell, cell)
    }

    func testWithNoSpotOffThePanelTheOfferIsEmptyAndSaysSo() async throws {
        try await arrange(off: [])

        model.offerSlot(try lastFree)

        XCTAssertEqual(model.slotOffer?.choices, [])
        XCTAssertEqual(model.slotOffer?.note, "Every spot is on your panel")
    }

    func testPointingAtAnEmptySlotMarksItAndPointingAtACardDoesNot() async throws {
        try await arrange(off: ["beta"])
        let cell = try lastFree
        let rect = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
        let card = try XCTUnwrap(model.placements.first).rect

        model.point(at: .panel(CGPoint(x: rect.midX, y: rect.midY)))
        XCTAssertEqual(model.pointedSlot, cell)
        model.point(at: .panel(CGPoint(x: card.midX, y: card.midY)))
        XCTAssertNil(model.pointedSlot)
    }
}
