import XCTest
@testable import OpenspotCore

@MainActor
final class ManageStoreFoldTests: XCTestCase {
    private func book(installed count: Int) -> ManageBook {
        let book = ManageBook()
        let installed = (0..<count).map { ManageItem(id: "s\($0)", kind: .page(.general), title: "S\($0)", line: "") }
        let store = ManageItem(id: "clock", kind: .page(.general), title: "Clock", line: "")
        book.take(installed: installed, store: [store])
        book.open()
        return book
    }

    func testTheStoreFoldsByDefaultOnlyOnceYourSpotsFillAScreen() {
        let few = book(installed: 3)
        let many = book(installed: SpotTokens.manageScreenful + 1)

        XCTAssertEqual(few.groups.last?.isFolded, false)
        XCTAssertEqual(many.groups.last?.title, "Store")
        XCTAssertEqual(many.groups.last?.isFolded, true)
        many.fold("Store")
        XCTAssertEqual(many.groups.last?.isFolded, false)
    }
}
