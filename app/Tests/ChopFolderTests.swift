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

        XCTAssertEqual(chop.files[.shape]?.path, folder.appendingPathComponent("shape.svg").path)
        XCTAssertEqual(chop.files[.body]?.path, folder.appendingPathComponent("body.png").path)
        XCTAssertEqual(chop.files[.relief]?.path, folder.appendingPathComponent("relief.svg").path)
        XCTAssertEqual(chop.relief, .pressed)
        XCTAssertEqual(chop.signedDepth, -2)
        XCTAssertTrue(chop.reliefIsShape)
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
        XCTAssertTrue(Chop.plain.reliefIsShape)
        XCTAssertTrue(Chop.plain.hasFoilColor)

        try write("chop.toml", "symbol = \"seal.fill\"\n")
        let named = ChopFolder(url: folder).read()
        XCTAssertEqual(named.symbol, "seal.fill")

        try write("chop.toml", "symbol = \"\"\n")
        let bare = ChopFolder(url: folder).read()
        XCTAssertEqual(bare.symbol, "")
        XCTAssertFalse(bare.reliefIsShape)

        try write("relief.png")
        XCTAssertFalse(ChopFolder(url: folder).read().reliefIsShape)
    }

    func testAFinishPictureIsTheMaskOfTheFinish() throws {
        XCTAssertNil(ChopFolder(url: folder).read().files[.finish])

        try write("finish.png")
        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.files[.finish]?.path, folder.appendingPathComponent("finish.png").path)
    }

    func testANormalMapWinsOverAHeightMapAndAShape() throws {
        try write("relief.svg")
        try write("relief.png")
        try write("normal.png")

        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.files[.relief]?.path, folder.appendingPathComponent("normal.png").path)
        XCTAssertTrue(chop.reliefIsNormal)
        XCTAssertFalse(chop.reliefIsShape)
        XCTAssertFalse(Chop(files: [.relief: ChopFile(path: "/chop/relief.png")]).reliefIsNormal)
    }

    func testAHeightMapWinsOverAShapeAndTheDepthStaysInItsRange() throws {
        try write("relief.svg")
        try write("relief.png")
        try write("chop.toml", "depth = 40\n")

        let chop = ChopFolder(url: folder).read()

        XCTAssertEqual(chop.files[.relief]?.path, folder.appendingPathComponent("relief.png").path)
        XCTAssertFalse(chop.reliefIsShape)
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
        XCTAssertTrue(ChopFolder(url: folder).isOwn())
    }

    func testAReplacedFileOfTheSameNameMakesAnotherChop() throws {
        try write("body.png", "one")
        let first = ChopFolder(url: folder).read()
        XCTAssertEqual(ChopFolder(url: folder).read(), first)

        try write("body.png", "two")

        XCTAssertNotEqual(ChopFolder(url: folder).read(), first)
    }

    func testTheSettingsNameNoFileOfALayer() throws {
        try write("chop.toml", "shape = \"/etc/hosts\"\nshape-file = \"/etc/hosts\"\nbody-file = \"/etc/hosts\"\n")

        XCTAssertEqual(ChopFolder(url: folder).read(), .plain)
    }

    func testSettingsThatDoNotReadStayAsTheyAre() throws {
        try write("chop.toml", "relief = = \"raised\"\n")

        XCTAssertThrowsError(try ChopFolder(url: folder).keep(.plain)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "Openspot cannot read `chop.toml`. Fix it, or remove it for a new one.")
        }
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("chop.toml"), encoding: .utf8), "relief = = \"raised\"\n")
    }

    func testAReadWhileALayerIsReplacedFindsTheFileOrNone() async throws {
        let folder = ChopFolder(url: try temporaryFolder())
        let file = folder.url.appendingPathComponent(try XCTUnwrap(ChopLayer.allCases.first?.names.first))
        let writes = Task.detached {
            while !Task.isCancelled {
                try Data("<svg/>".utf8).write(to: file)
                try FileManager.default.removeItem(at: file)
            }
        }

        for _ in 0..<5000 { XCTAssertLessThanOrEqual(folder.read().files.count, 1) }

        writes.cancel()
        _ = await writes.result
    }
}
