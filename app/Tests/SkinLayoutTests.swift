import XCTest
@testable import OpenspotCore

final class SkinLayoutTests: XCTestCase {
    private func skin(_ lay: Skin.Lay, _ values: [String: String] = [:]) -> Skin {
        var skin = Skin(in: URL(fileURLWithPath: "/"))
        skin.wear(URL(fileURLWithPath: "/fur.png"), guess: SkinGuess(facts: SkinTexture.Facts(coherence: 0.5, spread: 0.5, tone: 0.05, detail: 0.5), labels: [:]))
        skin.lay = lay
        for (name, text) in values {
            if let number = Skin.Number(rawValue: name), let value = Double(text) { skin[number] = value }
        }
        return skin
    }

    private let atlas = SkinAtlas.Facts(aspect: 2, tile: 400, grain: 0)
    private let card = CGSize(width: 100, height: 50)
    private let panel = CGSize(width: 289, height: 444)

    func testAPictureCoversTheCardItLiesOn() {
        let place = skin(.cards).place(of: CGRect(origin: CGPoint(x: 40, y: 40), size: card), in: panel, seed: .zero, facts: atlas)

        XCTAssertEqual(place.tile, CGSize(width: 100, height: 50))
        XCTAssertEqual(place.origin, .zero)
    }

    func testAnOpenSheetShowsTheWholePictureWhereItsCardShowsAZoomedPart() {
        let zoomed = skin(.cards, ["zoom": "3", "x": "0.2", "y": "0.8"])
        let sheet = CGRect(x: 0, y: 0, width: 300, height: 400)

        let place = zoomed.onSheet.place(of: sheet, in: panel, seed: .zero, facts: atlas)

        XCTAssertEqual(place.tile, CGSize(width: 800, height: 400))
        XCTAssertEqual(place.origin, CGPoint(x: 250, y: 0))
        XCTAssertEqual(zoomed.place(of: CGRect(origin: .zero, size: card), in: panel, seed: .zero, facts: atlas).tile.width, 300)
    }

    func testTheOpenViewKeepsAPartOfItsOwnApartFromTheCard() {
        var skin = skin(.cards, ["zoom": "3", "x": "0.2"])
        var open = skin.withOpenPart
        open[.zoom] = 2
        open[.x] = 0.7
        skin.takeOpenPart(of: open)

        XCTAssertEqual(skin[.zoom], 3)
        XCTAssertEqual(skin[.x], 0.2)
        XCTAssertEqual(skin.onSheet[.zoom], 2)
        XCTAssertEqual(skin.onSheet[.x], 0.7)
    }

    func testAPictureOfThePanelLiesOnceOverIt() {
        let place = skin(.panel).place(of: CGRect(origin: CGPoint(x: 10, y: 20), size: card), in: panel, seed: .zero, facts: atlas)

        XCTAssertEqual(place.tile, CGSize(width: 888, height: 444))
        XCTAssertEqual(place.origin, CGPoint(x: 309.5, y: 20))
    }

    func testAMoveNeverBaresAnEdge() {
        let place = skin(.panel, ["x": "0", "y": "1"]).place(of: CGRect(origin: .zero, size: panel), in: panel, seed: .zero, facts: atlas)

        XCTAssertEqual(place.origin, CGPoint(x: 0, y: 0))
    }

    func testPiecesTakeAPlaceOfTheirOwn() {
        let one = skin(.pieces).place(of: CGRect(origin: .zero, size: card), in: panel, seed: CGPoint(x: 10, y: 20), facts: atlas)
        let other = skin(.pieces).place(of: CGRect(origin: CGPoint(x: 99, y: 99), size: card), in: panel, seed: CGPoint(x: 60, y: 20), facts: atlas)

        XCTAssertEqual(one.tile, CGSize(width: 800, height: 400))
        XCTAssertEqual(other.origin.x - one.origin.x, 50)
        XCTAssertEqual(other.origin.y, one.origin.y)
    }

    func testTheFrameOverThePhotoIsThePartThePanelShows() {
        let skin = skin(.panel, ["zoom": "2", "x": "0.9", "y": "0.5"])
        let shown = skin.shown(in: panel, facts: atlas)
        let place = skin.place(of: CGRect(origin: .zero, size: panel), in: panel, seed: .zero, facts: atlas)

        XCTAssertEqual(shown.minX * place.tile.width, place.origin.x, accuracy: 0.001)
        XCTAssertEqual(shown.minY * place.tile.height, place.origin.y, accuracy: 0.001)
        XCTAssertEqual(shown.width * place.tile.width, panel.width, accuracy: 0.001)
        XCTAssertEqual(shown.height * place.tile.height, panel.height, accuracy: 0.001)
    }
}
