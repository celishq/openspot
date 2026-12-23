import XCTest
@testable import OpenspotCore

final class ToastNoteTests: XCTestCase {
    func testTheFlagsGiveTheIdTheWordsAndAction() throws {
        let note = try ToastNote(.init(notice: .init(title: "Uploading", id: "upload"), action: "again"))

        XCTAssertEqual(note.id, "upload")
        XCTAssertEqual(note.words, "Uploading")
        XCTAssertEqual(note.action, "again")

        let alone = ToastNote(words: "Saved")
        XCTAssertNil(alone.id)
        XCTAssertEqual(alone.words, "Saved")
        XCTAssertNil(alone.action)
    }

    func testAnItemNeedsAnAction() throws {
        XCTAssertEqual(try ToastNote(.init(notice: .init(title: "482 913"), action: "copy", item: "m1")).item, "m1")
        XCTAssertThrowsError(try ToastNote(.init(notice: .init(title: "482 913"), item: "m1")))
    }

    func testAHeadWithNothingToShowAnUnknownKeyAnAnswerOtherThanAFrameOrABlockOfAKindOpenspotLacksIsAFault() {
        for frame in ["frame=\nclass=flex-row\n", "frame=\ntitle=Up\nlinger=5\n", "frame=\ntitle=Up\naction=again\n", "out=\ntitle=Up\n", "frame=\n\nweek=w\ntitle=This week\n"] {
            XCTAssertThrowsError(try ToastNote(.init(notice: .init(view: frame, id: "upload"))), frame)
        }
    }

    func testTheBlocksAfterTheHeadAreTheTreeItDraws() throws {
        let note = try ToastNote(.init(notice: .init(view: "frame=\nclass=flex-row gap-2\n\nnumber=done\nvalue=40\nmax=100\nvariant=ring\n\ntext=words\nvalue=Uploading\n")))

        guard case .view(let tree) = note.face else { return XCTFail("a notification with blocks draws a view") }
        XCTAssertEqual(tree.children, ["done", "words"])
        XCTAssertEqual(tree.faults, [])
        XCTAssertEqual(tree.style.arrangement, .row)
    }

    func testANotificationWithWordsAloneHasNoTree() throws {
        XCTAssertEqual(ToastNote(words: "Saved").face, .message(ToastLines("Saved", detail: nil), icon: nil))
        XCTAssertEqual(try ToastNote(.init(notice: .init(view: "frame=\ntitle=Up\n"))).face, .message(ToastLines("Up", detail: nil), icon: nil))
    }

    func testABlockOfAViewOfTheSpotDraws() throws {
        let note = try ToastNote(.init(notice: .init(view: "frame=\n\nweek=w\nvalue=3\n"), kinds: BlockKind.kinds(views: ["week": "week.swift"])))

        guard case .view(let tree) = note.face else { return XCTFail("a notification with a view of its spot draws it") }
        XCTAssertEqual(tree.node("w")?.kind.name, "week")
    }

    func testTheHeadBlockOrTheFlagsGiveTheDetailAndTheIconAndAFlagWins() throws {
        XCTAssertEqual(try ToastNote(.init(notice: .init(view: "frame=\ntitle=Uploaded\ndetail=3 files\nicon=tray\n"))).face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .symbol("tray")))
        XCTAssertEqual(try ToastNote(.init(notice: .init(title: "Uploaded", detail: "3 files", icon: "📦"))).face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .glyph("📦")))
        XCTAssertEqual(try ToastNote(.init(notice: .init(icon: "tray", view: "frame=\ntitle=Uploaded\nicon=star\n"))).face, .message(ToastLines("Uploaded", detail: nil), icon: .symbol("tray")))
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
        let lines = try ToastNote(.init(notice: .init(view: "frame=\ntitle=Uploaded. All of them\ndetail=3 files\n"))).lines

        XCTAssertEqual(lines.title, "Uploaded. All of them")
        XCTAssertEqual(lines.detail, "3 files")
    }

    func testAToastClassTakesTheToastPlace() throws {
        let note = try ToastNote(.init(notice: .init(view: "frame=\n\ntext=a\nvalue=A\nclass=hidden notification:flex\n")))

        guard case .view(let tree) = note.face else { return XCTFail("a notification with blocks draws a view") }
        let node = try XCTUnwrap(tree.node("a"))
        XCTAssertEqual(node.style.resolved(for: [.notification]).isHidden, false)
    }
}
