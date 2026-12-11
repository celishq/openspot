import XCTest
@testable import OpenspotCore

final class ScreenCaptureTests: XCTestCase {
    private func shot(_ words: String) -> ScreenCapture? {
        ScreenCapture(words: words.split(separator: " ").map(String.init), records: false)
    }

    private func recording(_ words: String) -> ScreenCapture? {
        ScreenCapture(words: words.split(separator: " ").map(String.init), records: true)
    }

    func testNoWordsLetThePersonPickAnySource() {
        XCTAssertEqual(shot(""), ScreenCapture(source: .any))
    }

    func testASourceWithNoValueLetsThePersonPickOneOfItsKind() {
        XCTAssertEqual(shot("display")?.source, .display(nil))
        XCTAssertEqual(shot("window")?.source, .window(nil))
        XCTAssertEqual(shot("area")?.source, .area(nil))
    }

    func testASourceWithAValueIsFixed() {
        XCTAssertEqual(shot("display:2")?.source, .display(2))
        XCTAssertEqual(shot("window:front")?.source, .window(.front))
        XCTAssertEqual(shot("window:4012")?.source, .window(.id(4012)))
        XCTAssertEqual(shot("area:0,0,1/2,1")?.source, .area(WindowMove(words: ["0 0 1/2 1"])))
        XCTAssertEqual(shot("area:10,20,300,200")?.source, .area(WindowMove(words: ["10 20 300 200"])))
    }

    func testABadSourceIsRefusedAndNotTakenForAFile() {
        XCTAssertNil(shot("window:top"))
        XCTAssertNil(shot("display:main"))
        XCTAssertNil(shot("area:0,0,1"))
        XCTAssertNil(shot("area:0,0,0,1"))
        XCTAssertNil(shot("area:"))
        XCTAssertNil(shot("display window"))
    }

    func testAShotTakesTheCursorAndAFileInAnyOrder() {
        XCTAssertEqual(shot("window:front --cursor a.png"), ScreenCapture(source: .window(.front), cursor: true, file: "a.png"))
        XCTAssertEqual(shot("a.png display"), ScreenCapture(source: .display(nil), file: "a.png"))
        XCTAssertNil(shot("a.png b.png"))
        XCTAssertNil(shot("--cursor --cursor"))
        XCTAssertNil(shot("--sound"))
    }

    func testAShotTakesNoInputAndNoEvents() {
        XCTAssertNil(shot("mic"))
        XCTAssertNil(shot("system"))
        XCTAssertNil(shot("camera"))
        XCTAssertNil(shot("--events e.jsonl"))
    }

    func testARecordingTakesInputsEventsAndAFile() {
        XCTAssertEqual(
            recording("display:1 mic system camera:0x1420000:05ac --events e.jsonl --cursor talk.mp4"),
            ScreenCapture(source: .display(1), inputs: [.mic(nil), .system, .camera("0x1420000:05ac")], cursor: true, events: "e.jsonl", file: "talk.mp4")
        )
        XCTAssertEqual(recording("mic:BuiltInMicrophoneDevice")?.inputs, [.mic("BuiltInMicrophoneDevice")])
        XCTAssertEqual(recording("camera")?.inputs, [.camera(nil)])
    }

    func testARecordingRefusesTwoInputsOfOneKindAndAnEmptyValue() {
        XCTAssertNil(recording("mic mic:a"))
        XCTAssertNil(recording("system system"))
        XCTAssertNil(recording("camera camera"))
        XCTAssertNil(recording("mic:"))
        XCTAssertNil(recording("camera:"))
        XCTAssertNil(recording("system:loud"))
        XCTAssertNil(recording("--events"))
        XCTAssertNil(recording("--events a.jsonl --events b.jsonl"))
    }

    func testARecordingTakesADashAsItsFileToStreamToStdout() {
        XCTAssertEqual(recording("area mic -"), ScreenCapture(source: .area(nil), inputs: [.mic(nil)], file: "-"))
        XCTAssertNil(recording("- -"))
    }

    func testAShotTakesAFormatAndADashForStdout() {
        XCTAssertEqual(shot("area - --format jpg"), ScreenCapture(source: .area(nil), file: "-", format: .jpeg))
        XCTAssertEqual(shot("--format heic a.heic")?.format, .heic)
        XCTAssertEqual(shot("-")?.isToStdout, true)
        XCTAssertNil(shot("--format gif -"))
        XCTAssertNil(shot("--format"))
        XCTAssertNil(shot("--format png --format jpg -"))
        XCTAssertNil(recording("--format png a.mp4"))
    }

    func testTheFormatOfAShotComesFromItsFileOrItsFlagAndTheyMustAgree() throws {
        XCTAssertEqual(try shot("-")?.pictureFormat(), .png)
        XCTAssertEqual(try shot("--format jpg -")?.pictureFormat(), .jpeg)
        XCTAssertEqual(try shot("a.HEIC")?.pictureFormat(), .heic)
        XCTAssertEqual(try shot("--format jpg a.jpeg")?.pictureFormat(), .jpeg)
        XCTAssertEqual(try shot("--format heic")?.pictureFormat(), .heic)
        XCTAssertThrowsError(try shot("--format jpg a.png")?.pictureFormat()) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "Openspot cannot write a .jpg picture as a.png. Name a .jpg file, or leave out --format.")
        }
    }

    func testPictureBytesTellTheirFormat() {
        XCTAssertEqual(PictureFormat(bytes: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0])), .png)
        XCTAssertEqual(PictureFormat(bytes: Data([0xFF, 0xD8, 0xFF, 0xE0])), .jpeg)
        XCTAssertEqual(PictureFormat(bytes: Data([0, 0, 0, 0x18]) + Data("ftypheic".utf8)), .heic)
        XCTAssertEqual(PictureFormat(bytes: Data("II*".utf8) + Data([0])), .tiff)
        XCTAssertEqual(PictureFormat(bytes: Data("MM".utf8) + Data([0, 42])), .tiff)
        XCTAssertNil(PictureFormat(bytes: Data("hello".utf8)))
        XCTAssertNil(PictureFormat(bytes: Data()))
    }
}
