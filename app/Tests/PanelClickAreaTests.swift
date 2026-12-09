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

    func testThePanelInTheLibraryTakesClicksOnItsCardsAndItsMenuAndNoneWhileItsPaneIsHidden() async throws {
        await model.reload()
        model.arrange()
        XCTAssertEqual(model.libraryDock, .docked)
        let cards = model.backdrop.insetBy(dx: SpotTokens.halo - SpotTokens.cornerMark, dy: SpotTokens.halo - SpotTokens.cornerMark)

        XCTAssertEqual(model.clickArea, cards)
        let menu = ActionMenuFrame(item: CGRect(x: -300, y: 40, width: 200, height: 30), height: 120, bounds: CGRect(x: -600, y: -100, width: 1400, height: 900))
        model.menuFrame = menu
        XCTAssertEqual(model.clickArea, cards.union(menu.rect))
        model.menuFrame = nil
        model.togglePane()
        XCTAssertEqual(model.clickArea, .zero)
    }
}
