import XCTest
@testable import OpenspotCore

@MainActor
final class SettingsShownSecretTests: PanelCase {
    private var clock = FakeClock()
    private let board = FakeClipboard()

    private var book: SettingsBook {
        model.settingsBook
    }

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls(mac: Mac(clipboard: board))
        try script("weather", toml: "title = 'Weather'\n[settings]\ntoken = 'secret'", "")
        await model.reload()
        await book.read()
        await book.keep(secret: "tok-123456", of: try token())
    }

    private func token() throws -> SettingRow {
        try XCTUnwrap(book.rows.row("weather/token"), "no row weather/token")
    }

    func testAKeptSecretShowsInItsRowOnlyAfterTouchID() async throws {
        host.allowsActs = false
        await book.reveal(secret: try token())
        let refused = book.shown["weather/token"]
        host.allowsActs = true
        await book.reveal(secret: try token())

        XCTAssertNil(refused)
        XCTAssertEqual(book.shown["weather/token"], "tok-123456")
        XCTAssertEqual(host.asked, ["show the Token of Weather", "show the Token of Weather"])
    }

    func testAShownSecretHidesOnceItChanges() async throws {
        await book.reveal(secret: try token())
        XCTAssertEqual(book.shown["weather/token"], "tok-123456")

        let failure = await model.keep(secret: "tok-654321", key: "token", of: "weather")

        XCTAssertNil(failure)

        try await wait("the changed secret hides", until: { self.book.shown["weather/token"] == nil })
        await book.reveal(secret: try token())
        XCTAssertEqual(book.shown["weather/token"], "tok-654321")
    }

    func testAShownSecretHidesOnceItIsRemoved() async throws {
        await book.reveal(secret: try token())
        XCTAssertEqual(book.shown["weather/token"], "tok-123456")

        await book.remove(try token())

        try await wait("the removed secret hides", until: { self.book.shown["weather/token"] == nil })
    }

    func testClosingSettingsHidesEveryShownSecret() async throws {
        await book.reveal(secret: try token())
        XCTAssertEqual(book.shown["weather/token"], "tok-123456")

        book.closed()

        XCTAssertEqual(book.shown, [:])
    }

    func testHidingASecretForgetsItsValue() async throws {
        await book.reveal(secret: try token())
        XCTAssertEqual(book.shown["weather/token"], "tok-123456")

        book.hide(secret: try token())

        XCTAssertEqual(book.shown, [:])
    }

    func testAShownSecretCopiesAsAConcealedLineThatLeavesAfterAMinute() async throws {
        board.copy("an earlier copy")

        book.copy(secret: "tok-123456", of: try token())
        try await wait("the toast") { !self.model.toasts.queue.isEmpty }

        XCTAssertEqual(board.text(), "tok-123456")
        XCTAssertTrue(board.staysHere)
        XCTAssertEqual(ClipboardContents(of: board), ClipboardContents.none)
        XCTAssertEqual(model.toasts.queue.map(\.note.words), ["Copied the Token. Openspot clears it from the clipboard in 1 minute."])
        clock.advance(by: Clipboard.secretHold)
        XCTAssertEqual(board.text(), "an earlier copy")
    }
}
