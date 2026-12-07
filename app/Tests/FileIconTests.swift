import XCTest
@testable import OpenspotCore

final class FileIconTests: XCTestCase {
    func testEachPathTakesTheIconOfItsTypeOrItsOwn() {
        let pane = "/System/Library/ExtensionKit/Extensions/Wi-Fi.appex"
        let cases: [(name: String, path: String, icon: FileIcon)] = [
            ("a file of one type", "/a/report.pdf", .type("pdf")),
            ("a file of the same type in capitals", "/a/report.PDF", .type("pdf")),
            ("an app", "/Applications/Safari.app", .file("/Applications/Safari.app")),
            ("an extension", pane, .file(pane)),
            ("a path with no extension", "/Users/me/Downloads", .file("/Users/me/Downloads"))
        ]

        for path in cases {
            XCTAssertEqual(FileIcon(path: path.path), path.icon, path.name)
        }
        XCTAssertEqual(FileIcon(path: "/a/report.PDF"), FileIcon(path: "/b/notes.pdf"))
    }

    func testAnItemTakesTheIconOfItsImageOrItsFileOrNone() {
        XCTAssertEqual(SpotItem(title: "A", run: "a", picture: .image("/icons/a.icon")).icon, .image("/icons/a.icon"), "an image")
        XCTAssertEqual(SpotItem(title: "A", run: "a", picture: .file("/a/report.pdf")).icon, .type("pdf"), "a file")
        XCTAssertNil(SpotItem(title: "A", run: "a").icon, "neither")
    }
}
