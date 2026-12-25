import XCTest
@testable import OpenspotCore

final class RssSpotTests: RepoSpotsCase {
    private let essays = "https://essays.test/feed.xml"
    private let news = "https://news.test/feed.xml"

    private func withFeeds(_ feeds: [String], _ body: (URL, Spot) async throws -> Void) async throws {
        let rss = try spot(named: "RSS")
        try await withPrivateHome { folder in
            let f = folder.path
            try """
            #!/bin/sh
            case "$1 $2" in
              'cache get') cat '\(f)/cache-'"$3" 2>/dev/null ;;
              'cache set') cat > '\(f)/cache-'"$3" ;;
              *) \(Self.fakeOpenspot(in: folder)) ;;
            esac
            """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
            try """
            #!/bin/sh
            for a; do url=$a; done
            host=${url#*://}
            cat "\(f)/${host%%/*}.xml" 2>/dev/null || exit 22
            """.writeScript(to: folder.appendingPathComponent("tools/curl"))
            try await TestSettings.with(["feeds": feeds.joined(separator: "\n")]) {
                try await body(folder, rss)
            }
        }
    }

    private func publish(_ posts: [(title: String, date: Date?)], as host: String, in folder: URL) throws {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        let items = posts.map { post in
            "<item><title>\(post.title)</title><link>https://\(host)/\(post.title.lowercased())</link>\(post.date.map { "<pubDate>\(format.string(from: $0))</pubDate>" } ?? "")</item>"
        }
        try "<rss><channel><title>\(host)</title>\(items.joined())</channel></rss>".write(to: folder.appendingPathComponent("\(host).xml"), atomically: true, encoding: .utf8)
    }

    private func gather(_ rss: Spot) async throws {
        try await rss.perform("openspot.cache.items", timeout: 60)
    }

    private func press(_ item: SpotItem, of rss: Spot) async throws {
        let link = try XCTUnwrap(item.fields.first { $0.key == "data.link" }?.value)
        try await rss.perform("press", input: "input.openspot.item=\(item.run)\ninput.openspot.item.data.link=\(link)\n", timeout: 60)
    }

    func testPostsWithNoDateComeLastInTheOrderOfTheirFeed() async throws {
        try await withFeeds([essays, news]) { folder, rss in
            try publish([("Superlinear", nil), ("Greatwork", nil), ("Alien", nil)], as: "essays.test", in: folder)
            try publish([("Older", Date(timeIntervalSinceNow: -7300)), ("Newer", Date(timeIntervalSinceNow: -3700))], as: "news.test", in: folder)
            try await gather(rss)

            let items = try await rss.items(timeout: 60).items

            XCTAssertEqual(items.map(\.title), ["Newer", "Older", "Superlinear", "Greatwork", "Alien"])
            XCTAssertEqual(items.map(\.subtitle), ["news.test · 1h ago", "news.test · 2h ago", "essays.test", "essays.test", "essays.test"])
        }
    }

    func testALinkWithACommaIsOneFeed() async throws {
        let tagged = "https://news.test/feed.xml?tags=a,b"
        try await withFeeds([tagged]) { folder, rss in
            try publish([("One", nil)], as: "news.test", in: folder)
            let real = folder.appendingPathComponent("tools/real-curl")
            try FileManager.default.moveItem(at: folder.appendingPathComponent("tools/curl"), to: real)
            try "#!/bin/sh\nfor a; do url=$a; done\necho \"$url\" >> '\(folder.path)/asked'\nexec '\(real.path)' \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/curl"))

            try await gather(rss)

