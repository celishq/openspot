import XCTest
@testable import OpenspotCore

final class PictureLibraryTests: XCTestCase {
    private var root: URL!
    private var library: PictureLibrary!

    override func setUpWithError() throws {
        root = try temporaryFolder()
        library = PictureLibrary(folder: root.appendingPathComponent("library"), stock: [root.appendingPathComponent("stock")])
    }

    private func picture(_ name: String, width: Int = 64) throws -> URL {
        let url = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try url.writePicture(width: width)
        return url
    }

    func testAPictureAndAStickerEachStayInTheirOwnList() throws {
        try library.add(picture("Sea.png"), as: .pictures)
        try library.add(picture("horn.png"), as: .stickers)

        XCTAssertEqual(library.read().photos.map(\.lastPathComponent), ["Sea.png"])
        XCTAssertEqual(library.read().stickers.map(\.lastPathComponent), ["horn.png"])
    }

    func testTheSameFileAddedTwiceIsOnePictureAndAnotherOfItsNameIsASecond() throws {
        let first = try library.add(picture("one/photo.png"), as: .pictures)
        let same = try library.add(picture("two/photo.png"), as: .pictures)
        let other = try library.add(picture("three/photo.png", width: 90), as: .pictures)

        XCTAssertEqual(first, same)
        XCTAssertEqual(other.lastPathComponent, "photo 2.png")
        XCTAssertEqual(library.read().photos.count, 2)
    }

    func testTheNewestComesFirstAndNoneIsLeftOut() throws {
        for number in 1...20 {
            let kept = try library.add(picture("Sea \(number)a.png", width: 40 + number), as: .pictures)
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(number))], ofItemAtPath: kept.path)
        }

        XCTAssertEqual(library.read().photos.count, 20)
        XCTAssertEqual(library.read().photos.first?.lastPathComponent, "Sea 20a.png")
    }

    func testAPictureOfTheAppIsNotAdded() throws {
        let stock = try picture("stock/Openspot 1.png")

        XCTAssertEqual(try library.add(stock, as: .pictures), stock)

        XCTAssertEqual(library.read().photos, [])
        XCTAssertTrue(library.holds(stock))
    }

    func testACopyForAThemeReusesTheSameFileUnlessItsNameIsTaken() throws {
        let sea = try picture("Sea.png"), folder = root.appendingPathComponent("pictures")

        let first = try PictureLibrary.copy(sea, into: folder)
        XCTAssertEqual(try PictureLibrary.copy(sea, into: folder), first)
        XCTAssertEqual(try PictureLibrary.copy(sea, into: folder, avoiding: ["Sea.png"]).lastPathComponent, "Sea 2.png")
    }
}
