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

    override func setUp() async throws {
        try await super.setUp()
        let files = model.files
        model.quit()
        model = SpotsModel(host: host, files: files, runs: SpotRuns(clock: clock.value, stopPause: stopPause))
        host.model = model
        model.runs.api = CommandAPI(mac: Mac(clipboard: board), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    func testTheWordsCopyAsOneConcealedLineThatStaysOnThisMac() {
        book.copy(words: words)

        XCTAssertEqual(board.text(), line)
        XCTAssertTrue(board.staysHere)
        XCTAssertEqual(ClipboardContents(of: board), ClipboardContents.none)
        XCTAssertEqual(model.toasts.queue.map(\.note.words), ["Copied your words. Openspot clears them from the clipboard in 1 minute."])
    }

    func testTheClipboardForgetsTheWordsAfterAMinute() {
        book.copy(words: words)

        clock.advance(by: Clipboard.secretHold - 1)
        XCTAssertEqual(board.text(), line)
        clock.advance(by: 1)

        XCTAssertEqual(board.text(), "")
    }

    func testTheEarlierCopyComesBackAfterAMinute() {
        board.copy("an earlier copy")
        book.copy(words: words)

        clock.advance(by: Clipboard.secretHold)

        XCTAssertEqual(board.text(), "an earlier copy")
    }

    func testACopyMadeAfterTheWordsStaysOnTheClipboard() {
        book.copy(words: words)
        board.copy("a link")

        clock.advance(by: Clipboard.secretHold)
        model.quit()

        XCTAssertEqual(board.text(), "a link")
    }

    func testQuitForgetsTheWordsAtOnce() {
        book.copy(words: words)

        model.quit()

        XCTAssertEqual(board.text(), "")
    }
}
