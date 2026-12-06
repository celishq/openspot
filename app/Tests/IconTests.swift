import XCTest
@testable import OpenspotCore

final class IconTests: XCTestCase {
    func testTheValueSaysWhatThePictureIs() {
        XCTAssertEqual(Icon(text: "wifi"), .symbol("wifi"))
        XCTAssertEqual(Icon(text: "arrow.up.circle.fill"), .symbol("arrow.up.circle.fill"))
        XCTAssertEqual(Icon(text: "/Applications/Safari.app"), .file("/Applications/Safari.app"))
        XCTAssertEqual(Icon(text: "~/Notes"), .file("~/Notes"))
        XCTAssertEqual(Icon(text: "/tmp/photo.JPG"), .image("/tmp/photo.JPG"))
        XCTAssertEqual(Icon(text: "cups.png"), .image("cups.png"))
        XCTAssertEqual(Icon(text: "https://avatars.example.com/u/1?s=64"), .image("https://avatars.example.com/u/1?s=64"))
        XCTAssertEqual(Icon(text: "😀"), .glyph("😀"))
        XCTAssertEqual(Icon(text: "→"), .glyph("→"))
        XCTAssertEqual(Icon(text: "A"), .glyph("A"))
        XCTAssertNil(Icon(text: ""))
        XCTAssertNil(Icon(text: nil))
    }

    func testARowAndAComponentTakeTheirPictureFromIcon() throws {
        let outputCheck = FrameCheck(text: "frame=\nclass=gap-inner\n\npicture=p\nvalue=/tmp/a.png\n\nbox=list\nrole=list\n\nitem=a\nparent=list\nicon=/Applications/Safari.app\n\nitem=b\nparent=list\nicon=😀\n")
        let output = outputCheck.output

        XCTAssertEqual(output.items.map(\.iconFile), ["/Applications/Safari.app", nil])
        XCTAssertEqual(output.items.map(\.glyph), [nil, "😀"])
        XCTAssertEqual(output.parts.first?.control, .image("/tmp/a.png"))
        XCTAssertEqual(outputCheck.partFaults, [])
    }
}
