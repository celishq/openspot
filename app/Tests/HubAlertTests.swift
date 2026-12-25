import XCTest
@testable import OpenspotCore

@MainActor
final class HubAlertTests: XCTestCase {
    private func item(_ id: String, onPanel: Bool = true, needsYou: Bool = false, hasUpdate: Bool = false) -> HubListItem {
        var own = HubOwnSpot(Spot(id: id, name: id, url: URL(fileURLWithPath: "/tmp")))
        own.location = .yours
        own.status.place = onPanel ? .onPanel : .search(.search)
        own.status.hasUpdate = hasUpdate
        own.needsPermission = needsYou
        return HubListItem(id: id, kind: .own(own), title: id, line: "")
    }

    private func book() -> HubBook {
        let book = HubBook()
        let pin = HubListItem(id: "openspot:account", kind: .page(.account), title: "Account", line: "")
        book.take(own: [item("a"), item("b", needsYou: true), item("c", onPanel: false, hasUpdate: true), item("d", needsYou: true, hasUpdate: true)], store: [], pages: [[pin]])
        book.open()
        return book
    }

    func testNeedsYouWithItsCountAndUpdatesLeadTheListAndHoldTheirSpotsAlone() {
        let book = book()

        XCTAssertEqual(book.groups.map(\.title), ["Needs You", "Updates", "On the Panel"])
        XCTAssertEqual(book.groups.map(\.count), [2, nil, nil])
        XCTAssertEqual(book.groups[0].items.map(\.id), ["b", "d"])
        XCTAssertEqual(book.groups[1].items.map(\.id), ["c"])
        XCTAssertEqual(book.groups[2].items.map(\.id), ["a"])
    }

    func testEachGroupingKeepsTheAlertSectionsFirstAndASearchKeepsThemWithTheirMatches() {
        let book = book()

        book.show(HubGrouping.location)
        XCTAssertEqual(book.groups.map(\.title), ["Needs You", "Updates", "Your Spots"])
        book.show(HubGrouping.none)
        XCTAssertEqual(book.groups.map(\.title), ["Needs You", "Updates", ""])
        book.search("d", settings: SettingsIndex())
        XCTAssertEqual(book.groups.map(\.title), ["Needs You"])
        XCTAssertEqual(book.groups.map(\.count), [1])
    }

    func testAnAlertSectionShowsOnlyWhenItHoldsASpot() {
        let book = HubBook()
        book.take(own: [item("a"), item("b", hasUpdate: true)], store: [])

        book.open()

        XCTAssertEqual(book.groups.map(\.title), ["Updates", "On the Panel"])
    }
}
