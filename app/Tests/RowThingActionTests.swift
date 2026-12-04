import XCTest
@testable import OpenspotCore

@MainActor
final class RowThingActionTests: AttachmentCase {
    private let tab = ActionKey(name: "tab")

    private func openHistory(_ rows: String) async throws {
        try script("history", toml: "title = 'History'\n\n[on]\n\"sheet.open\" = true", "printf '\(rows)'")
        await open()
        model.press("history")
        try await wait("the open list") { self.model.transition.phase == .open && !self.titles.isEmpty }
    }

    func testTabOnARowWithALinkHandsItToTheActionsThatTakeIt() async throws {
        try taker(takes: "'url'")
        try await openHistory("item=a\\ntitle=A page\\nurl=https://a.com\\n")

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the panel with the row's value") { self.model.openSheetID == nil && self.model.attachments.isOn }
        XCTAssertEqual(model.attachments.selectedChip?.value, Thing(url: "https://a.com", title: "A page"))
        try await wait("the menu of the row's value") { self.actions == ["keep", "Settings"] }

        pressReturn()

        try await wait("the hand-off") { self.log("keep-drops").count == 2 }
        XCTAssertEqual(log("keep-drops"), ["input.url=https://a.com", "input.title=A page"])
    }

    func testTabOnARowWithATextHandsTheText() async throws {
        try taker(takes: "'text'")
        try await openHistory("item=a\\ntitle=Note\\ntext=two\\\\nlines\\n")

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the panel with the row's value") { self.model.attachments.isOn }
        XCTAssertEqual(model.attachments.selectedChip?.value, Thing(text: "two\nlines", title: "Note"))
    }

    func testTabOnARowWithNoValueDoesNothingToTheSheet() async throws {
        try taker(takes: "'url'")
        try await openHistory("item=a\\ntitle=Plain\\n")

        _ = model.handleKey(tab)

        XCTAssertEqual(model.openSheetID, "history")
        XCTAssertFalse(model.attachments.isOn)
    }

    func testTabOnARowNoSpotTakesDoesNothingToTheSheet() async throws {
        try taker(takes: "'url'")
        try await openHistory("item=a\\ntitle=Note\\ntext=words\\n")

        _ = model.handleKey(tab)

        XCTAssertEqual(model.openSheetID, "history")
        XCTAssertFalse(model.attachments.isOn)
    }
    func testTabOnARowOfAPictureHandsAnImageWithTheAppItCameFrom() async throws {
        try taker(takes: "'png'")
        try await openHistory("item=a\\ntitle=Shot\\nfile=/x/Shot.png\\napp=com.figma.Desktop\\n")

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the panel with the row's value") { self.model.attachments.isOn }
        XCTAssertEqual(model.attachments.selectedChip?.value?.type, .image)
        XCTAssertEqual(model.attachments.selectedChip?.value?.app, "com.figma.Desktop")
    }

    func testARowsDeclaredTypeWinsOverWhatItsValueLooksLike() async throws {
        try taker(takes: "'text'")
        try await openHistory("item=a\\ntitle=Code\\ntype=text\\ntext=#ff8800\\n")

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the panel with the row's value") { self.model.attachments.isOn }
        XCTAssertEqual(model.attachments.selectedChip?.value?.type, .text)
    }

    func testTabOnARowWhoseTextIsCutHandsTheWholeTextOfItsFile() async throws {
        let whole = path("whole.txt")
        try "the start and the rest".write(toFile: whole, atomically: true, encoding: .utf8)
        try taker(takes: "'text'")
        try await openHistory("item=a\\ntitle=Long\\ntext=the start\\ntext.file=\(whole)\\n")

        XCTAssertTrue(model.handleKey(tab))
        try await wait("the menu of the row's value") { self.model.attachments.isOn && self.model.menu != nil }
        pressReturn()

        try await wait("the hand-off") { self.log("keep-drops").count == 2 }
        XCTAssertEqual(log("keep-drops").first, "input.text=the start and the rest")
    }
    private func menuOnTheRow() throws -> [String] {
        let entry = try XCTUnwrap(model.openEntry)
        model.openMenu(on: SpotsModel.Target(entry: entry, item: model.openItems?.selectedItem))
        return model.menu?.shown.map(\.title) ?? []
    }

