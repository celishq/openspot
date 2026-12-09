import XCTest
@testable import OpenspotCore

@MainActor
final class PanelClickAreaTests: PanelCase {
    func testTheClickAreaIsTheBackdropWithoutItsHaloAndOfAnOpenSheetReachesTheFootOfTheSheet() async throws {
        await model.reload()
        let panel = try XCTUnwrap(model.clickArea)
        XCTAssertEqual(panel, model.backdrop.insetBy(dx: SpotTokens.halo, dy: SpotTokens.halo))
        try await openList()

        XCTAssertEqual(model.clickArea?.maxY, model.backdrop.height - SpotTokens.halo)
        XCTAssertNotEqual(model.clickArea, panel)
    }

    func testTheHandleAreaLiesAboveTheFieldOfAShownGridAndGoesWithASheetOrArrange() async throws {
        await model.reload()
        XCTAssertNil(model.handleArea)
        model.isShown = true

        let handle = try XCTUnwrap(model.handleArea)
        XCTAssertEqual(handle.maxY, SpotTokens.fieldRect(room: 0).minY)
        XCTAssertEqual(handle.midX, SpotTokens.fieldRect(room: 0).midX)
        try await openList()
        XCTAssertNil(model.handleArea)
    }

    func testArrangeHasNoHandleArea() async throws {
        await model.reload()
        model.isShown = true
        model.arrange()

        XCTAssertNil(model.handleArea)
    }

    func testArrangeTakesEveryClickWhileThePanelMovesIntoTheLibrary() async throws {
        await model.reload()
        host.heldEnds = []
        model.arrange()

        XCTAssertTrue(model.arranging == .library)
        XCTAssertNil(model.clickArea)
    }
}
