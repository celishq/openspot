import XCTest
@testable import OpenspotCore

final class ContentTypeTests: XCTestCase {
    private func type(of files: [String], folders: Set<String> = []) -> AttachmentValue.ContentType {
        AttachmentValue(files: FileKinds(files, kinds: Dictionary(uniqueKeysWithValues: files.map { ($0, folders.contains($0) ? .folder : .file) }))).type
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
        XCTAssertEqual(AttachmentValue(url: "https://a.com").type, .link)
        XCTAssertEqual(AttachmentValue(text: "two words").type, .text)
        XCTAssertEqual(AttachmentValue(text: "#ff8800").type, .color)
        XCTAssertEqual(AttachmentValue(text: "rgb(1, 2, 3)").type, .color)
    }

    func testADeclaredTypeWinsOnlyWhenItFitsTheValue() {
        XCTAssertEqual(AttachmentValue(.text("#ff8800"), type: .text).type, .text)
        XCTAssertEqual(AttachmentValue(.text("words"), type: .image).type, .text)
    }

    func testAFileOfAWiderTypeCountsAsAFileAndNothingElseDoes() {
        XCTAssertTrue(AttachmentValue.ContentType.image.counts(as: .file))
        XCTAssertTrue(AttachmentValue.ContentType.spot.counts(as: .file))
        XCTAssertFalse(AttachmentValue.ContentType.file.counts(as: .image))
        XCTAssertFalse(AttachmentValue.ContentType.link.counts(as: .text))
        XCTAssertFalse(AttachmentValue.ContentType.color.counts(as: .text))
    }
}
