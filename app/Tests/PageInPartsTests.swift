import XCTest
@testable import OpenspotCore

final class PageInPartsTests: XCTestCase {
    private struct Cases: Decodable {
        struct Case: Decodable {
            let name: String
            let shown: String?
            let comes: String
            let rows: [String]
        }

        let cases: [Case]
    }

    func testAPageShowsWhatItShowsInTheBrowserWhileItsPartsCome() async throws {
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/parts.json"))).cases

        for each in cases {
            let page = await PageInParts.reading(each.comes, over: each.shown)
            XCTAssertEqual(Frame(text: page.text).items.map(\.title), each.rows, each.name)
            XCTAssertFalse(page.isWhole, each.name)
        }
    }

    func testAPageWithNothingLeftToLoadReplacesWhatShows() {
        let whole = "frame=\n\nitem=a\ntitle=A\n"

        XCTAssertEqual(PageInParts(whole, over: "frame=\n\nitem=b\ntitle=B\n").text, whole)
    }

    func testAPartEndsAtItsMarkAlsoAcrossTwoChunks() {
        XCTAssertTrue(PageInParts.ends(Data("a\n--".utf8), Array("-\n".utf8)))
        XCTAssertTrue(PageInParts.ends(Data(), Array("a\n---\n".utf8)))
        XCTAssertFalse(PageInParts.ends(Data(), Array("a---\n".utf8)))
    }
}
