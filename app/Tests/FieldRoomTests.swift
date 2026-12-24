import Observation
import XCTest
@testable import OpenspotCore

@MainActor
final class FieldRoomTests: PanelCase {
    private func showPanel() async throws {
        try script("alpha", toml: "title = 'Alpha'", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    func testRoomInTheFieldMovesThePanelDownByIt() async throws {
        try await showPanel()
        let top = model.panelOrigin().y
        let height = model.panelHeight.content

        model.takeFieldRoom(40)

        XCTAssertEqual(model.panelOrigin().y, top + 40)
        XCTAssertEqual(model.panelTop, SpotTokens.panelTop + 40)
        XCTAssertEqual(model.panelHeight.content, height + 40)
        XCTAssertEqual(host.motions.last, .move)
    }

    func testTheSameRoomTellsNoReader() async throws {
        try await showPanel()
        model.takeFieldRoom(40)
        nonisolated(unsafe) var changed = false

        withObservationTracking { _ = model.fieldRoom } onChange: { changed = true }
        model.takeFieldRoom(40)

        XCTAssertFalse(changed)
    }

    func testTheCardOfASheetSitsUnderTheRoom() async throws {
        try await showPanel()
        let card = try XCTUnwrap(SpotSheetCard.of("alpha", in: model))
        let before = card.frame(scrollOffset: 0)

        model.takeFieldRoom(40)

        let moved = try XCTUnwrap(SpotSheetCard.of("alpha", in: model)).frame(scrollOffset: 0)
        XCTAssertEqual(moved.minY, before.minY + 40)
    }
}
