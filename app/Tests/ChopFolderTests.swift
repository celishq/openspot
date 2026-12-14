import XCTest
@testable import OpenspotCore

final class ChopFolderTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder(named: "chop-\(UUID().uuidString)")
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
        try write("finish.png")
        try write("chop.toml", "relief = \"flat\"\nfinish = \"foil\"\nshine = 0.4\nsymbol = \"seal.fill\"\n")
        let chop = ChopFolder(url: folder).read()

        let values = Dictionary(grouping: chop.fields, by: \.0).mapValues { $0.map(\.1) }

        XCTAssertEqual(Chop(values: values), chop)
        XCTAssertEqual(Chop(values: [:]), .plain)
    }

    func testKeptLevelsComeBackAndTheOtherLinesStay() throws {
        try write("chop.toml", "# how\nsymbol = \"seal.fill\"\nrelief = \"raised\"\ndepth = \"1\"\n")
        let chop = ChopFolder(url: folder).read().with(relief: .pressed, depth: 2.5, finish: .sheen, shine: 0.25)

        try ChopFolder(url: folder).keep(chop)

        XCTAssertEqual(ChopFolder(url: folder).read(), chop)
        let text = try String(contentsOf: folder.appendingPathComponent("chop.toml"), encoding: .utf8)
        XCTAssertEqual(text, "# how\nsymbol = \"seal.fill\"\nrelief = \"pressed\"\ndepth = \"2.50\"\nfinish = \"sheen\"\nshine = \"0.25\"\n")
    }

    func testALevelStaysInItsRangeAndAWholeOneIsKeptWithNoFraction() throws {
        let chop = Chop.plain.with(depth: 40, shine: -1)

        try ChopFolder(url: folder).keep(chop)

        XCTAssertEqual(chop.depth, 3)
        XCTAssertEqual(chop.shine, 0)
        let text = try String(contentsOf: folder.appendingPathComponent("chop.toml"), encoding: .utf8)
        XCTAssertEqual(text, "relief = \"raised\"\ndepth = \"3\"\nfinish = \"foil\"\nshine = \"0\"\n")
    }

    func testKeepingMakesTheFolderAndAChopThatCameWithASpotBecomesYourOwn() throws {
        let fresh = ChopFolder(url: folder.appendingPathComponent("accounts/a/chop"))
        try fresh.keep(Chop.plain.with(finish: Chop.Finish.none))
        XCTAssertEqual(fresh.read().finish, Chop.Finish.none)

        try write(ChopFiles.fileName, "{}")
        try ChopFolder(url: folder).keep(.plain)
        XCTAssertFalse(ChopFiles.isTravelled(folder))
    }

    func testSettingsThatDoNotReadStayAsTheyAre() throws {
        try write("chop.toml", "relief = = \"raised\"\n")

        XCTAssertThrowsError(try ChopFolder(url: folder).keep(.plain)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "Openspot cannot read `chop.toml`. Fix it, or remove it for a new one.")
        }
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("chop.toml"), encoding: .utf8), "relief = = \"raised\"\n")
    }
}
