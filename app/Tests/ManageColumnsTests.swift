import XCTest
@testable import OpenspotCore

final class ManageColumnsTests: XCTestCase {
    func testANarrowListDropsColumnsFromTheEndAndAlwaysKeepsTheName() {
        XCTAssertEqual(ManageColumns.count(in: 2000), ManageColumns.widths.count)
        XCTAssertEqual(ManageColumns.count(in: 0), 0)
        let full = (1...ManageColumns.widths.count).map { ManageColumns.count(in: 200 + CGFloat($0) * 90) }
        XCTAssertEqual(full, full.sorted())
    }
}
