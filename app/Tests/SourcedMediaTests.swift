import XCTest
@testable import OpenspotCore

final class SourcedMediaTests: XCTestCase {
    func testAnotherSourceShowsNothingOfTheOneBefore() {
        var media = SourcedMedia<String>()
        media.take("a picture", of: "/a.png")

        XCTAssertEqual(media.content(of: "/a.png"), "a picture")
        XCTAssertNil(media.content(of: "/b.png"))

        media.take("b picture", of: "/b.png")
        XCTAssertEqual(media.content(of: "/b.png"), "b picture")
        media.take(nil, of: "/b.png")
        XCTAssertNil(media.content(of: "/b.png"))
    }
}
