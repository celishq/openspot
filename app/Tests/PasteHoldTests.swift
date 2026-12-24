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
