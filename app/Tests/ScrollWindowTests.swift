import XCTest
@testable import OpenspotCore

final class ScrollWindowTests: XCTestCase {
    private let window = ScrollWindow(top: 100, bottom: 400, viewHeight: 500, contentHeight: 1000)

    func testASpanScrollsOnlyAsFarAsItTakesToShowItAndStopsAtTheEdgesOfTheContent() {
        let cases: [(name: String, window: ScrollWindow, span: ClosedRange<Double>, from: Double, offset: Double)] = [
            ("a span in the clear part does not move", window, 150...300, 0, 0),
            ("a span below the clear part scrolls up until its bottom shows", window, 500...600, 0, 200),
            ("a span above the clear part scrolls down until its top shows", window, 250...300, 300, 150),
            ("the offset stops at the top of the content", window, 50...100, 300, 0),
            ("the offset stops at the end of the content", window, 900...1000, 0, 500),
            ("content that fits never scrolls", ScrollWindow(top: 100, bottom: 400, viewHeight: 500, contentHeight: 300), 450...480, 0, 0)
        ]

        for test in cases {
            XCTAssertEqual(test.window.offset(showing: test.span, from: test.from), test.offset, test.name)
        }
    }

    func testAPointPastTheClearPartScrollsFasterTheDeeperItLiesAndStopsAtTheEdgesOfTheContent() {
        let cases: [(name: String, point: Double, from: Double, offset: Double)] = [
            ("a point in the clear part does not scroll", 300, 200, 200),
            ("a point just past the bottom scrolls down", 425, 0, 5),
            ("a deeper point past the bottom scrolls faster", 480, 0, 10),
            ("a point past the top scrolls up", 275, 200, 195),
            ("a point past the top stops at the top", 50, 4, 0),
            ("a point past the bottom stops at the end of the content", 990, 498, 500)
        ]

        for test in cases {
            XCTAssertEqual(window.offset(scrolling: test.point, from: test.from, by: 10, over: 50), test.offset, test.name)
        }
    }
}
