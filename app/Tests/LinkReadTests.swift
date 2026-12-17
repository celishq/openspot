import XCTest
@testable import OpenspotCore

final class LinkReadTests: XCTestCase {
    private final class FakeLinks: MacLinks, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []
        var failure: Error?
        var landing: String?

        var asked: [String] { lock.withLock { kept } }

        func read(_ url: URL, wait: TimeInterval, icon: Bool) async throws -> LinkPage {
            lock.withLock { kept.append("\(url.absoluteString) \(Int(wait))\(icon ? " icon" : "")") }
            if let failure { throw failure }
            return LinkPage(url: landing ?? url.absoluteString, title: "Every way to cook", icon: Data("icon of \(url.host() ?? "")".utf8))
        }
    }

    private var client: TestClient!
    private var socket: CommandSocket?
    private let links = FakeLinks()

    override func setUpWithError() throws {
        client = try TestClient()
        socket = CommandSocket(folder: client.config, api: CommandAPI(mac: Mac(links: links), places: .test(["OPENSPOT_CONFIG": client.config.path])))
    }

    override func tearDownWithError() throws {
        socket?.close()
        client.remove()
    }

    private func read(_ arguments: [String]) throws -> (block: TextBlock?, errors: String, code: Int32) {
        let answer = try client.run(["link", "read"] + arguments)
        return (TextBlock.blocks(in: answer.output).first, answer.errors, answer.code)
    }

    private func bytes(at path: String?) throws -> String {
        String(decoding: try Data(contentsOf: URL(fileURLWithPath: try XCTUnwrap(path))), as: UTF8.self)
    }

    func testReadPrintsTheTitleAndKeepsTheIconOfTheSite() throws {
        let answer = try read(["https://www.cooks.test/watch?v=1"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.block?.value("url"), "https://www.cooks.test/watch?v=1")
        XCTAssertEqual(answer.block?.value("title"), "Every way to cook")
        XCTAssertEqual(try bytes(at: answer.block?.value("icon")), "icon of www.cooks.test")
        XCTAssertEqual(links.asked, ["https://www.cooks.test/watch?v=1 10 icon"])
    }

    func testAReadPageAnswersFromTheCacheAndAnotherPageOfItsSiteFindsItsIconInTheCache() throws {
        let first = try read(["https://www.cooks.test/watch?v=1"])
        let again = try read(["--wait", "3", "https://www.cooks.test/watch?v=1"])
        let other = try read(["--cached", "https://www.cooks.test/watch?v=2"])

        XCTAssertEqual(again.block, first.block)
        XCTAssertEqual(other.block?.value("url"), "https://www.cooks.test/watch?v=2")
        XCTAssertNil(other.block?.value("title"))
        XCTAssertEqual(other.block?.value("icon"), first.block?.value("icon"))
        XCTAssertEqual(links.asked, ["https://www.cooks.test/watch?v=1 10 icon"])
    }

    func testAnotherPageOfAReadSiteAsksForItsPageButNotForTheIconAgain() throws {
        let first = try read(["https://www.cooks.test/watch?v=1"])
        let other = try read(["https://www.cooks.test/watch?v=2"])

        XCTAssertEqual(other.block?.value("title"), "Every way to cook")
        XCTAssertEqual(try bytes(at: other.block?.value("icon")), "icon of www.cooks.test")
        XCTAssertEqual(other.block?.value("icon"), first.block?.value("icon"))
        XCTAssertEqual(links.asked, ["https://www.cooks.test/watch?v=1 10 icon", "https://www.cooks.test/watch?v=2 10"])
    }

    func testCachedOnAnUnreadSitePrintsOnlyTheLinkAndAsksNothing() throws {
        let answer = try read(["--cached", "https://example.com/a"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.block?.fields, [.init(key: "url", value: "https://example.com/a")])
        XCTAssertEqual(links.asked, [])
    }

    func testAFailedReadSaysWhyAndKeepsNothingSoTheNextReadAsksAgain() throws {
        links.failure = SpotError.fault("example.com did not answer in 10 seconds.")
        let failed = try read(["https://example.com/a"])
        links.failure = nil
        let next = try read(["https://example.com/a"])

        XCTAssertEqual(failed.code, 1)
        XCTAssertTrue(failed.errors.contains("example.com did not answer in 10 seconds."), failed.errors)
        XCTAssertEqual(next.block?.value("title"), "Every way to cook")
        XCTAssertEqual(links.asked.count, 2)
    }

    func testReadPrintsABlockForEachLinkInTheOrderGiven() throws {
        let answer = try client.run(["link", "read", "https://b.test/2", "https://a.test/1"])
        let blocks = TextBlock.blocks(in: answer.output)

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(blocks.map { $0.value("url") }, ["https://b.test/2", "https://a.test/1"])
        XCTAssertEqual(try blocks.map { try bytes(at: $0.value("icon")) }, ["icon of b.test", "icon of a.test"])
    }

    func testABatchWithALinkThatFailsPrintsTheOthersAndSaysWhy() throws {
        links.failure = SpotError.fault("Openspot cannot read down.test: A server with the specified hostname could not be found.")
        let answer = try client.run(["link", "read", "--cached", "https://a.test/1", "https://down.test/a"])
        let failed = try client.run(["link", "read", "https://down.test/a", "https://down.test/b"])

        XCTAssertEqual(answer.code, 0)
        XCTAssertEqual(TextBlock.blocks(in: answer.output).map { $0.value("url") }, ["https://a.test/1", "https://down.test/a"])
        XCTAssertEqual(failed.code, 1)
        XCTAssertEqual(TextBlock.blocks(in: failed.output).map { $0.fields.map(\.key) }, [["url"], ["url"]])
        XCTAssertEqual(failed.errors, String(repeating: "Openspot cannot read down.test: A server with the specified hostname could not be found.\n", count: 2))
    }

    func testAKnownServiceAnswersWithItsLogoAndAsksNoSiteForAnIcon() throws {
        let cached = try read(["--cached", "https://docs.google.com/spreadsheets/d/1"])
        XCTAssertEqual(cached.block?.value("icon"), "logo:google-sheets")
        XCTAssertEqual(links.asked, [])

        let answer = try read(["https://github.com/a/b"])
        XCTAssertEqual(answer.block?.value("title"), "Every way to cook")
        XCTAssertEqual(answer.block?.value("icon"), "logo:github")
        XCTAssertEqual(links.asked, ["https://github.com/a/b 10"])
    }

    func testALinkThatRedirectsAnswersWithTheLinkAskedFor() throws {
        let link = "https://docs.google.com/spreadsheets/d/1"
        links.landing = "https://accounts.google.com/signin"
        let fresh = try read([link])
        let cached = try read(["--cached", link])

        XCTAssertEqual(fresh.block?.value("url"), link)
        XCTAssertEqual(cached.block, fresh.block)
        XCTAssertEqual(cached.block?.value("icon"), "logo:google-sheets")
    }

    func testAPageKeptUnderItsLandingLinkAnswersWithTheLinkAskedFor() throws {
        let link = try XCTUnwrap(URL(string: "https://docs.google.com/spreadsheets/d/1"))
        let cache = LinkCache(folder: CappedFolder(url: client.config.appendingPathComponent("kept"), limit: LinkCache.byteLimit))
        let kept = LinkPage(url: "https://accounts.google.com/signin", title: "Google Sheets").block(icon: nil)
        try cache.folder.write(Data(kept.text.utf8), to: cache.folder.file(of: link.absoluteString, kind: "page"))

        XCTAssertEqual(cache.answer(for: link)?.value("url"), link.absoluteString)
        XCTAssertEqual(cache.answer(for: link)?.value("title"), "Google Sheets")
    }

    func testReadTakesOnlyAWebLink() throws {
        let answer = try read(["~/Downloads"])

        XCTAssertNotEqual(answer.code, 0)
        XCTAssertEqual(links.asked, [])
    }
}
