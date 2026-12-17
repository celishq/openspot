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

    func testOnlyAFileAnImageAndALogoAreAPicture() throws {
        let logo = try XCTUnwrap(Logo(name: "github"))

        XCTAssertEqual([Icon.file("/a/report.pdf"), .image("/icons/a.png"), .logo(logo)].map(\.isPicture), [true, true, true])
        XCTAssertEqual([Icon.symbol("star"), .glyph("★"), .color("#ff3b30")].map(\.isPicture), [false, false, false])
    }

    func testFilesOfOneTypeShareAPictureAndAppsDoNot() {
        XCTAssertEqual(Icon.file("/a/report.PDF").pictureID, Icon.file("/b/notes.pdf").pictureID)
        XCTAssertNotEqual(Icon.file("/Applications/Safari.app").pictureID, Icon.file("/Applications/Notes.app").pictureID)
        XCTAssertNotEqual(Icon.image("/a/one.png").pictureID, Icon.image("/a/two.png").pictureID)
    }

    func testAnAttachmentOfASpotWithAnEmojiShowsItsSymbol() throws {
        let spot = { (icon: Icon) in Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/a"), icon: icon) }

        XCTAssertEqual(spot(.glyph("🔥")).attachmentIcon, .symbol("app"))
        XCTAssertEqual(spot(.image("/icons/a.png")).attachmentIcon, .image("/icons/a.png"))
    }
}
