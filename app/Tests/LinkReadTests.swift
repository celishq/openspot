import XCTest
@testable import OpenspotCore

final class LinkReadTests: XCTestCase {
    private final class FakeLinks: MacLinks, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []
        var failure: Error?

        var asked: [String] { lock.withLock { kept } }

        func read(_ url: URL, wait: TimeInterval, icon: Bool) async throws -> LinkPage {
            lock.withLock { kept.append("\(url.absoluteString) \(Int(wait))\(icon ? " icon" : "")") }
            if let failure { throw failure }
            return LinkPage(url: url.absoluteString, title: "Every way to cook", icon: Data("icon of \(url.host() ?? "")".utf8), image: Data("image of \(url.path())".utf8))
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

    func testReadPrintsTheTitleAndKeepsTheIconOfTheSiteAndThePictureOfThePage() throws {
        let answer = try read(["https://www.youtube.com/watch?v=1"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.block?.value("url"), "https://www.youtube.com/watch?v=1")
        XCTAssertEqual(answer.block?.value("title"), "Every way to cook")
        XCTAssertEqual(try bytes(at: answer.block?.value("icon")), "icon of www.youtube.com")
        XCTAssertEqual(try bytes(at: answer.block?.value("image")), "image of /watch")
        XCTAssertEqual(links.asked, ["https://www.youtube.com/watch?v=1 10 icon"])
    }

    func testAReadPageAnswersFromTheCacheAndAnotherPageOfItsSiteFindsItsIconWithNoWait() throws {
        let first = try read(["https://www.youtube.com/watch?v=1"])
        let again = try read(["https://www.youtube.com/watch?v=1", "--wait", "3"])
        let other = try read(["https://www.youtube.com/watch?v=2", "--wait", "0"])

        XCTAssertEqual(again.block, first.block)
        XCTAssertEqual(other.block?.value("url"), "https://www.youtube.com/watch?v=2")
        XCTAssertNil(other.block?.value("title"))
        XCTAssertEqual(other.block?.value("icon"), first.block?.value("icon"))
        XCTAssertEqual(links.asked, ["https://www.youtube.com/watch?v=1 10 icon"])
    }

    func testAnotherPageOfAReadSiteAsksForItsPageButNotForTheIconAgain() throws {
        let first = try read(["https://www.youtube.com/watch?v=1"])
        let other = try read(["https://www.youtube.com/watch?v=2"])

        XCTAssertEqual(other.block?.value("title"), "Every way to cook")
        XCTAssertEqual(try bytes(at: other.block?.value("icon")), "icon of www.youtube.com")
        XCTAssertEqual(other.block?.value("icon"), first.block?.value("icon"))
        XCTAssertEqual(links.asked, ["https://www.youtube.com/watch?v=1 10 icon", "https://www.youtube.com/watch?v=2 10"])
    }

    func testNoWaitOnAnUnreadSitePrintsOnlyTheLinkAndAsksNothing() throws {
        let answer = try read(["https://example.com/a", "--wait", "0"])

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

    func testReadTakesOnlyAWebLink() throws {
        let answer = try read(["~/Downloads"])

        XCTAssertNotEqual(answer.code, 0)
        XCTAssertEqual(links.asked, [])
    }
}
