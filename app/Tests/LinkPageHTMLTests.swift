import XCTest
@testable import OpenspotCore

final class LinkPageHTMLTests: XCTestCase {
    func testItReadsTheTitleTheSiteAndTheDescriptionOfAPage() {
        let head = LinkPage(html: """
        <html><head><TITLE>Refunds | Stripe</TITLE>
        <meta property="og:site_name" content='Stripe'>
        <meta content="Refund a payment &amp; see
          its status &#8212; a > b" name="Description" />
        </head><body><meta name="description" content="Not this"></body></html>
        """)

        XCTAssertEqual(head, LinkPage(title: "Refunds | Stripe", site: "Stripe", description: "Refund a payment & see its status — a > b"))
    }

    func testTheSharedDescriptionStandsInForAMissingOrBlankOne() {
        XCTAssertEqual(LinkPage(html: #"<meta name=description content=" "><meta property=og:description content="Shared">"#).description, "Shared")
    }

    func testAPageThatSaysNothingGivesNothing() {
        XCTAssertEqual(LinkPage(html: "<p>Hello"), LinkPage())
        XCTAssertEqual(LinkPage(html: ""), LinkPage())
    }

    func testALongDescriptionIsCut() {
        XCTAssertEqual(LinkPage(html: "<meta name=description content=\"\(String(repeating: "a", count: 900))\">").description?.count, LinkPage.wordLimit)
    }

    func testAKnownServiceIsNamedAsItsLogo() throws {
        let named = LinkPage(site: "github.com").named(by: try XCTUnwrap(URL(string: "https://github.com/a/b")))

        XCTAssertEqual(named.site, "GitHub")
    }
}
