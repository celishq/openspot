import XCTest
@testable import OpenspotCore

final class CallMarksTests: XCTestCase {
    func testTheMarksOfAFrameAreItsCallAndEachEndInItsRootAndItsMarkBlocks() {
        let marks = CallMarks(text: "frame=\ncall=3\n\nitem=a\ntitle=A\nend=9\n\nend=3\n")

        XCTAssertEqual(marks.start, "3")
        XCTAssertEqual(marks.ends, ["3"])
        XCTAssertTrue(marks.hasEnd)
    }

    func testAnEmptyEndEndsTheCallWithNoNumber() {
        let marks = CallMarks(text: "end=\n")

        XCTAssertNil(marks.start)
        XCTAssertEqual(marks.ends, [])
        XCTAssertTrue(marks.hasEnd)
    }

    func testAFrameWithNoMarkHasNone() {
        XCTAssertEqual(CallMarks(text: "frame=\ntitle=A\n"), CallMarks())
    }
}
