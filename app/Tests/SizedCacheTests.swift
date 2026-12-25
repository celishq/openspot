import XCTest
@testable import OpenspotCore

final class SizedCacheTests: XCTestCase {
    func testPicturesOverTheLimitLoseOthersThanTheNewest() {
        var pictures = SizedCache<String, Int>(limit: 30, bytes: { $0 })
        for name in ["a", "b", "c", "d"] { pictures.keep(10, of: name) }

        XCTAssertNotNil(pictures["d"])
        XCTAssertEqual(["a", "b", "c"].filter { pictures[$0] != nil }.count, 2)
    }

    func testAPictureDrawnAgainCountsOnce() {
        var pictures = SizedCache<String, Int>(limit: 30, bytes: { $0 })
        pictures.keep(10, of: "b")
        for _ in 0..<5 { pictures.keep(20, of: "a") }

        XCTAssertNotNil(pictures["b"])
    }
}
