import XCTest
@testable import OpenspotCore

@MainActor
final class PanelClickAreaTests: PanelCase {
    func testTheClickAreaIsTheBackdropWithoutItsHalo() async throws {
        await model.reload()

        let backdrop = model.backdrop
        XCTAssertEqual(model.clickArea, CGRect(x: SpotTokens.halo, y: SpotTokens.halo, width: backdrop.width - 2 * SpotTokens.halo, height: backdrop.height - 2 * SpotTokens.halo))
    }

    func testTheClickAreaOfAnOpenSheetReachesTheFootOfTheSheet() async throws {
        await model.reload()
        let panel = try XCTUnwrap(model.clickArea)
        try await openList()

        XCTAssertEqual(model.clickArea?.maxY, model.backdrop.height - SpotTokens.halo)
        XCTAssertNotEqual(model.clickArea, panel)
    }

    func testArrangeTakesEveryClick() async throws {
        await model.reload()
        model.arrange()

        XCTAssertTrue(model.arranging == .full)
        XCTAssertNil(model.clickArea)
    }
}
