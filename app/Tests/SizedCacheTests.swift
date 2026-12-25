import XCTest
@testable import OpenspotCore

final class SizedCacheTests: XCTestCase {
    func testPicturesOverTheLimitLoseOnlyThoseNotSpared() {
        var pictures = SizedCache<String, Int>(limit: 30, bytes: { $0 })
        pictures.keep(10, of: "far", sparing: ["far"])
        pictures.keep(10, of: "a", sparing: ["far", "a"])
        pictures.keep(10, of: "b", sparing: ["a", "b"])
        XCTAssertNotNil(pictures["far"])

        pictures.keep(10, of: "c", sparing: ["a", "b", "c"])

        XCTAssertNil(pictures["far"])
        XCTAssertNotNil(pictures["a"])
        XCTAssertNotNil(pictures["b"])
        XCTAssertNotNil(pictures["c"])
    }

    func testAPictureDrawnAgainCountsOnce() {
        var pictures = SizedCache<String, Int>(limit: 30, bytes: { $0 })
        pictures.keep(10, of: "b", sparing: [])
        for _ in 0..<5 { pictures.keep(20, of: "a", sparing: ["a"]) }
        XCTAssertNotNil(pictures["b"])
    }
}
