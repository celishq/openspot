import XCTest
@testable import OpenspotCore

final class SpotItemTests: XCTestCase {
    func testAnAppIconAPictureOrABadgedIconSitsOnACardAndAPlainSymbolDoesNot() {
        let safari = SpotItem(title: "Copy", run: "a", picture: .file("/Applications/Safari.app"))
        let shot = SpotItem(title: "Shot", run: "b", picture: .image("/tmp/shot.png"))
        let visit = SpotItem(title: "Notes", run: "c", picture: .symbol("note.text"), badge: "arrow.uturn.backward")
        let plain = SpotItem(title: "Star", run: "d", picture: .symbol("star"))
        let file = SpotItem(title: "Notes", run: "e", picture: .file("/tmp/notes.txt"))

        XCTAssertEqual([safari, shot, visit, plain, file].map(\.cardIcon), [.file("/Applications/Safari.app"), .image("/tmp/shot.png"), .symbol("note.text"), nil, nil])
    }

    func testItemsInARowWithTheSameRareFieldsHoldThemOnce() {
        let hides = "hides=tone-light\nhides=tone-dark"
        let items = Frame(text: "item=a\n\(hides)\n\nitem=b\n\(hides)\n\nitem=c\nhides=tone-dark\n\nitem=d\n").items

        XCTAssertEqual(items.map(\.hides), [["tone-light", "tone-dark"], ["tone-light", "tone-dark"], ["tone-dark"], nil])
        XCTAssertTrue(items[1].holdsRareFields(of: items[0]))
        XCTAssertFalse(items[2].holdsRareFields(of: items[1]))
        XCTAssertFalse(items[3].holdsRareFields(of: items[2]))
    }

    func testAFrameHoldsRoomForItsItemsAndNoMore() {
        for count in [600, 900, 1300, 1700] {
            let items = Frame(text: (0 ..< count).map { "item=\($0)\n" }.joined(separator: "\n")).items

            XCTAssertEqual(items.count, count)
            XCTAssertLessThan(items.capacity, count * 5 / 4)
        }
    }
}
