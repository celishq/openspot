import XCTest
@testable import OpenspotCore

final class SkinFrameTests: XCTestCase {
    private func frame(_ lay: Skin.Lay = .cards) throws -> SkinFrame {
        let folder = try temporaryFolder()
        try folder.appendingPathComponent("a.png").writePicture()
        try "picture = \"a.png\"\nlay = \"\(lay.rawValue)\"\nzoom = 2\n".write(to: folder.appendingPathComponent("skin.toml"), atomically: true, encoding: .utf8)
        return SkinFrame(skin: try Skin(folder: folder), box: CGSize(width: 200, height: 200), panel: CGSize(width: 289, height: 596), facts: SkinAtlas.Facts(aspect: 1, tile: 400, grain: 0))
    }

    func testTheFrameOfEachCardHasTheShapeOfTheCardItStandsFor() throws {
        let folder = try temporaryFolder()
        try folder.appendingPathComponent("a.png").writePicture()
        try "picture = \"a.png\"\nlay = \"cards\"\n".write(to: folder.appendingPathComponent("skin.toml"), atomically: true, encoding: .utf8)
        let wide = SkinFrame(skin: try Skin(folder: folder), box: CGSize(width: 200, height: 200), panel: CGSize(width: 289, height: 596), card: CGSize(width: 140, height: 56), facts: SkinAtlas.Facts(aspect: 1, tile: 400, grain: 0))

        XCTAssertEqual(wide.rect.width / wide.rect.height, 140.0 / 56, accuracy: 0.01)
        XCTAssertEqual(wide.rect.width, 200, accuracy: 0.5)
    }

    func testTheCommonestCardSizeOfAPanelIsTheOneMostCardsHave() {
        let placements = [SpotPlacement(index: 0, row: 0, column: 0, size: .strip), SpotPlacement(index: 1, row: 1, column: 0, size: .wide), SpotPlacement(index: 2, row: 1, column: 2, size: .wide), SpotPlacement(index: 3, row: 2, column: 0, size: .small)]

        XCTAssertEqual(SpotSize.commonest(in: placements), .wide)
        XCTAssertNil(SpotSize.commonest(in: []))
    }

    func testAMoveStopsAtTheEdgeOfThePhoto() throws {
        var frame = try frame()
        let size = frame.rect.size
        frame.move(to: CGPoint(x: 900, y: -900))

        XCTAssertEqual(frame.rect.maxX, 200, accuracy: 0.5)
        XCTAssertEqual(frame.rect.minY, 0, accuracy: 0.5)
        XCTAssertEqual(frame.rect.width, size.width, accuracy: 0.01)
    }

    func testACornerHoldsTheCornerAcrossFromIt() throws {
        var frame = try frame()
        let start = frame.rect
        frame.resize(from: start, side: CGVector(dx: 1, dy: 1), to: CGPoint(x: start.maxX - 30, y: start.maxY - 30))

        XCTAssertEqual(frame.rect.minX, start.minX, accuracy: 0.5)
        XCTAssertEqual(frame.rect.minY, start.minY, accuracy: 0.5)
        XCTAssertEqual(frame.rect.width, start.width - 30, accuracy: 1)
    }

    func testAZoomHoldsThePointUnderThePointer() throws {
        var frame = try frame()
        let start = frame.rect, point = CGPoint(x: start.minX + start.width / 4, y: start.minY + start.height / 4)
        frame.zoom(to: start.width * 0.8, about: point)

        XCTAssertEqual((point.x - frame.rect.minX) / frame.rect.width, 0.25, accuracy: 0.01)
        XCTAssertEqual(frame.rect.width, start.width * 0.8, accuracy: 0.5)
    }

    func testOnlyPiecesZoomOutPastTheWholePhoto() throws {
        var cards = try frame(), pieces = try frame(.pieces)
        cards.zoom(to: 2000, about: .zero)
        pieces.zoom(to: 2000, about: .zero)

        XCTAssertEqual(cards.skin[.zoom], 1, accuracy: 0.01)
        XCTAssertLessThan(pieces.skin[.zoom], 2)
    }

    func testTheCropOfATiledPictureShowsThePictureItselfNotItsSewnTile() throws {
        let tiled = try frame(.pieces).skin

        XCTAssertEqual(tiled.atlas?.isSewn, true)
        XCTAssertEqual(tiled.plainAtlas?.isSewn, false)
        XCTAssertEqual(tiled.plainAtlas?.picture, tiled.picture)
    }
}
