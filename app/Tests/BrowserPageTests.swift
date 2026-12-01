import XCTest
@testable import OpenspotCore

final class BrowserPageTests: XCTestCase {
    private let page = #"<title>Oak desk</title><meta property="product:price:amount" content="250">"#

    private func answer(_ arguments: [String]) async throws -> CommandAnswer {
        let folder = try temporaryFolder()
        let reads = FakeReads()
        reads.set(installed: ["com.apple.Safari"], answers: [
            "URL of tabs of windows": ["https://www.shop.example/p/1", "Lamp", "1", "1", "true", "https://www.shop.example/p/5?ref=x", "Oak desk", "1", "2", "false"],
            "source of tab 2 of window 1": [page],
            "source of tab 1 of window 1": ["<title>Lamp</title>"],
        ])
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": folder.path], home: folder, defaults: .standard, defaultConfig: nil)
        return try await XCTUnwrap(CommandAPI(mac: Mac(reads: reads), places: places).work(for: .test(["browser", "page"] + arguments), input: { "" }))()
    }

    func testItFindsTheTabThatShowsThePageInAnyBrowser() async throws {
        let record = try await answer(["https://shop.example/p/5"])
        let html = try await answer(["https://shop.example/p/5", "--html"])
        let none = try await answer(["https://shop.example/p/9", "--html"])

        XCTAssertEqual(TextBlock.blocks(in: record.output).first?.fields.map(\.key), ["url", "title", "app"])
        XCTAssertEqual(TextBlock.blocks(in: record.output).first?.value("title"), "Oak desk")
        XCTAssertEqual(html.output, page + "\n")
        XCTAssertEqual(none.code, 0)
        XCTAssertEqual(none.output, "")
    }
}