            XCTAssertEqual(try self.read("asked", in: folder), tagged + "\n")
        }
    }

    func testAFeedThatFailsSaysWhyUntilItIsReadAgain() async throws {
        try await withFeeds([essays, news]) { folder, rss in
            try "#!/bin/sh\nfor a; do url=$a; done\nhost=${url#*://}\nhost=${host%%/*}\ncat \"\(folder.path)/$host.xml\" 2>/dev/null || { echo \"curl: (6) Could not resolve host: $host\" >&2; exit 6; }\n".writeScript(to: folder.appendingPathComponent("tools/curl"))
            try await gather(rss)
            let none = try await rss.items(timeout: 60)
            try publish([("One", nil)], as: "essays.test", in: folder)
            try await gather(rss)
            let some = try await rss.items(timeout: 60)
            try "no feed".write(to: folder.appendingPathComponent("news.test.xml"), atomically: true, encoding: .utf8)
            try await gather(rss)
            let odd = try await rss.items(timeout: 60)
            try publish([("Two", nil)], as: "news.test", in: folder)
            try await gather(rss)
            let all = try await rss.items(timeout: 60)

            XCTAssertEqual(none.root?.value("detail"), "No posts")
            XCTAssertEqual(none.items.map(\.title), ["Can’t read essays.test", "Can’t read news.test"])
            XCTAssertEqual(none.items.map(\.subtitle), ["Could not resolve host: essays.test", "Could not resolve host: news.test"])
            XCTAssertEqual(some.root?.value("detail"), "1 unread")
            XCTAssertEqual(some.items.map(\.title), ["One", "Can’t read news.test"])
            XCTAssertEqual(odd.items.last?.subtitle, "This link is not an RSS or Atom feed.")
            XCTAssertEqual(all.items.map(\.title), ["One", "Two"])
        }
    }

    func testAPostOlderThanAWeekShowsItsDate() async throws {
        try await withFeeds([news]) { folder, rss in
            var day = DateComponents(year: 2023, month: 10, day: 12, hour: 12)
            day.calendar = Calendar(identifier: .gregorian)
            try publish([("Recent", Date(timeIntervalSinceNow: -3 * 86400 - 60)), ("Old", day.date)], as: "news.test", in: folder)
            try await gather(rss)

            let items = try await rss.items(timeout: 60).items

            XCTAssertEqual(items.map(\.subtitle), ["news.test · 3d ago", "news.test · Oct 2023"])
        }
    }

    func testAPostWithNoDateThatComesLaterSaysWhenItWasFound() async throws {
        try await withFeeds([essays]) { folder, rss in
            try publish([("First", nil)], as: "essays.test", in: folder)
            try await gather(rss)
            try publish([("Second", nil), ("First", nil)], as: "essays.test", in: folder)
            try await gather(rss)
            let once = try await rss.items(timeout: 60).items
            try await gather(rss)
            let again = try await rss.items(timeout: 60).items

            XCTAssertEqual(once.map(\.title), ["Second", "First"])
            XCTAssertTrue(once[0].subtitle?.hasPrefix("essays.test · Found ") == true, once[0].subtitle ?? "")
            XCTAssertEqual(once[1].subtitle, "essays.test")
            XCTAssertEqual(again.map(\.subtitle), once.map(\.subtitle))
        }
    }

    func testAnOpenedPostIsReadAndTheCountFalls() async throws {
        try await withFeeds([essays]) { folder, rss in
            try publish([("One", nil), ("Two", nil)], as: "essays.test", in: folder)
            try await gather(rss)
            let before = try await rss.items(timeout: 60)
            try await press(before.items[0], of: rss)
            let after = try await rss.items(timeout: 60)

            XCTAssertEqual(before.root?.value("detail"), "2 unread")
            XCTAssertEqual(before.items.map { $0.dot != nil }, [true, true])
            XCTAssertEqual(try self.read("opened", in: folder), "https://essays.test/one\n")
            XCTAssertEqual(after.root?.value("detail"), "1 unread")
            XCTAssertEqual(after.items.map { $0.dot != nil }, [false, true])
            XCTAssertEqual(after.items.map(\.title), ["One", "Two"])
        }
    }

    func testMarkAllAsReadLeavesNothingUnreadUntilANewPostComes() async throws {
        try await withFeeds([essays]) { folder, rss in
            try publish([("One", nil), ("Two", nil)], as: "essays.test", in: folder)
            try await gather(rss)
            let before = try await rss.items(timeout: 60)
            try await rss.perform("read-all", timeout: 60)
            let after = try await rss.items(timeout: 60)
            try publish([("Three", nil), ("One", nil), ("Two", nil)], as: "essays.test", in: folder)
            try await gather(rss)
            let later = try await rss.items(timeout: 60)

            XCTAssertEqual(before.part("read-all")?.title, "Mark all 2 as read")
            XCTAssertEqual(after.root?.value("detail"), "All read")
            XCTAssertNil(after.part("read-all"))
            XCTAssertEqual(later.root?.value("detail"), "1 unread")
            XCTAssertEqual(later.items.filter { $0.dot != nil }.map(\.title), ["Three"])
        }
    }

    func testNewFeedAsksOnItsOwnPageAndKeepsOnlyAFeed() async throws {
        try await withFeeds([]) { folder, rss in
            try publish([("One", nil)], as: "essays.test", in: folder)
            let new = try await self.action("new", of: rss)
            let (form, page) = try await self.pushedForm(new, of: rss, item: nil, in: folder)

            XCTAssertEqual(new.title, "New feed")
            XCTAssertEqual(new.key?.text, "cmd+n")
            XCTAssertEqual(form.title, "New feed")

            let bad = try await Self.answer(of: rss, "new", input: "input.openspot.route=\(page)\ninput.url=nothing.test\n")
            XCTAssertTrue(bad.isForm)
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("setting-feeds").path))

            try await rss.perform("new", input: "input.openspot.route=\(page)\ninput.url=\(self.essays)\n", timeout: 60)
            XCTAssertEqual(try self.read("setting-feeds", in: folder), self.essays)
            XCTAssertTrue(try self.read("routes", in: folder).hasSuffix("route back\n"))
        }
    }
}
