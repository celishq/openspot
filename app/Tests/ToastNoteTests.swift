import XCTest
@testable import OpenspotCore

final class ToastNoteTests: XCTestCase {
    func testTheHeadBlockGivesTheIdTheWordsAndAction() throws {
        let note = try ToastNote(.init(view: "toast=upload\ntitle=Uploading\naction=again\n"))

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
        XCTAssertThrowsError(try ToastNote(.init(view: "toast=upload\naction=again\n")))
    }

    func testAnUnknownKeyOfTheHeadIsAFault() {
        XCTAssertThrowsError(try ToastNote(.init(view: "toast=upload\ntitle=Up\nlinger=5\n")))
    }

    func testTheBlocksAfterTheHeadAreTheTreeItDraws() throws {
        let note = try ToastNote(.init(view: "toast=upload\nclass=flex-row gap-2\n\nnumber=done\nvalue=40\nmax=100\nvariant=ring\n\ntext=words\ntitle=Uploading\n"))

        guard case .view(let tree) = note.face else { return XCTFail("a toast with blocks draws a view") }
        XCTAssertEqual(tree.children, ["done", "words"])
        XCTAssertEqual(tree.faults, [])
        XCTAssertEqual(tree.style.arrangement, .row)
    }

    func testAToastWithWordsAloneHasNoTree() throws {
        XCTAssertEqual(ToastNote(words: "Saved").face, .message(ToastLines("Saved", detail: nil), icon: nil))
        XCTAssertEqual(try ToastNote(.init(view: "toast=up\ntitle=Up\n")).face, .message(ToastLines("Up", detail: nil), icon: nil))
    }

    func testABlockOfAKindOpenspotLacksIsAFault() {
        XCTAssertThrowsError(try ToastNote(.init(view: "toast=up\n\nweek=w\ntitle=This week\n")))
    }

    func testTheHeadBlockGivesTheDetailAndTheIcon() throws {
        let note = try ToastNote(.init(view: "toast=upload\ntitle=Uploaded\ndetail=3 files\nicon=tray\n"))

        XCTAssertEqual(note.face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .symbol("tray")))
    }

    func testTheFlagsGiveTheDetailAndTheIcon() throws {
        let note = try ToastNote(.init(words: "Uploaded", detail: "3 files", icon: "📦"))

        XCTAssertEqual(note.face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .glyph("📦")))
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
        let lines = try ToastNote(.init(view: "toast=up\ntitle=Uploaded. All of them\ndetail=3 files\n")).lines

        XCTAssertEqual(lines.title, "Uploaded. All of them")
        XCTAssertEqual(lines.detail, "3 files")
    }

    func testAToastClassTakesTheToastPlace() throws {
        let note = try ToastNote(.init(view: "toast=up\n\ntext=a\ntitle=A\nclass=hidden toast:flex\n"))

        guard case .view(let tree) = note.face else { return XCTFail("a toast with blocks draws a view") }
        let node = try XCTUnwrap(tree.node("a"))
        XCTAssertEqual(node.style.resolved(for: [.toast]).isHidden, false)
    }
}
