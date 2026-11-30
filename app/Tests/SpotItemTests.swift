import XCTest
@testable import OpenspotCore

final class SpotItemTests: XCTestCase {
    func testAPlainRowTakesAFewWords() {
        XCTAssertLessThanOrEqual(MemoryLayout<SpotItem>.stride, 144, "a row is \(MemoryLayout<SpotItem>.stride) bytes")
    }

    func testAnAppIconAPictureOrABadgedIconSitsOnACardAndAPlainSymbolDoesNot() {
        let safari = SpotItem(title: "Copy", run: "a", picture: .file("/Applications/Safari.app"))
        let shot = SpotItem(title: "Shot", run: "b", picture: .image("/tmp/shot.png"))
        let visit = SpotItem(title: "Notes", run: "c", picture: .symbol("note.text"), badge: "arrow.uturn.backward")
        let plain = SpotItem(title: "Star", run: "d", picture: .symbol("star"))
        let file = SpotItem(title: "Notes", run: "e", picture: .file("/tmp/notes.txt"))

        XCTAssertEqual([safari, shot, visit, plain, file].map(\.cardLook), [.file(.file("/Applications/Safari.app")), .file(.image("/tmp/shot.png")), .symbol("note.text"), nil, nil])
    }

    func testARowKeepsItsRareFields() {
        let field = TextBlock.Field(key: "price", value: "3")
        let item = SpotItem(title: "Tea", run: "tea", hides: ["drink"], shortcut: "cmd+t", records: true, file: "/tmp/tea", fields: [field], openTitle: "Brew", section: "Hot", peek: [TextBlock(fields: [field])])

        XCTAssertEqual(item.hides, ["drink"])
        XCTAssertEqual(item.shortcut, "cmd+t")
        XCTAssertEqual(item.file, "/tmp/tea")
        XCTAssertEqual(item.fields, [field])
        XCTAssertEqual(item.openTitle, "Brew")
        XCTAssertEqual(item.section, "Hot")
        XCTAssertEqual(item.peek, [TextBlock(fields: [field])])
        XCTAssertNil(item.card)
        XCTAssertNil(item.number)
        XCTAssertNotEqual(item, SpotItem(title: "Tea", run: "tea"))
    }
}
