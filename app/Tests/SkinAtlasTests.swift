import CoreGraphics
import XCTest
@testable import OpenspotCore

final class SkinAtlasTests: XCTestCase {
    private func pixels(_ side: Int, _ colour: (Int, Int) -> (UInt8, UInt8, UInt8)) -> [UInt8] {
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        for y in 0..<side {
            for x in 0..<side {
                let (r, g, b) = colour(x, y)
                (bytes[(y * side + x) * 4], bytes[(y * side + x) * 4 + 1], bytes[(y * side + x) * 4 + 2]) = (r, g, b)
            }
        }
        return bytes
    }

    func testASewnPictureMeetsItselfAtEachEdge() {
        let from = 120, to = 96
        let wave = pixels(from) { x, y in
            let v = UInt8(128 + 60 * sin(Double(x) * 0.31) + 40 * cos(Double(y) * 0.23 + Double(x) * 0.05))
            return (v, v, v)
        }
        let sewn = SkinTexture.sewn(wave, from: from, to: to)
        func value(_ x: Int, _ y: Int) -> Int { Int(sewn[(y * to + x) * 4]) }
        let seam = (0..<to).map { abs(value(to - 1, $0) - value(0, $0)) }.max()!
        let inside = (0..<to).map { abs(value(to / 2, $0) - value(to / 2 + 1, $0)) }.max()!

        XCTAssertEqual(sewn.count, to * to * 4)
        XCTAssertLessThan(seam, inside * 3 + 6)
    }

    func testTheLieOfHairIsReadFromThePicture() {
        let side = 64
        let upright = SkinTexture(pixels: pixels(side) { x, _ in x % 6 < 3 ? (220, 220, 220) : (40, 40, 40) }, side: side, aspect: 1, wraps: false)
        let level = SkinTexture(pixels: pixels(side) { _, y in y % 6 < 3 ? (220, 220, 220) : (40, 40, 40) }, side: side, aspect: 1, wraps: false)

        XCTAssertGreaterThan(abs(upright.lie(at: 32, 32).y), 0.9)
        XCTAssertGreaterThan(abs(level.lie(at: 32, 32).x), 0.9)
        XCTAssertGreaterThan(upright.coherence, 0.9)
    }

    func testAnAtlasStacksThePictureItsMapsAndItsSoftCopy() throws {
        let side = 32
        let texture = SkinTexture(pixels: pixels(side) { _, _ in (200, 100, 50) }, side: side, aspect: 1, wraps: true)
        let image = try XCTUnwrap(texture.atlas(isSoft: true))

        XCTAssertEqual(image.width, side)
        XCTAssertEqual(image.height, 3 * side)
    }

    func testOnlyAVeryLightPhotoTakesDarkWords() throws {
        let photo = try temporaryFolder().appendingPathComponent("a.png")
        try photo.writePicture()
        let atlas = try XCTUnwrap(SkinAtlas.read(SkinAtlas.Key(picture: photo, isSewn: false, isSoft: true)))

        XCTAssertEqual(atlas.facts.light, 0.2 * 0.3 + 0.6 * 0.59 + 0.7 * 0.11, accuracy: 0.12)
        XCTAssertFalse(atlas.facts.isLight)
        XCTAssertFalse(SkinAtlas.Facts(aspect: 1, tile: 1, grain: 0, light: 0.58).isLight)
        XCTAssertTrue(SkinAtlas.Facts(aspect: 1, tile: 1, grain: 0, light: 0.83).isLight)
    }

    func testAMaterialWithNoPictureLiesOnTheCardColour() throws {
        var skin = Skin(stickersIn: try temporaryFolder())
        let card = try XCTUnwrap(HexColor(text: "#FF2D92"))
        XCTAssertNil(skin.atlas(filling: card))

        skin.material = .hard
        let key = try XCTUnwrap(skin.atlas(filling: card))
        let atlas = try XCTUnwrap(SkinAtlas.read(key))

        XCTAssertNil(skin.atlas(filling: nil))
        XCTAssertEqual(atlas.facts.light, 1 * 0.3 + 0.176 * 0.59 + 0.573 * 0.11, accuracy: 0.05)
    }
}
