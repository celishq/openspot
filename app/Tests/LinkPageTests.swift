import XCTest
@testable import OpenspotCore

final class LinkPageTests: XCTestCase {
    private final class FakeWeb: LinkWeb, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []
        var pages: [String: LinkPage] = [:]
        var favicon: Result<Data?, any Error> = .success(nil)

        var asked: [String] { lock.withLock { kept } }

        func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage {
            lock.withLock { kept.append(url.absoluteString) }
            guard let page = pages[url.absoluteString] else { throw URLError(.timedOut) }
            return page
        }

        func picture(at url: URL, wait: TimeInterval) async throws -> Data? {
            lock.withLock { kept.append(url.absoluteString) }
            return try favicon.get()
        }
    }

    private let web = FakeWeb()
    private let deep = "https://cooks.test/watch?v=1"
    private let home = "https://cooks.test/"
    private let small = Data("small".utf8)
    private let large = Data("large".utf8)

    private func read(_ link: String, icon: Bool = true) async throws -> LinkPage {
        try await LinkPage.read(try XCTUnwrap(URL(string: link)), from: web, wait: 1, icon: icon)
    }

    func testTheTitleComesFromThePageAndTheIconFromTheHomePageOfItsSite() async throws {
        web.pages = [deep: LinkPage(title: "Soup", icon: small), home: LinkPage(title: "Cooks", icon: large)]
        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup", icon: large))
        XCTAssertEqual(web.asked, [deep, home])
    }

    func testAHomePageWithNoIconLeavesTheIconOfThePage() async throws {
        web.pages = [deep: LinkPage(title: "Soup", icon: small), home: LinkPage(title: "Cooks")]
        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup", icon: small))
    }

    func testASiteWhosePagesNameNoIconGivesItsFavicon() async throws {
        web.pages = [deep: LinkPage(title: "Soup")]
        web.favicon = .success(small)
        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup", icon: small))
        XCTAssertEqual(web.asked, [deep, home, "https://cooks.test/favicon.ico"])
    }

    func testAReadWithNoIconAsksOnlyForThePage() async throws {
        web.pages = [deep: LinkPage(title: "Soup", icon: small)]
        let page = try await read(deep, icon: false)

        XCTAssertEqual(page, LinkPage(title: "Soup"))
        XCTAssertEqual(web.asked, [deep])
    }

    func testAHomePageIsReadOnce() async throws {
        web.pages = [home: LinkPage(title: "Cooks", icon: large)]
        let page = try await read(home)

        XCTAssertEqual(page, LinkPage(title: "Cooks", icon: large))
        XCTAssertEqual(web.asked, [home])
    }

    func testASiteThatCannotBeReachedSaysSo() async throws {
        web.favicon = .failure(URLError(.cannotFindHost))
        do {
            _ = try await read(deep)
            XCTFail("The read of an unreachable site did not fail.")
        } catch let error as SpotError {
            XCTAssertTrue(error.reason.hasPrefix("Openspot cannot read cooks.test: "), error.reason)
        }
    }

    func testAPageWithATitleNeedsNoIcon() async throws {
        web.pages = [deep: LinkPage(title: "Soup")]
        web.favicon = .failure(URLError(.cannotFindHost))
        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup"))
    }
}
