import XCTest
@testable import OpenspotCore

final class HubOutlineTests: XCTestCase {
    private func item(_ id: String) -> HubListItem {
        HubListItem(id: id, kind: .page(.general), title: id, line: "")
    }

    func testEachSectionHasAHeadAndItsRowsOnlyWhileOpen() {
        var folded = HubGroup(title: "Folded", items: [item("b")])
        folded.isFolded = true
        let outline = HubOutline(groups: [HubGroup(title: "", items: [item("a")]), folded, HubGroup(title: "Open", items: [item("c")], state: .loading)], elsewhere: nil)

        XCTAssertEqual(outline.ids, [nil, "a", nil, nil, nil, "c"])
    }

    func testAShowAllAndAnElsewhereEachTakeARow() {
        let more = HubGroup(title: "More", items: [item("a"), item("b")]).narrowed(to: [item("a")], of: 2)
        let outline = HubOutline(groups: [more], elsewhere: HubElsewhere(tab: .store, count: 3))

        XCTAssertEqual(outline.ids, [nil, "a", nil, nil])
    }

    func testARowIsFoundOnlyInAnOutlineOfTheSameCount() {
        let outline = HubOutline(groups: [HubGroup(title: "", items: [item("a")])], elsewhere: nil)

        XCTAssertEqual(outline.id(at: 1, in: 2), "a")
        XCTAssertEqual(outline.index(of: "a", in: 2), 1)
        XCTAssertNil(outline.id(at: 1, in: 3))
        XCTAssertNil(outline.index(of: "a", in: 3))
        XCTAssertNil(outline.id(at: 0, in: 2))
    }
}
