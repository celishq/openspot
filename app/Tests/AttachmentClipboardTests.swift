import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentClipboardTests: AttachmentCase {
    private let tab = ActionKey(name: "tab")
    private let board = FakeClipboard()

    override func setUp() async throws {
        try await super.setUp()
        model.runs.api = CommandAPI(mac: Mac(clipboard: board), places: model.files, app: ModelApp(model: model), runs: model.runs)
        serve()
    }

    private func openCopy(uses: String = "attachment = '', clipboard = ''") async throws {
        try script("copy", toml: "title = 'copy'\nuses = { \(uses) }\n\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) \(cli) attachment add clipboard 2>> '\(path("errors"))'; echo $? >> '\(path("done"))' ;;
        esac
        """)
        await open()
        try await wait("the end of the source") { self.log("done").count == 1 }
    }

    private func reopen() async throws {
        model.panelWillHide()
        model.panelDidHide()
        await open()
        try await wait("the end of the source") { self.log("done").count == 2 }
    }

    private func give() async throws {
        try await wait("the value of the copy") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))
        pressReturn()
    }

    func testALongCopyIsHeldInPartAndHandedOnWhole() async throws {
        let long = String(repeating: "a", count: Clipboard.heldLength * 2)
        board.copy(long)
        try taker(takes: "'text'")

        try await openCopy()
        try await wait("the value of the copy") { self.chips.first?.value != nil }
        let held = try XCTUnwrap(chips.first?.value?.texts.first)
        try await give()

        try await wait("the hand-off") { self.log("keep-drops").count == 2 }
        XCTAssertEqual(held.count, Clipboard.heldLength)
        XCTAssertEqual(log("keep-drops").first?.count, "input.text=".count + long.count)
        XCTAssertEqual(log("keep-drops").last, "input.openspot.title=Copied text")
    }

    func testTheCopyBeforeTheNewestShowsAsASecondCardWithItsOwnMenu() async throws {
        try taker(takes: "'text'")
        model.runs.listen(to: board)
        _ = try model.runs.timeline.add(Timeline.Draft(kind: .text, values: ["the older words"], title: "Older"), of: "copy", at: Date().addingTimeInterval(-30))
        board.copy("the newest words")

        try await openCopy(uses: "attachment = '', clipboard = '', timeline = ''")
        try await wait("both cards") { self.chips.count == 2 && self.chips.allSatisfy { $0.value != nil } }

        XCTAssertEqual(chips.map(\.source), ["copy", "copy#previous"])
        XCTAssertEqual(chips.map(\.spot), ["copy", "copy"])
        XCTAssertEqual(chips.map { $0.value?.texts ?? [] }, [["the newest words"], ["the older words"]])
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(model.attachments.selected, "copy#previous")
        XCTAssertEqual(model.menu?.head?.label, "the older words")
        pressReturn()
        try await wait("the hand-off of the older copy") { self.log("keep-drops").first == "input.text=the older words" }
    }

    func testNoSecondCardShowsWhenTheTimelineHoldsOnlyTheNewestCopy() async throws {
        try taker(takes: "'text'")
        model.runs.listen(to: board)
        board.copy("the newest words")

        try await openCopy(uses: "attachment = '', clipboard = '', timeline = ''")
        try await wait("the card") { self.chips.first?.value != nil }

        XCTAssertEqual(chips.map(\.source), ["copy"])
    }

    func testAShortCopyIsHeldWholeAndALinkAsALink() async throws {
        board.copy("https://example.com/a")
        try taker(takes: "'url'")

        try await openCopy()

        try await wait("the value of the copy") { self.chips.first?.value != nil }
        XCTAssertEqual(chips.first?.value, Thing(url: "https://example.com/a"))
    }

    func testCopiedFilesGiveAFileChip() async throws {
        let movie = path("a.mov")
        FileManager.default.createFile(atPath: movie, contents: Data())
        board.copy(files: [URL(fileURLWithPath: movie)])
        try taker(takes: "'mov'")

        try await openCopy()
        try await give()

        try await wait("the drop") { self.log("keep-drops").count == 1 }
        XCTAssertEqual(log("keep-drops"), ["input.file=\(movie)"])
    }

    func testACopiedImageIsWrittenToAFileOnlyWhenItIsHandedOn() async throws {
        board.copy(image: Data("png bytes".utf8), kind: "png")
        try taker(takes: "'png'")

        try await openCopy()
        try await wait("the value of the copy") { self.chips.first?.value != nil }
        let file = try XCTUnwrap(chips.first?.value?.texts.first)
        let writtenAtOpen = FileManager.default.fileExists(atPath: file)
        try await give()

        try await wait("the drop") { self.log("keep-drops").count == 2 }
        XCTAssertFalse(writtenAtOpen)
        XCTAssertEqual(log("keep-drops"), ["input.file=\(file)", "input.openspot.title=Copied image"])
        XCTAssertEqual(FileManager.default.contents(atPath: file), Data("png bytes".utf8))
    }

    func testAConcealedCopyGivesNoChip() async throws {
        board.copy(concealed: "secret")
        try taker(takes: "'text'")

        try await openCopy()

        XCTAssertEqual(chips, [])
    }

    func testALongCopyThatChangedBeforeTheHandOffIsNotHandedOnAndSaysSo() async throws {
        board.copy(String(repeating: "a", count: Clipboard.heldLength + 1))
        try taker(takes: "'text'")

        try await openCopy()
        board.copy("newer")
        try await give()

        try await wait("the chip that says so") { self.chips.first?.state == .failed(Failure(Clipboard.changed, fix: .settings(.spotOf("copy")))) }
        XCTAssertEqual(log("keep-drops"), [])
        XCTAssertTrue(model.attachments.isOn)
    }

    func testAnOpenWithTheSameCopyReadsItsTextNoMore() async throws {
        board.copy(String(repeating: "a", count: Clipboard.heldLength + 1))
        try taker(takes: "'text'")

        try await openCopy()
        try await reopen()

        try await wait("the value of the copy") { self.chips.first?.value != nil }
        XCTAssertEqual(board.textReads, 1)
    }

    func testASourceWithoutClipboardInUsesGetsNoChipAndANote() async throws {
        board.copy("words")
        try taker(takes: "'text'")

        try await openCopy(uses: "attachment = ''")

        XCTAssertEqual(chips, [])
        XCTAssertEqual(log("done"), ["1"])
        XCTAssertTrue(log("errors").first?.contains("needs `clipboard` in the `uses`") == true, "\(log("errors"))")
    }
}
