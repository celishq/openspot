import XCTest
@testable import OpenspotCore

final class ContentTypeTests: XCTestCase {
    private func type(of files: [String], folders: Set<String> = []) -> Thing.ContentType {
        Thing(files: FileKinds(files, kinds: Dictionary(uniqueKeysWithValues: files.map { ($0, folders.contains($0) ? .folder : .file) }))).type
    }

    func testAFileIsTypedByWhatItHolds() {
        XCTAssertEqual(type(of: ["/a/Shot.PNG"]), .image)
        XCTAssertEqual(type(of: ["/a/clip.mov"]), .video)
        XCTAssertEqual(type(of: ["/a/song.mp3"]), .audio)
        XCTAssertEqual(type(of: ["/a/notes.pdf"]), .file)
        XCTAssertEqual(type(of: ["/a/Projects"], folders: ["/a/Projects"]), .folder)
        XCTAssertEqual(type(of: ["/a/caffeinate.spot"], folders: ["/a/caffeinate.spot"]), .spot)
    }

    func testFilesOfOneTypeKeepItAndMixedFilesAreFiles() {
        XCTAssertEqual(type(of: ["/a/1.png", "/a/2.jpg"]), .image)
        XCTAssertEqual(type(of: ["/a/1.png", "/a/2.pdf"]), .file)
    }

    func testALinkATextAndAColourAreTypedApart() {
        XCTAssertEqual(Thing(url: "https://a.com").type, .link)
        XCTAssertEqual(Thing(text: "two words").type, .text)
        XCTAssertEqual(Thing(text: "#ff8800").type, .color)
        XCTAssertEqual(Thing(text: "rgb(1, 2, 3)").type, .color)
    }

    func testADeclaredTypeWinsOnlyWhenItFitsTheValue() {
        XCTAssertEqual(Thing(.text("#ff8800"), type: .text).type, .text)
        XCTAssertEqual(Thing(.text("words"), type: .image).type, .text)
    }

    func testAFileOfAWiderTypeCountsAsAFileAndNothingElseDoes() {
        XCTAssertTrue(Thing.ContentType.image.counts(as: .file))
        XCTAssertTrue(Thing.ContentType.spot.counts(as: .file))
        XCTAssertFalse(Thing.ContentType.file.counts(as: .image))
        XCTAssertFalse(Thing.ContentType.link.counts(as: .text))
        XCTAssertFalse(Thing.ContentType.color.counts(as: .text))
    }
}
