import XCTest
@testable import OpenspotCore

@MainActor
final class SettingsWordsCopyTests: PanelCase {
    private var clock = FakeClock()
    private let board = FakeClipboard()
    private let words = ["abandon", "abandon", "abandon", "abandon", "abandon", "abandon", "abandon", "abandon", "abandon", "abandon", "abandon", "about"]

    private var book: SettingsBook {
        model.settingsBook
    }

    private var line: String {
        words.joined(separator: " ")
    }

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls(mac: Mac(clipboard: board))
    }

    private func copyWords() async throws {
        book.copy(words: words)
        try await wait("the toast") { !self.model.toasts.queue.isEmpty }
    }

    func testTheWordsCopyAsOneConcealedLineThatStaysOnThisMac() async throws {
        try await copyWords()

        XCTAssertEqual(board.text(), line)
        XCTAssertTrue(board.staysHere)
        XCTAssertEqual(ClipboardContents(of: board), ClipboardContents.none)
        XCTAssertEqual(model.toasts.queue.map(\.note.words), ["Copied your words. Openspot clears them from the clipboard in 1 minute."])
    }

    func testTheClipboardForgetsTheWordsAfterAMinute() async throws {
        try await copyWords()

        clock.advance(by: Clipboard.secretHold - 1)
        XCTAssertEqual(board.text(), line)
        clock.advance(by: 1)

        XCTAssertEqual(board.text(), "")
    }

    func testTheEarlierCopyComesBackAfterAMinute() async throws {
        board.copy("an earlier copy")
        try await copyWords()

        clock.advance(by: Clipboard.secretHold)

        XCTAssertEqual(board.text(), "an earlier copy")
    }

    func testACopyMadeAfterTheWordsStaysOnTheClipboard() async throws {
        try await copyWords()
        board.copy("a link")

        clock.advance(by: Clipboard.secretHold)
        model.quit()

        XCTAssertEqual(board.text(), "a link")
    }

    func testQuitForgetsTheWordsAtOnce() async throws {
        try await copyWords()

        model.quit()

        XCTAssertEqual(board.text(), "")
    }
}
