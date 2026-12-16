import XCTest
@testable import OpenspotCore

final class ChopPictureKeyTests: XCTestCase {
    private let chop = Chop(values: ["body": ["/a/body.png"], "shape": ["/a/shape.svg"]])

    func testTheLevelsOfAChopKeepItsPictures() {
        XCTAssertEqual(ChopPictureKey(chop, withNormal: false), ChopPictureKey(chop.with(relief: .pressed, depth: 2, finish: .sheen, shine: 0.5), withNormal: false))
    }

    func testTheNormalMapOfAChopFollowsItsDepth() {
        XCTAssertNotEqual(ChopPictureKey(chop, withNormal: true), ChopPictureKey(chop.with(depth: 2), withNormal: true))
        XCTAssertNotEqual(ChopPictureKey(chop, withNormal: true), ChopPictureKey(chop, withNormal: false))
    }

    func testEachFileAndTheSymbolOfAChopHaveTheirOwnPictures() {
        let others = [
            Chop(values: ["body": ["/b/body.png"], "shape": ["/a/shape.svg"]]),
            Chop(values: ["body": ["/a/body.png"], "shape": ["/a/shape.svg"], "mask": ["/a/finish.png"]]),
            Chop(values: ["body": ["/a/body.png"], "shape": ["/a/shape.svg"], "symbol": ["star"]])
        ]
        XCTAssertEqual(Set((others + [chop]).map { ChopPictureKey($0, withNormal: false) }).count, 4)
    }
}
