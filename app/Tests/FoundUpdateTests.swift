import XCTest
@testable import OpenspotCore

final class FoundUpdateTests: XCTestCase {
    func testAKeptUpdateComesBackOnlyInAnOlderBuild() {
        let found = FoundUpdate(version: "0.2.0", build: "1000")

        XCTAssertEqual(FoundUpdate(record: found.record, newerThan: "999"), found)
        XCTAssertNil(FoundUpdate(record: found.record, newerThan: "1000"))
        XCTAssertNil(FoundUpdate(record: found.record, newerThan: "1001"))
        XCTAssertNil(FoundUpdate(record: nil, newerThan: "999"))
    }
}
