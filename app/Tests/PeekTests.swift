import XCTest
@testable import OpenspotCore

@MainActor
final class PeekTests: PanelCase {
    private let peekKey = ActionKey(name: "p", isCommand: true)

    private func openHistory(_ rows: String) async throws {
        try script("history", toml: "title = 'History'\n\n\(TestSpot.sheet)", rows)
        await model.reload()
        model.press("history")
        try await wait("the open list") { self.model.openSheet?.list.shown.isEmpty == false }
    }

    func testCommandPOnARowShowsItsPeekBesideTheSheetAndFollowsTheSelection() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=two\\\\nlines\\n\\nitem=b\\ntitle=Page\\nurl=https://a.com/x\\n'")

        XCTAssertTrue(model.handleKey(peekKey))

        let sheet = try XCTUnwrap(model.openSheet?.sheetRect)
        let rect = CGRect(x: sheet.maxX + SpotTokens.peekGap, y: sheet.minY, width: SpotTokens.peekWidth, height: min(SpotTokens.peekHeight, sheet.height))
        XCTAssertEqual(model.peekPane.peek?.look, .text("two\nlines"))
        XCTAssertEqual(model.peekPane.rect, rect)
        XCTAssertEqual(host.reaches, [rect])
        XCTAssertTrue(model.hint.text.contains("⌘P Close Peek"), model.hint.text)
        try await wait("the peek grown out of the sheet") { self.model.peekPane.isOpen }

        _ = model.handleSearchKey(ActionKey(name: "down"))

