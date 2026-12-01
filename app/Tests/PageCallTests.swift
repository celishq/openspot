import XCTest
@testable import OpenspotCore

final class PageCallTests: XCTestCase {
    private func read(_ url: String, page: String, status: Int = 200) async throws -> [String: String] {
        FakeWeb.answers.withLock { $0[url] = FakeWeb.Answer(status: status, body: Data(page.utf8), headers: ["Content-Type": "text/html; charset=utf-8"]) }
        let folder = try temporaryFolder()
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, defaults: .standard, defaultConfig: nil, fetch: Fetch(configuration: FakeWeb.configuration))
        let answer = try await XCTUnwrap(CommandAPI(mac: Mac(), places: places).work(for: .test(["page", "read", url]), input: { "" }))()
        XCTAssertEqual(answer.code, 0, answer.errors)
        return Dictionary(TextBlock.blocks(in: answer.output).first?.fields.map { ($0.key, $0.value) } ?? [], uniquingKeysWith: { first, _ in first })
    }

    private func assert(_ url: String, _ page: String, _ want: [String: String], file: StaticString = #filePath, line: UInt = #line) async throws {
        let got = try await read(url, page: page)
        XCTAssertEqual(got, want, file: file, line: line)
    }

    func testItReadsTheNamePricePictureAndKindOfAProductPage() async throws {
        try await assert(
            "https://shop.example/p/1",
            #"<meta property="og:title" content="Wool sweater | Shop"><meta content="https://shop.example/a.jpg" property="og:image"><meta property="product:price:amount" content="89.00"><meta property="product:price:currency" content="EUR">"#,
            ["title": "Wool sweater", "price": "89", "currency": "EUR", "picture": "https://shop.example/a.jpg", "read": "true"]
        )
        try await assert(
            "https://shop.example/p/2",
            #"<title>Tom&#39;s &amp; Co headphones</title><script type="application/ld+json">{"@type":"Product","image":["\/img\/h.jpg"],"offers":{"price":"1.299,50","priceCurrency":"UAH"}}</script>"#,
            ["title": "Tom's & Co headphones", "price": "1299.50", "currency": "UAH", "picture": "https://shop.example/img/h.jpg", "kind": "Product", "read": "true"]
        )
        try await assert(
            "https://sens.example/taiemnytsia/",
            #"<title>Таємниця таємниць</title><div class="breadcrumbs"><ol><li>Інтернет-магазин книг</li><li>Проза</li></ol></div>"#,
            ["title": "Таємниця таємниць", "kind": "Інтернет-магазин книг Проза", "read": "true"]
        )
        try await assert(
            "https://shop.example/p/9",
            #"<title>Таємниця таємниць</title><dl><dt>Видавництво</dt><dd>КСД</dd><dt>Кількість сторінок</dt><dd>608</dd></dl>"#,
            ["title": "Таємниця таємниць", "kind": "Book", "read": "true"]
        )
        try await assert("https://shop.example/p/10", "<title>Смартфон Pixel 9 128 ГБ</title>", ["title": "Смартфон Pixel 9 128 ГБ", "read": "true"])
        try await assert("https://shop.example/p/11", "<title>Таємний сад</title><p>Видавництво не вказано</p>", ["title": "Таємний сад", "read": "true"])
        try await assert(
            "https://books.example/p/3",
            #"<title>A Light in the Attic | Books</title><p class="price_color">£51.77</p>"#,
            ["title": "A Light in the Attic", "price": "51.77", "currency": "GBP", "read": "true"]
        )
        try await assert(
            "https://shop.example/p/4",
            #"<meta property="og:title" content="Oak bookcase"><span class="price-note">Ask us</span>"#,
            ["title": "Oak bookcase", "read": "true"]
        )
    }

    func testAPageOverTheLimitOfAFetchIsStillRead() async throws {
        let filler = String(repeating: " ", count: 3 << 20)
        try await assert("https://shop.example/p/big", "<title>Star ornament</title>\(filler)<span class=\"price\">€25.99</span>", ["title": "Star ornament", "price": "25.99", "currency": "EUR", "read": "true"])
    }

    func testAPageThatHidesFromProgramsIsNamedByItsLinkAndMarkedUnread() async throws {
        let got = try await read("https://shop.example/seneka-moralni-lysty-p123.html", page: "<title>Just a moment...</title>", status: 403)

        XCTAssertEqual(got, ["title": "Seneka moralni lysty", "read": "false"])
    }

    func testWithTabItReadsThePageFromAnOpenTabOfTheSameLink() async throws {
        let folder = try temporaryFolder()
        let reads = FakeReads()
        reads.set(installed: ["com.apple.Safari"], answers: [
            "URL of tabs of windows": ["https://www.shop.example/p/5?ref=x", "Oak desk", "1", "2", "true"],
            "source of tab 2 of window 1": [#"<title>Oak desk</title><meta property="product:price:amount" content="250"><meta property="product:price:currency" content="USD">"#],
        ])
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, defaults: .standard, defaultConfig: nil)

        let answer = try await XCTUnwrap(CommandAPI(mac: Mac(reads: reads), places: places).work(for: .test(["page", "read", "https://shop.example/p/5", "--tab"]), input: { "" }))()

        XCTAssertEqual(answer.code, 0, answer.errors)
        let got = TextBlock.blocks(in: answer.output).first
        XCTAssertEqual(got?.value("title"), "Oak desk")
        XCTAssertEqual(got?.value("price"), "250")
        XCTAssertEqual(got?.value("currency"), "USD")
        XCTAssertEqual(got?.value("app"), "com.apple.Safari")
    }
}
