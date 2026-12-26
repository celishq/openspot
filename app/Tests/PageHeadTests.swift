import XCTest
@testable import OpenspotCore

final class PageHeadTests: XCTestCase {
    func testItReadsTheTitleTheSiteAndTheDescriptionOfAPage() {
        let head = PageHead(html: """
        <html><head><TITLE>Refunds | Stripe</TITLE>
        <meta property="og:site_name" content='Stripe'>
        <meta content="Refund a payment &amp; see
          its status &#8212; a > b" name="Description" />
        </head><body><meta name="description" content="Not this"></body></html>
        """)

        XCTAssertEqual(head, PageHead(title: "Refunds | Stripe", site: "Stripe", description: "Refund a payment & see its status — a > b"))
    }

    func testTheSharedDescriptionStandsInForAMissingOrBlankOne() {
        XCTAssertEqual(PageHead(html: #"<meta name=description content=" "><meta property=og:description content="Shared">"#).description, "Shared")
    }

    func testAPageThatSaysNothingGivesNothing() {
        XCTAssertEqual(PageHead(html: "<p>Hello"), PageHead())
        XCTAssertEqual(PageHead(html: ""), PageHead())
    }

    func testALongDescriptionIsCut() {
        XCTAssertEqual(PageHead(html: "<meta name=description content=\"\(String(repeating: "a", count: 900))\">").description?.count, PageHead.wordLimit)
    }

    func testAKnownServiceIsNamedAsItsLogo() throws {
        let named = PageHead(site: "github.com").named(by: try XCTUnwrap(URL(string: "https://github.com/a/b")))

        XCTAssertEqual(named.site, "GitHub")
    }
}