        XCTAssertEqual(model.peekPane.peek?.look, .link("https://a.com/x", host: "a.com"))
        XCTAssertEqual(host.reaches, [rect])
    }

    func testALongTextScrollsInThePeekByTheWheelAndThePageKeysWithinItsHeight() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=long\\n\\nitem=b\\ntitle=Short\\ntext=a\\n'")
        host.peekHeights = ["long": 1_000, "a": 40]
        XCTAssertTrue(model.handleKey(peekKey))
        let sheet = try XCTUnwrap(model.openSheet?.sheetRect)
        let height = min(SpotTokens.peekHeight, sheet.height)

        model.scrollPeek(by: 50)
        let wheeled = model.peekPane.scroll
        model.scrollPeek(by: -100)
        let top = model.peekPane.scroll
        XCTAssertTrue(model.handleKey(ActionKey(name: "pagedown")))
        let paged = model.peekPane.scroll
        model.scrollPeek(by: 5_000)
        let foot = model.peekPane.scroll
        _ = model.handleSearchKey(ActionKey(name: "down"))

        XCTAssertEqual(model.peekPane.rect?.height, height)
        XCTAssertEqual([wheeled, top, paged, foot], [50, 0, height - SpotTokens.peekTextFrame, 1_000 - height])
        XCTAssertEqual(model.peekPane.scroll, 0)
    }

    func testAScrollOfThePeekTellsNoReaderOfItsPlaceAndItsGrowTellsNoReaderOfItsOpening() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=long\\n'")
        host.peekHeights = ["long": 1_000]
        host.heldEnds = []
        XCTAssertTrue(model.handleKey(peekKey))
        try await wait("the opening peek") { self.model.peekPane.isOpen }
        nonisolated(unsafe) var told = false
        withObservationTracking { _ = (model.peekPane.rect, model.peekPane.source, model.peekPane.isOpen) } onChange: { told = true }

        model.scrollPeek(by: 50)
        host.heldEnds?.forEach { $0() }

        XCTAssertEqual(model.peekPane.scroll, 50)
        XCTAssertTrue(model.peekPane.isGrown)
        XCTAssertFalse(told)
    }

    func testCommandPAgainClosesThePeek() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        _ = model.handleKey(peekKey)

        try await wait("the grown peek") { self.model.peekPane.isGrown }
        host.heldEnds = []

        XCTAssertTrue(model.handleKey(peekKey))

        XCTAssertFalse(model.peekPane.isOpen)
        XCTAssertEqual(model.peekPane.peek?.look, .text("words"))
        XCTAssertEqual(model.openSheetID, "history")
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.peekPane.peek)
        XCTAssertNil(model.peekPane.rect)
    }

    func testAFileRowPeeksAsAPictureOrAFile() async throws {
        try await openHistory("printf 'item=a\\ntitle=Shot\\nfile=/tmp/shot.png\\n\\nitem=b\\ntitle=Doc\\nfile=/tmp/doc.pdf\\n'")

        _ = model.handleKey(peekKey)
        XCTAssertEqual(model.peekPane.peek?.look, .picture("/tmp/shot.png"))

        _ = model.handleSearchKey(ActionKey(name: "down"))
        XCTAssertEqual(model.peekPane.peek?.look, .file("/tmp/doc.pdf"))
    }

    func testTheShownHintSaysClosePeekOnceThePeekOpens() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        model.followHint()

        _ = model.handleKey(peekKey)

        try await wait("the hint of the open peek") { self.model.sheetHint.groups.contains { $0.words == "Close Peek" } }
    }

    func testAPressThatMovesTheSelectionPlacesThePeekOnce() async throws {
        try await openHistory("printf 'item=a\\ntitle=Alpha\\ntext=one\\n\\nitem=b\\ntitle=Beta\\ntext=two\\n'")
        model.followHint()
        _ = model.handleKey(peekKey)
        let takes = model.peekTakes

        _ = model.handleSearchKey(ActionKey(name: "down"))

        XCTAssertEqual(model.peekPane.peek?.look, .text("two"))
        XCTAssertEqual(model.peekTakes - takes, 1)
    }

    func testAPressThatClosesThePeekWritesItsHintInATransactionOfThePress() async throws {
        try await openHistory("printf 'item=a\\ntitle=Alpha\\ntext=one\\n\\nitem=b\\ntitle=Beta\\n'")
        model.followHint()
        _ = model.handleKey(peekKey)
        try await wait("the grown peek") { self.model.peekPane.isGrown }
        let joined = host.joinedHints.count
        let motions = host.motions.count

        _ = model.handleSearchKey(ActionKey(name: "down"))

        XCTAssertFalse(model.peekPane.isOpen)
        XCTAssertFalse(model.sheetHint.groups.contains { $0.words == "Close Peek" })
        XCTAssertEqual(host.joinedHints.count - joined, 1)
        XCTAssertEqual(host.motions.count - motions, 1)
    }

    func testWithNoRoomOnTheRightThePeekGrowsOnTheLeft() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        host.roomRight = false

        _ = model.handleKey(peekKey)

        let sheet = try XCTUnwrap(model.openSheet?.sheetRect)
        XCTAssertEqual(model.peekPane.rect?.maxX, sheet.minX - SpotTokens.peekGap)
        XCTAssertEqual(model.peekPane.source?.minX, sheet.minX)
    }

    func testEscapeClosesThePeekFirstAndThenTheSheet() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        _ = model.handleKey(peekKey)

        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))

        XCTAssertFalse(model.peekPane.isOpen)
        XCTAssertEqual(model.openSheetID, "history")
        try await wait("the panel back to its own size") { self.model.peekPane.rect == nil && self.host.reaches.last == .some(nil) }
    }

    func testARowWithNothingToShowHasNoPeekAndCommandPGoesOn() async throws {
        try await openHistory("printf 'item=a\\ntitle=Plain\\n'")

        XCTAssertFalse(model.handleKey(peekKey))
        XCTAssertNil(model.peekPane.peek)
        XCTAssertFalse(model.hint.text.contains("Peek"), model.hint.text)
    }

    func testHidingThePanelClosesThePeek() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        _ = model.handleKey(peekKey)

        model.panelWillHide()

        XCTAssertNil(model.peekPane.peek)
        try await wait("the panel back to its own size") { self.model.peekPane.rect == nil && self.host.reaches.last == .some(nil) }
    }

    func testClosingTheSheetClosesThePeek() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        _ = model.handleKey(peekKey)

        _ = model.handleKey(ActionKey(name: "escape"))
        _ = model.handleKey(ActionKey(name: "escape"))

        XCTAssertNil(model.openSheetID)
        try await wait("the peek gone with the sheet") { self.model.peekPane.peek == nil }
    }

    func testTypingInTheFieldKeepsThePeekOnTheNewSelection() async throws {
        try await openHistory("printf 'item=a\\ntitle=Alpha\\ntext=one\\n\\nitem=b\\ntitle=Beta\\ntext=two\\n'")
        _ = model.handleKey(peekKey)

        model.search("Beta")

        try await wait("the peek of the only row left") { self.model.peekPane.peek?.look == .text("two") }
    }

    func testTheActionsMenuOfAPeekableRowOffersPeek() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n\\nitem=b\\ntitle=Plain\\n'")
        let note = try XCTUnwrap(model.target)

        XCTAssertEqual(model.actionMenu(on: note)?.rows.contains { $0.title == "Peek" }, true)

        _ = model.handleSearchKey(ActionKey(name: "down"))
        let plain = try XCTUnwrap(model.target)
        XCTAssertNotEqual(model.actionMenu(on: plain)?.rows.contains { $0.title == "Peek" }, true)
    }

    func testThePeekRowOfTheActionsMenuOpensThePeekAsTheKeyDoes() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        let note = try XCTUnwrap(model.target)

        model.run(.peek, on: note)

        XCTAssertEqual(model.peekPane.peek?.look, .text("words"))
    }

    func testThePeekReadsAheadThePicturesOfTheSelectedRowAndTheRowsBesideIt() async throws {
        try await openHistory("printf 'item=a\\ntitle=A\\nfile=/tmp/a.png\\n\\nitem=b\\ntitle=B\\nfile=/tmp/b.pdf\\n\\nitem=c\\ntitle=C\\nfile=/tmp/c.png\\n\\nitem=d\\ntitle=D\\ntext=words\\n'")
        XCTAssertEqual(host.peekReads, [])

        _ = model.handleKey(peekKey)
        XCTAssertEqual(host.peekReads, [[.picture("/tmp/a.png"), .file("/tmp/b.pdf")]])

        _ = model.handleSearchKey(ActionKey(name: "down"))
        XCTAssertEqual(host.peekReads.last, [.file("/tmp/b.pdf"), .picture("/tmp/c.png"), .picture("/tmp/a.png")])
    }

    func testALongTextPeeksOnlyAsMuchAsThePaneCanShow() async throws {
        let long = String(repeating: "word ", count: Peek.textLimit)
        try await openHistory("printf 'item=a\\ntitle=Long\\ntext=\(long)\\n'")

        _ = model.handleKey(peekKey)

        guard case .text(let shown) = model.peekPane.peek?.look else { return XCTFail("no text") }
        XCTAssertEqual(shown.count, Peek.textLimit)
    }

    func testAPeekThatIsClosingStartsNoSecondCloseThatWouldEndIt() async throws {
        try await openHistory("printf 'item=a\\ntitle=Note\\ntext=words\\n'")
        model.followHint()
        _ = model.handleKey(peekKey)
        try await wait("the grown peek") { self.model.peekPane.isGrown }
        host.heldEnds = []

        _ = model.handleKey(peekKey)
        model.takePeek()

        XCTAssertEqual(host.heldEnds?.count, 1)
        XCTAssertNotNil(model.peekPane.rect)
        XCTAssertEqual(model.peekPane.peek?.look, .text("words"))
    }
}
