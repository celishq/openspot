import XCTest
@testable import OpenspotCore

final class CallMarksTests: XCTestCase {
    func testAMarkCountsOnlyAsTheFirstKeyOfABlockAndATagOnlyAtTheStartOfAFrame() {
        let marks = CallMarks(text: "call=3\n\nframe=\ncall=4\nend=9\n\nend=3\n\ncall=5\n")

        XCTAssertEqual(marks.start, "3")
        XCTAssertEqual(marks.ends, ["3"])
    }

    func testAnEmptyEndIsTheEndOfTheFirstWord() {
        let marks = CallMarks(text: "end=\n\nend=0\n")

        XCTAssertNil(marks.start)
        XCTAssertEqual(marks.ends, ["0", "0"])
    }

    func testAFrameWithNoMarkHasNone() {
        XCTAssertEqual(CallMarks(text: "frame=\ntitle=A\n"), CallMarks())
    }

    func testATagGivesItsFrameAloneToAnOpenCallAndDropsAFrameOrAnEndOfAnUnknownCall() {
        var owner = CallOwner()
        let serves = { (id: Int) in id == 7 }
        let take = { (text: String) in owner.take(CallMarks(text: text), serves: serves) }

        XCTAssertEqual(take("call=7\n\nframe=\n").taker, .served(7))
        XCTAssertEqual(take("frame=\n").taker, .first)
        XCTAssertEqual(take("call=8\n\nframe=\n").taker, .dropped)
        XCTAssertEqual(take("call=x\n\nframe=\n").taker, .dropped)
        XCTAssertEqual(take("end=8\n\nend=7\n").ended, [7])
        XCTAssertEqual(take("end=\n").ended, [0])
        XCTAssertEqual(take("frame=\n").taker, .outside)
        XCTAssertEqual(take("call=0\n\nframe=\n").taker, .dropped)
        XCTAssertEqual(take("end=0\n").ended, [])
    }
}
