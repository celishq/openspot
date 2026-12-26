import XCTest
@testable import OpenspotCore

final class LinkPageTests: XCTestCase {
    private final class FakeWeb: LinkWeb, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []
        private var waited: [TimeInterval] = []
        private var time = Date(timeIntervalSince1970: 0)
        var takes: TimeInterval = 0
        var pages: [String: LinkPage] = [:]
        var heads: [String: PageHead] = [:]
        var favicon: Result<Data?, any Error> = .success(nil)

        var asked: [String] { lock.withLock { kept } }
        var waits: [TimeInterval] { lock.withLock { waited } }
        var now: Date { lock.withLock { time } }

        private func ask(_ url: URL, wait: TimeInterval) {
            lock.withLock {
                kept.append(url.absoluteString)
                waited.append(wait)
                time.addTimeInterval(takes)
                takes += 1
            }
        }

        func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage {
            ask(url, wait: wait)
            guard let page = pages[url.absoluteString] else { throw URLError(.timedOut) }
            return page
        }

        func head(of url: URL, wait: TimeInterval) async throws -> PageHead {
            guard let head = heads[url.absoluteString] else { throw URLError(.timedOut) }
            return head
        }

        func picture(at url: URL, wait: TimeInterval) async throws -> Data? {
            ask(url, wait: wait)
            return try favicon.get()
        }
    }

    private let web = FakeWeb()
    private let deep = "https://cooks.test/watch?v=1"
    private let home = "https://cooks.test/"
    private let small = Data("small".utf8)
    private let large = Data("large".utf8)

    private func read(_ link: String, icon: Bool = true) async throws -> LinkPage {
        try await LinkPage.read(try XCTUnwrap(URL(string: link)), from: web, wait: 10, icon: icon, now: { [web] in web.now })
    }

    func testTheTitleComesFromThePageAndTheIconFromTheHomePageOfItsSite() async throws {
        web.pages = [deep: LinkPage(title: "Soup", icon: small), home: LinkPage(title: "Cooks", icon: large)]
        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup", icon: large))
        XCTAssertEqual(web.asked, [deep, home])
    }

    func testAPageSaysItsSiteAndItsDescriptionWithOrWithoutItsIcon() async throws {
        web.pages = [deep: LinkPage(icon: small), home: LinkPage(title: "Cooks", icon: large)]
        web.heads = [deep: PageHead(title: "Soup", site: "Cooks", description: "A soup for cold days")]
        let page = try await read(deep)
        let bare = try await read(deep, icon: false)

        XCTAssertEqual(page, LinkPage(title: "Soup", icon: large, site: "Cooks", description: "A soup for cold days"))
        XCTAssertEqual(bare, LinkPage(title: "Soup", site: "Cooks", description: "A soup for cold days"))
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

    func testAPageThatCannotBeReadFailsAlsoWhenItsSiteHasAnIcon() async throws {
        web.pages = [home: LinkPage(title: "Cooks", icon: large)]
        web.favicon = .success(small)
        for icon in [true, false] {
            do {
                let page = try await read(deep, icon: icon)
                XCTFail("The read of a page that timed out gave \(page).")
            } catch let error as SpotError {
                XCTAssertTrue(error.reason.hasPrefix("Openspot cannot read cooks.test: "), error.reason)
            }
        }
        XCTAssertEqual(web.asked, [deep, deep])
    }

    func testEachStepOfAReadTakesWhatIsLeftOfItsOneWait() async throws {
        web.pages = [deep: LinkPage(title: "Soup"), home: LinkPage(title: "Cooks")]
        web.favicon = .success(small)
        web.takes = 4

        let page = try await read(deep)

        XCTAssertEqual(page.icon, small)
        XCTAssertEqual(web.waits, [10, 6, 1])
    }

    func testAReadWhoseWaitIsOverAsksForNothingMore() async throws {
        web.pages = [deep: LinkPage(title: "Soup")]
        web.takes = 11

        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup"))
        XCTAssertEqual(web.asked, [deep])
    }

    func testAPageWithATitleNeedsNoIcon() async throws {
        web.pages = [deep: LinkPage(title: "Soup")]
        web.favicon = .failure(URLError(.cannotFindHost))
        let page = try await read(deep)

        XCTAssertEqual(page, LinkPage(title: "Soup"))
    }
}