    func testCommandKOnARowListsTheActionsThatTakeItsTypeAfterItsOwnActs() async throws {
        try taker(takes: "'url'")
        try taker("words", takes: "'text'")
        try await openHistory("item=a\\ntitle=A page\\nurl=https://a.com\\n")

        let titles = try menuOnTheRow()

        XCTAssertEqual(titles, ["Open", "Peek", "keep", "Settings"])
        XCTAssertFalse(titles.contains("words"))
    }

    func testAThingActionWithTheTitleOfAnActOfTheRowShowsOnce() async throws {
        try script("copier", toml: "title = 'Copier'\n[actions.copy]\ntitle = 'Open'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }", "true")
        try taker(takes: "'url'")
        try await openHistory("item=a\ntitle=A page\nurl=https://a.com\n")

        let titles = try menuOnTheRow()

        XCTAssertEqual(titles, ["Open", "Peek", "keep", "Settings"])
    }

    func testOptionMarksOnlyAnActionThatTakesTheRowsValueAlwaysFirst() async throws {
        try taker(takes: "'url'")
        try await openHistory("item=a\ntitle=A page\nurl=https://a.com\n")
        _ = try menuOnTheRow()

        model.hold(.option)
        let own = try XCTUnwrap(model.menu).shown.map { try XCTUnwrap(model.menu).title(of: $0) }
        model.menu?.move(by: 2)
        let taken = try XCTUnwrap(model.menu).shown.map { try XCTUnwrap(model.menu).title(of: $0) }

        XCTAssertEqual(own, ["Open", "Peek", "keep", "Settings"])
        XCTAssertEqual(taken, ["Open", "Peek", "keep · Always first", "Settings"])
    }

    func testAnActionOfTheMenuOnARowHandsItTheRowsValue() async throws {
        try taker(takes: "'url'")
        try await openHistory("item=a\\ntitle=A page\\nurl=https://a.com\\n")
        _ = try menuOnTheRow()
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "keep" })

        model.pressMenu(row: row)

        try await wait("the hand-off") { self.log("keep-drops").count == 2 }
        XCTAssertEqual(log("keep-drops"), ["input.url=https://a.com", "input.title=A page"])
    }

    func testCommandKOnARowNoSpotTakesListsNoActionOfAnotherSpot() async throws {
        try taker(takes: "'url'")
        try await openHistory("item=a\\ntitle=Note\\ntext=words\\n")

        XCTAssertFalse(try menuOnTheRow().contains("keep"))
    }
    private func searchLinks() async throws {
        try taker(takes: "'url'")
        try script("links", toml: "title = 'Links'\nplaces = ['search']\n[on]\n\"panel.open\" = true", "printf 'item=a\\ntitle=Apple page\\nurl=https://apple.com\\n'")
        await open()
        model.query = "apple"
        try await wait("the row") { self.model.visible.contains { $0.id == "links\na" } }
        model.selected = model.visible.firstIndex { $0.id == "links\na" } ?? 0
    }

    func testTabOnASearchRowHandsItsValueAndEmptiesTheField() async throws {
        try await searchLinks()

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the row's value") { self.model.attachments.isOn }
        XCTAssertEqual(model.attachments.selectedChip?.value?.payload, .url("https://apple.com"))
        XCTAssertEqual(model.query, "")
        XCTAssertEqual(model.visible.map(\.state.title), ["keep"])
    }

    func testCommandKOnASearchRowListsTheActionsThatTakeItsValue() async throws {
        try await searchLinks()
        let entry = try XCTUnwrap(model.target)

        model.openMenu(on: entry)

        XCTAssertEqual(model.menu?.shown.last?.title, "keep")
    }
}
