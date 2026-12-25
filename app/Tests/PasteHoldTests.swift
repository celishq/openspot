import XCTest
@testable import OpenspotCore

@MainActor
final class PasteHoldTests: XCTestCase {
    private let clock = FakeClock()
    private let board = FakeClipboard()
    private lazy var runs = SpotRuns(clock: clock.value)

    override func tearDown() async throws {
        runs.quit()
    }

    private func paste(_ text: String) async throws {
        try await Clipboard(board: board).paste(.text(text), loans: runs.clipboardLoans)
    }

    func testAPasteAnswersAtOnceAndGivesTheClipboardBackLater() async throws {
        board.copy("mine")

        try await paste("snippet")

        XCTAssertEqual(board.pasteCount, 1)
        XCTAssertEqual(board.text(), "snippet")
        try await wait("the hold") { self.clock.isSleeping(for: 0.5) }
        clock.advance(by: 0.5)
        try await wait("the clipboard back") { self.board.text() == "mine" }
    }

    func testASecondPasteWaitsUntilTheFirstHasGivenTheClipboardBack() async throws {
        board.copy("mine")

        try await paste("one")
        let second = Task { try await paste("two") }
        try await wait("the hold") { self.clock.isSleeping(for: 0.5) }
        XCTAssertEqual(board.pasteCount, 1)
        XCTAssertEqual(board.text(), "one")
        clock.advance(by: 0.5)
        try await second.value
        XCTAssertEqual(board.text(), "two")

        try await wait("the second hold") { self.clock.isSleeping(for: 0.5) }
        clock.advance(by: 0.5)
        try await wait("the clipboard back") { self.board.text() == "mine" }
    }

    func testTwoPastesThatWaitTakeTheClipboardOneAfterTheOther() async throws {
        board.copy("mine")

        try await paste("one")
        let next = [Task { try await paste("two") }, Task { try await paste("three") }]
        try await wait("the hold") { self.clock.isSleeping(for: 0.5) && self.runs.clipboardLoans.waiting.count == 2 }
        clock.advance(by: 0.5)
        try await wait("the second hold") { self.board.pasteCount > 1 && self.clock.isSleeping(for: 0.5) }
        XCTAssertEqual(board.pasteCount, 2)
        clock.advance(by: 0.6)
        try await wait("the third hold") { self.board.pasteCount == 3 && self.clock.isSleeping(for: 0.5) }
        for paste in next { try await paste.value }
        clock.advance(by: 0.7)

        try await wait("the clipboard back") { self.board.text() == "mine" }
    }

    func testACopyWaitsUntilTheReadOfASelectionHasGivenTheClipboardBack() async throws {
        board.copy("mine")
        let api = CommandAPI(mac: Mac(clipboard: board), places: .test([:]), runs: runs)
        let request = CommandRequest(arguments: ["clipboard", "copy", "--text", "new"], folder: "/")
        let copy = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request))

        let selection = Task { await Clipboard(board: board).selection(loans: runs.clipboardLoans, clock: clock.value) }
        try await wait("the read") { self.board.copies == 1 && self.clock.sleepCount == 1 }
        let copied = Task { await copy() }
        try await wait("the copy at the clipboard") { self.runs.clipboardLoans.waiting.count == 1 || self.board.text() == "new" }
        clock.advance(by: 0.5)
        let text = await selection.value
        _ = await copied.value

        XCTAssertNil(text)
        XCTAssertEqual(board.text(), "new")
    }

    func testASecretThatIsDueDuringTheReadOfASelectionStillLeaves() async throws {
        runs.listen(to: board)
        board.copy("mine")
        try await Clipboard(board: board).lend(secret: "tok-123", loans: runs.clipboardLoans)
        clock.advance(by: Clipboard.secretHold - 0.2)

        let selection = Task { await Clipboard(board: board).selection(loans: runs.clipboardLoans, clock: clock.value) }
        try await wait("the read") { self.clock.sleepCount == 1 }
        clock.advance(by: 0.3)
        try await wait("the next look") { self.clock.sleepCount == 1 }
        clock.advance(by: 0.4)
        _ = await selection.value

        try await wait("the earlier copy") { self.board.text() == "mine" }
    }

    func testACopyDuringTheHoldStays() async throws {
        board.copy("mine")
        try await paste("snippet")

        board.copy("newer")
        try await wait("the hold") { self.clock.isSleeping(for: 0.5) }
        clock.advance(by: 0.5)
        try await wait("the end of the hold") { !self.clock.isSleeping(for: 0.5) }

        XCTAssertEqual(board.text(), "newer")
    }

    func testAQuitDuringTheHoldGivesTheClipboardBack() async throws {
        board.copy("mine")
        try await paste("snippet")

        runs.quit()

        XCTAssertEqual(board.text(), "mine")
    }
}
