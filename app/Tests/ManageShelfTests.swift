import XCTest
@testable import OpenspotCore

@MainActor
final class ManageShelfTests: XCTestCase {
    private let url = URL(fileURLWithPath: "/tmp")

    private func item(_ id: String, day: Double? = nil, isInstalled: Bool = false, hasUpdate: Bool = false) -> ManageItem {
        var item = ManageItem(id: id, kind: .store(Spot(id: id, name: id, url: url)), title: id, line: "")
        item.published = day.map { Date(timeIntervalSince1970: $0 * 86400) }
        item.isInstalled = isInstalled || hasUpdate
        item.hasUpdate = hasUpdate
        return item
    }

    private func book(_ store: [ManageItem]) -> ManageBook {
        let book = ManageBook()
        book.take(installed: [], store: store)
        book.open(in: .store)
        return book
    }

    func testTheStoreTabListsFeaturedNewUpdatesThenTheRestEachSpotOnce() {
        let store = [item("a"), item("b"), item("c"), item("d", day: 1), item("e", day: 9), item("f"), item("g", hasUpdate: true), item("h", isInstalled: true)]

        let book = book(store)

        XCTAssertEqual(book.groups.map(\.title), ["Featured", "New", "Updates", "More"])
        XCTAssertEqual(book.groups.map { $0.items.map(\.id) }, [["a", "b", "c"], ["e", "d"], ["g"], ["f", "h"]])
        XCTAssertEqual(book.groups[3].items.map(\.mark), [.get, .installed])
        XCTAssertEqual(book.groups[2].items.first?.mark, .update)
        XCTAssertTrue(book.showsImport)
        book.search("f", rows: { _ in [] })
        XCTAssertFalse(book.showsImport)
    }

    func testAStoreWithNoPicksAndNoDatesHoldsOneAllSection() {
        let book = book([item("h", isInstalled: true)])

        XCTAssertEqual(book.groups.map(\.title), ["All"])
    }
}
