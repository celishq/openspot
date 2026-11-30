import XCTest
@testable import OpenspotCore

final class ChopFolderTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("chop-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func write(_ name: String, _ text: String = "x") throws {
        try text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    func testAnEmptyFolderGivesThePlainChop() {
        XCTAssertEqual(ChopFolder(url: folder).read(), .plain)
        XCTAssertEqual(ChopFolder(url: folder.appendingPathComponent("none")).read(), .plain)
    }

    func testEachFileNamesItsLayerAndTheSettingsNameTheReliefAndTheFinish() throws {
        try write("shape.svg")
        try write("body.png")
        try write("relief.svg")
        try write("chop.toml", "# how\nrelief = \"pressed\"\ndepth = 2\nfinish = \"none\"\n")

        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.shape, folder.appendingPathComponent("shape.svg").path)
        XCTAssertEqual(chop.body, folder.appendingPathComponent("body.png").path)
        XCTAssertEqual(chop.art, folder.appendingPathComponent("relief.svg").path)
        XCTAssertEqual(chop.relief, .pressed)
        XCTAssertEqual(chop.signedDepth, -2)
        XCTAssertTrue(chop.artIsShape)
        XCTAssertFalse(chop.hasFoil)
    }

    func testTheFinishIsFoilSheenOrNoneAndTheShineStaysInItsRange() throws {
        try write("chop.toml", "finish = \"sheen\"\nshine = 4\n")
        let sheen = ChopFolder(url: folder).read()
        XCTAssertEqual(sheen.finish, .sheen)
        XCTAssertTrue(sheen.hasFoil)
        XCTAssertFalse(sheen.hasFoilColor)
        XCTAssertEqual(sheen.shine, 1)

        try write("chop.toml", "finish = \"foil\"\nshine = 0.4\n")
        let foil = ChopFolder(url: folder).read()
        XCTAssertTrue(foil.hasFoilColor)
        XCTAssertEqual(foil.shine, 0.4)
        XCTAssertEqual(Chop(values: Dictionary(uniqueKeysWithValues: foil.fields.map { ($0.0, [$0.1]) })), foil)

        try write("chop.toml", "finish = \"none\"\n")
        XCTAssertFalse(ChopFolder(url: folder).read().hasFoil)
    }

    func testThePlainChopHasASymbolAsItsReliefAndTheSettingsNameAnotherOrNone() throws {
        XCTAssertEqual(Chop.plain.symbol, "signature")
        XCTAssertTrue(Chop.plain.artIsShape)
        XCTAssertTrue(Chop.plain.hasFoilColor)

        try write("chop.toml", "symbol = \"seal.fill\"\n")
        let named = ChopFolder(url: folder).read()
        XCTAssertEqual(named.symbol, "seal.fill")
        XCTAssertEqual(Chop(values: Dictionary(uniqueKeysWithValues: named.fields.map { ($0.0, [$0.1]) })), named)

        try write("chop.toml", "symbol = \"\"\n")
        let bare = ChopFolder(url: folder).read()
        XCTAssertEqual(bare.symbol, "")
        XCTAssertFalse(bare.artIsShape)

        try write("relief.png")
        XCTAssertFalse(ChopFolder(url: folder).read().artIsShape)
    }

    func testAFinishPictureIsTheMaskOfTheFinish() throws {
        XCTAssertNil(ChopFolder(url: folder).read().mask)

        try write("finish.png")
        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.mask, folder.appendingPathComponent("finish.png").path)
        XCTAssertEqual(Chop(values: Dictionary(uniqueKeysWithValues: chop.fields.map { ($0.0, [$0.1]) })), chop)
    }

    func testANormalMapWinsOverAHeightMapAndAShape() throws {
        try write("relief.svg")
        try write("relief.png")
        try write("normal.png")

        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.art, folder.appendingPathComponent("normal.png").path)
        XCTAssertTrue(chop.artIsNormal)
        XCTAssertFalse(chop.artIsShape)
        XCTAssertFalse(Chop(values: ["art": ["/chop/relief.png"]]).artIsNormal)
    }

    func testAHeightMapWinsOverAShapeAndTheDepthStaysInItsRange() throws {
        try write("relief.svg")
        try write("relief.png")
        try write("chop.toml", "depth = 40\n")

        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.art, folder.appendingPathComponent("relief.png").path)
        XCTAssertFalse(chop.artIsShape)
        XCTAssertEqual(chop.signedDepth, 3)
    }

    func testAChopComesBackWholeFromTheFieldsOfItsBlock() throws {
        try write("shape.svg")
        try write("chop.toml", "relief = \"flat\"\n")
        let chop = ChopFolder(url: folder).read()

        let values = Dictionary(grouping: chop.fields, by: \.0).mapValues { $0.map(\.1) }

        XCTAssertEqual(Chop(values: values), chop)
        XCTAssertEqual(Chop(values: [:]), .plain)
    }
}
