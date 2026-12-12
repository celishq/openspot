import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryShelfTests: XCTestCase {
    private let url = URL(fileURLWithPath: "/tmp")

    private func item(_ id: String, day: Double? = nil, isInstalled: Bool = false, hasUpdate: Bool = false) -> LibraryListItem {
        var item = LibraryListItem(id: id, kind: .store(Spot(id: id, name: id, url: url)), title: id, line: "")
        item.published = day.map { Date(timeIntervalSince1970: $0 * 86400) }
        item.isInstalled = isInstalled || hasUpdate
        item.standing.hasUpdate = hasUpdate
        return item
    }

    private func book(_ store: [LibraryListItem]) -> LibraryBook {
        let book = LibraryBook()
        book.take(installed: [], store: store)
        book.open(in: .store)
        return book
    }

    func testTheStoreTabListsUpdatesFeaturedNewThenTheRestEachSpotOnce() {
        let store = [item("a"), item("b"), item("c"), item("d", day: 1), item("e", day: 9), item("f"), item("g", hasUpdate: true), item("h", isInstalled: true)]

        let book = book(store)

        XCTAssertEqual(book.groups.map(\.title), ["Updates", "Featured", "New", "More"])
        XCTAssertEqual(book.groups.map { $0.items.map(\.id) }, [["g"], ["a", "b", "c"], ["e", "d"], ["f", "h"]])
        XCTAssertEqual(book.groups[3].items.map(\.mark), [.get, .installed])
        XCTAssertEqual(book.groups[0].items.first?.mark, .update)
    }

    func testAStoreWithNoPicksAndNoDatesHoldsOneAllSection() {
        let book = book([item("h", isInstalled: true)])

        XCTAssertEqual(book.groups.map(\.title), ["All"])
    }

    func testTheUpdatesSectionOfEachTabOffersUpdateAllInPlaceOfACount() {
        let book = LibraryBook()
        book.take(installed: [item("a", hasUpdate: true), item("c")], store: [item("a", hasUpdate: true), item("b")])
        book.open(in: .library)

        let library = book.groups.first { $0.title == "Updates" }
        XCTAssertNil(library?.count)
        XCTAssertEqual(library?.updatesAll, true)
        book.show(LibraryTab.store)
        let store = book.groups.first { $0.title == "Updates" }
        XCTAssertNil(store?.count)
        XCTAssertEqual(store?.updatesAll, true)
        XCTAssertFalse(book.groups.contains { $0.title != "Updates" && $0.updatesAll })
    }

    func testAnUpdateThatLandsKeepsItsRowInTheUpdatesSectionWithItsNewMarkUntilTheLibraryOpensAgain() {
        let book = LibraryBook()
        book.take(installed: [item("a", hasUpdate: true), item("b", hasUpdate: true), item("c")], store: [])
        book.reopen(in: LibrarySession(), at: book.tab)

        book.take(installed: [item("a", isInstalled: true), item("b", hasUpdate: true), item("c")], store: [])
        XCTAssertEqual(book.groups.first?.items.map(\.id), ["a", "b"])
        XCTAssertEqual(book.groups.first?.items.map(\.mark), [.installed, .update])
        XCTAssertEqual(book.groups.first?.updatesAll, true)
        book.take(installed: [item("a", isInstalled: true), item("b", isInstalled: true), item("c")], store: [])
        XCTAssertEqual(book.groups.first?.items.map(\.id), ["a", "b"])
        XCTAssertEqual(book.groups.first?.updatesAll, false)

        book.reopen(in: LibrarySession(), at: book.tab)
        XCTAssertFalse(book.groups.contains { $0.title == "Updates" })
    }
    func testOnlyTheRelayStoreHoldsItsSpotsInAGroupOfItsOwn() {
        let book = LibraryBook()
        let stores = [
            StoreShelf(id: "/tmp/folder", name: "folder", isRelay: false, state: .ready, spots: ["a", "b"]),
            StoreShelf(id: "wss://relay.test", name: "relay.test", isRelay: true, state: .ready, spots: ["c"]),
        ]
        book.take(installed: [], store: [item("a"), item("b"), item("c")], stores: stores)
        book.open(in: .store)

        XCTAssertEqual(book.groups.map(\.title), ["Featured", "relay.test"])
        XCTAssertEqual(book.groups.map { $0.items.map(\.id) }, [["a", "b"], ["c"]])
    }
}
