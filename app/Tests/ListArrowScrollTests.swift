import XCTest
@testable import OpenspotCore

@MainActor
final class ListArrowScrollTests: PanelCase {
    private static let rows = "item=a\\ntitle=A\\n\\nitem=b\\ntitle=B\\n\\nitem=c\\ntitle=C\\n\\nnumber=x\\ntitle=X\\nvalue=1\\n\\nnumber=y\\ntitle=Y\\nvalue=2\\n"

    private func open(_ rows: String = rows) async throws {
        try script("history", toml: "title = 'History'\n\n\(TestSpot.sheet)", "printf '\(rows)'")
        await model.reload()
        model.followHint()
        model.press("history")
        try await wait("the open list") { self.model.openSheet?.list.shown.isEmpty == false }
    }

    private var list: ItemList? {
        model.openSheet?.list
    }

    private func press(_ name: String, times: Int = 1, isRepeat: Bool = false) {
        for _ in 0..<times { _ = model.handleSearchKey(ActionKey(name: name, isRepeat: isRepeat)) }
    }

    private func scrolled(toTop: Bool, toEnd: Bool) {
        model.scrolledRows(in: "history", toTop: toTop, toEnd: toEnd)
    }

    func testDownPastTheLastSelectableRowScrollsTheListAndKeepsTheSelection() async throws {
        try await open()
        scrolled(toTop: true, toEnd: false)

        press("down", times: 3)

        XCTAssertEqual(list?.selectedItem?.run, "c")
        XCTAssertEqual(list?.nudge.step, 1)
        XCTAssertEqual(list?.nudge.serial, 1)
    }

    func testAFreshDownAtTheEndOfTheListGoesBackToTheFirstRow() async throws {
        try await open()
        press("down", times: 2)
        scrolled(toTop: false, toEnd: true)

        press("down")

        XCTAssertEqual(list?.selectedItem?.run, "a")
    }

    func testAHeldDownStopsAtTheEndOfTheList() async throws {
        try await open()
        press("down", times: 2)
        scrolled(toTop: false, toEnd: true)

        press("down", times: 3, isRepeat: true)

        XCTAssertEqual(list?.selectedItem?.run, "c")
        XCTAssertEqual(list?.nudge.serial, 0)
    }

    func testUpAboveTheFirstSelectableRowScrollsUpThenAFreshUpAtTheTopGoesToTheLastRow() async throws {
        try await open("number=x\\ntitle=X\\nvalue=1\\n\\nitem=a\\ntitle=A\\n\\nitem=b\\ntitle=B\\n\\nitem=c\\ntitle=C\\n")
        press("down", times: 2)
        scrolled(toTop: false, toEnd: true)

        press("up", times: 3)
        XCTAssertEqual(list?.selectedItem?.run, "a")
        XCTAssertEqual(list?.nudge.step, -1)

        scrolled(toTop: true, toEnd: false)
        press("up")
        XCTAssertEqual(list?.selectedItem?.run, "c")
    }

    func testWithNothingToSelectTheArrowsScrollAndAFreshDownAtTheEndScrollsBackToTheTop() async throws {
        try await open("number=x\\ntitle=X\\nvalue=1\\n\\nnumber=y\\ntitle=Y\\nvalue=2\\n\\nnumber=z\\ntitle=Z\\nvalue=3\\n")
        scrolled(toTop: true, toEnd: false)

        press("down")
        XCTAssertEqual(list?.nudge.step, 1)

        scrolled(toTop: false, toEnd: true)
        press("down")
        XCTAssertLessThanOrEqual(list?.nudge.step ?? 0, -3)
        XCTAssertEqual(list?.nudge.serial, 2)
    }

    func testARepeatIsTheSameKey() {
        XCTAssertEqual(ActionKey(name: "down", isRepeat: true), ActionKey(name: "down"))
    }
}
