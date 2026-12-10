import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryAlertTests: XCTestCase {
    private func item(_ id: String, onPanel: Bool = true, needsYou: Bool = false, hasUpdate: Bool = false) -> LibraryListItem {
        var item = LibraryListItem(id: id, kind: .page(.general), title: id, line: "")
        item.location = .yours
        item.panel = onPanel ? .on : .none
        item.needsYou = needsYou
        item.standing.hasUpdate = hasUpdate
        return item
    }

    private func book() -> LibraryBook {
        let book = LibraryBook()
        let pin = LibraryListItem(id: "account", kind: .account, title: "Account", line: "")
        book.take(installed: [item("a"), item("b", needsYou: true), item("c", onPanel: false, hasUpdate: true), item("d", needsYou: true, hasUpdate: true)], store: [], pinned: [pin])
        book.open()
        return book
    }

    func testNeedsYouWithItsCountAndUpdatesLeadTheListAndHoldTheirSpotsAlone() {
        let book = book()

        XCTAssertEqual(book.groups.map(\.title), ["Openspot", "Needs You", "Updates", "On the Panel"])
        XCTAssertEqual(book.groups.map(\.count), [nil, 2, nil, nil])
        XCTAssertEqual(book.groups[1].items.map(\.id), ["b", "d"])
        XCTAssertEqual(book.groups[2].items.map(\.id), ["c"])
        XCTAssertEqual(book.groups[3].items.map(\.id), ["a"])
    }

    func testEachGroupingKeepsTheAlertSectionsFirstAndASearchKeepsThemWithTheirMatches() {
        let book = book()

        book.show(LibraryGrouping.location)
        XCTAssertEqual(book.groups.map(\.title), ["Openspot", "Needs You", "Updates", "Your Spots"])
        book.show(LibraryGrouping.none)
        XCTAssertEqual(book.groups.map(\.title), ["Openspot", "Needs You", "Updates", ""])
        book.search("d", settings: SettingsIndex())
        XCTAssertEqual(book.groups.map(\.title), ["Needs You"])
        XCTAssertEqual(book.groups.map(\.count), [1])
    }

    func testAnAlertSectionShowsOnlyWhenItHoldsASpot() {
        let book = LibraryBook()
        book.take(installed: [item("a"), item("b", hasUpdate: true)], store: [])

        book.open()

        XCTAssertEqual(book.groups.map(\.title), ["Updates", "On the Panel"])
    }
}
