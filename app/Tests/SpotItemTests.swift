import XCTest
@testable import OpenspotCore

final class SpotItemTests: XCTestCase {
    func testAnAppIconAPictureOrABadgedIconSitsOnACardAndAPlainSymbolDoesNot() {
        let safari = SpotItem(title: "Copy", run: "a", picture: .file("/Applications/Safari.app"))
        let shot = SpotItem(title: "Shot", run: "b", picture: .image("/tmp/shot.png"))
        let visit = SpotItem(title: "Notes", run: "c", picture: .symbol("note.text"), badge: "arrow.uturn.backward")
        let plain = SpotItem(title: "Star", run: "d", picture: .symbol("star"))
        let file = SpotItem(title: "Notes", run: "e", picture: .file("/tmp/notes.txt"))

        XCTAssertEqual([safari, shot, visit, plain, file].map(\.cardLook), [.file(.file("/Applications/Safari.app")), .file(.image("/tmp/shot.png")), .symbol("note.text"), nil, nil])
    }
}
