import XCTest
@testable import OpenspotCore

final class SiteTests: XCTestCase {
    func testEachPageOfAHostHasOneSite() throws {
        let site = try XCTUnwrap(Site(of: try XCTUnwrap(URL(string: "https://Cooks.test/watch?v=1#top"))))

        XCTAssertEqual(site.host, "cooks.test")
        XCTAssertEqual(site.home.absoluteString.lowercased(), "https://cooks.test/")
        XCTAssertEqual(site.favicon.absoluteString.lowercased(), "https://cooks.test/favicon.ico")
    }

    func testALinkWithNoHostHasNoSite() throws {
        XCTAssertNil(Site(of: try XCTUnwrap(URL(string: "mailto:a@cooks.test"))))
        XCTAssertNil(Site(of: URL(fileURLWithPath: "/tmp")))
    }
}
