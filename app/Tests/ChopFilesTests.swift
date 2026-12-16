import XCTest
@testable import OpenspotCore

final class ChopFilesTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = try temporaryFolder()
    }

    private var own: ChopFolder { ChopFolder(url: root.appendingPathComponent("own", isDirectory: true)) }

    private func write(_ name: String, _ data: Data) throws {
        try FileManager.default.createDirectory(at: own.url, withIntermediateDirectories: true)
        try data.write(to: own.url.appendingPathComponent(name))
    }

    private func lookup(_ blobs: [Data]) -> (String) -> Data? {
        let named = Dictionary(blobs.map { (FileHash.name(of: $0), $0) }, uniquingKeysWith: { first, _ in first })
        return { named[$0] }
    }

    func testAChopTravelsAsAListOfItsFilesThatWritesBackTheSameChop() throws {
        try write("chop.toml", Data("symbol = \"star\"\nfinish = \"sheen\"\n".utf8))
        try write("shape.svg", Data("<svg/>".utf8))
        try write("notes.txt", Data("not a chop file".utf8))

        let travel = try XCTUnwrap(ChopFiles.read(own))
        let copy = root.appendingPathComponent("copy", isDirectory: true)

        XCTAssertEqual(Set(travel.files.hashes.keys), ["chop.toml", "shape.svg"])
        XCTAssertTrue(ChopFiles.write(travel.hash, blob: lookup(travel.blobs), to: copy))
        XCTAssertEqual(ChopFolder(url: copy).read().symbol, "star")
        XCTAssertEqual(ChopFolder(url: copy).read().finish, .sheen)
        XCTAssertNotNil(ChopFolder(url: copy).read().files[.shape])
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.appendingPathComponent("notes.txt").path))
    }

    func testAChopWithLargePicturesTravelsWholeWithSmallerPictures() throws {
        let large = try TestPicture.png(width: 900, height: 900)
        XCTAssertGreaterThan(large.count, ChopLayer.limit)
        try write("chop.toml", Data("finish = \"sheen\"\n".utf8))
        try write("shape.svg", Data("<svg/>".utf8))
        for name in ["body.png", "relief.png", "finish.png"] { try write(name, large) }

        let travel = try XCTUnwrap(ChopFiles.read(own))
        let copy = root.appendingPathComponent("copy", isDirectory: true)

        XCTAssertTrue(ChopFiles.write(travel.hash, blob: lookup(travel.blobs), to: copy))
        XCTAssertEqual(Set(travel.files.hashes.keys), ["chop.toml", "shape.svg", "body.png", "relief.png", "finish.png"])
        XCTAssertEqual(travel.blobs.filter { $0.count > ChopLayer.limit }.count, 0)
        XCTAssertEqual(TestPicture.read(try Data(contentsOf: copy.appendingPathComponent("body.png"))).type, "public.png")
        XCTAssertEqual(try Data(contentsOf: own.url.appendingPathComponent("body.png")), large)
        XCTAssertEqual(ChopFiles.read(own)?.hash, travel.hash)
    }

    func testAFileThatCannotBeMadeSmallerStaysBehindAloneAndTheRestTravels() throws {
        try write("chop.toml", Data("symbol = \"star\"\n".utf8))
        try write("shape.svg", Data(count: ChopLayer.limit + 1))
        try write("body.png", try TestPicture.png(width: 16, height: 16))

        XCTAssertEqual(Set(try XCTUnwrap(ChopFiles.read(own)).files.hashes.keys), ["chop.toml", "body.png"])
    }

    func testNoChopFileTravelsNothing() {
        XCTAssertNil(ChopFiles.read(own))
    }

    func testAChopWhoseFileDoesNotMatchItsHashIsNotWritten() throws {
        try write("chop.toml", Data("symbol = \"star\"\n".utf8))
        let travel = try XCTUnwrap(ChopFiles.read(own))
        let copy = root.appendingPathComponent("copy", isDirectory: true)
        let swapped = { (hash: String) -> Data? in hash == travel.hash ? self.lookup(travel.blobs)(hash) : Data("symbol = \"bolt\"\n".utf8) }

        XCTAssertFalse(ChopFiles.write(travel.hash, blob: swapped, to: copy))
        XCTAssertFalse(ChopFiles.write(travel.hash, blob: { _ in nil }, to: copy))
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
    }
}
