import XCTest
@testable import OpenspotCore

final class ToastNoteTests: XCTestCase {
    func testTheFlagsGiveTheIdTheWordsAndAction() throws {
        let note = try ToastNote(.init(words: "Uploading", id: "upload", action: "again"))

        XCTAssertEqual(note.id, "upload")
        XCTAssertEqual(note.words, "Uploading")
        XCTAssertEqual(note.action, "again")
    }

    func testWordsAloneLeaveWithNoIdAndNoAction() {
        let note = ToastNote(words: "Saved")

        XCTAssertNil(note.id)
        XCTAssertEqual(note.words, "Saved")
        XCTAssertNil(note.action)
    }

    func testAHeadWithNothingToShowIsAFault() {
        XCTAssertThrowsError(try ToastNote(.init(id: "upload", frame: "frame=\nclass=flex-row\n")))
    }

    func testAnUnknownKeyOfTheHeadIsAFault() {
        XCTAssertThrowsError(try ToastNote(.init(frame: "frame=\ntitle=Up\nlinger=5\n")))
        XCTAssertThrowsError(try ToastNote(.init(frame: "frame=\ntitle=Up\naction=again\n")))
    }

    func testAnAnswerOtherThanAFrameIsAFault() {
        XCTAssertThrowsError(try ToastNote(.init(frame: "out=\ntitle=Up\n")))
    }

    func testTheBlocksAfterTheHeadAreTheTreeItDraws() throws {
        let note = try ToastNote(.init(frame: "frame=\nclass=flex-row gap-2\n\nnumber=done\nvalue=40\nmax=100\nvariant=ring\n\ntext=words\nvalue=Uploading\n"))

        guard case .view(let tree) = note.face else { return XCTFail("a notification with blocks draws a view") }
        XCTAssertEqual(tree.children, ["done", "words"])
        XCTAssertEqual(tree.faults, [])
        XCTAssertEqual(tree.style.arrangement, .row)
    }

    func testANotificationWithWordsAloneHasNoTree() throws {
        XCTAssertEqual(ToastNote(words: "Saved").face, .message(ToastLines("Saved", detail: nil), icon: nil))
        XCTAssertEqual(try ToastNote(.init(frame: "frame=\ntitle=Up\n")).face, .message(ToastLines("Up", detail: nil), icon: nil))
    }

    func testABlockOfAKindOpenspotLacksIsAFault() {
        XCTAssertThrowsError(try ToastNote(.init(frame: "frame=\n\nweek=w\ntitle=This week\n")))
    }

    func testABlockOfAViewOfTheSpotDraws() throws {
        let note = try ToastNote(.init(frame: "frame=\n\nweek=w\nvalue=3\n", kinds: BlockKind.kinds(views: ["week": "week.swift"])))

        guard case .view(let tree) = note.face else { return XCTFail("a notification with a view of its spot draws it") }
        XCTAssertEqual(tree.node("w")?.kind.name, "week")
    }

    func testTheHeadBlockGivesTheDetailAndTheIcon() throws {
        let note = try ToastNote(.init(frame: "frame=\ntitle=Uploaded\ndetail=3 files\nicon=tray\n"))

        XCTAssertEqual(note.face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .symbol("tray")))
    }

    func testTheFlagsGiveTheDetailAndTheIcon() throws {
        let note = try ToastNote(.init(words: "Uploaded", detail: "3 files", icon: "📦"))

        XCTAssertEqual(note.face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .glyph("📦")))
    }

    func testAFlagWinsOverAKeyOfTheHead() throws {
        let note = try ToastNote(.init(icon: "tray", frame: "frame=\ntitle=Uploaded\nicon=star\n"))

        XCTAssertEqual(note.face, .message(ToastLines("Uploaded", detail: nil), icon: .symbol("tray")))
    }

    func testTheFirstSentenceIsTheTitleAndTheRestTheDetail() {
        let lines = ToastNote(words: "Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility.").lines

        XCTAssertEqual(lines.title, "Copied, but Openspot cannot paste.")
        XCTAssertEqual(lines.detail, "Press `⌘V`, or allow Openspot in Accessibility.")
    }

    func testASentenceInsideAKeyStaysInTheTitle() {
        XCTAssertEqual(ToastNote(words: "Saved `a. b.txt` to Downloads.").lines, ToastLines("Saved `a. b.txt` to Downloads.", detail: ""))
    }

    func testAGivenDetailKeepsTheWordsWholeAsTheTitle() throws {
        let lines = try ToastNote(.init(frame: "frame=\ntitle=Uploaded. All of them\ndetail=3 files\n")).lines

        XCTAssertEqual(lines.title, "Uploaded. All of them")
        XCTAssertEqual(lines.detail, "3 files")
    }

    func testAToastClassTakesTheToastPlace() throws {
        let note = try ToastNote(.init(frame: "frame=\n\ntext=a\nvalue=A\nclass=hidden notification:flex\n"))

        guard case .view(let tree) = note.face else { return XCTFail("a notification with blocks draws a view") }
        let node = try XCTUnwrap(tree.node("a"))
        XCTAssertEqual(node.style.resolved(for: [.notification]).isHidden, false)
    }
}
