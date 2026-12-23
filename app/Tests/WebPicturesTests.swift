import XCTest
@testable import OpenspotCore

final class WebPicturesTests: XCTestCase {
    private final class Fetches: @unchecked Sendable {
        private let lock = NSLock()
        private var urls: [URL] = []

        func add(_ url: URL) {
            lock.withLock { urls.append(url) }
        }

        var count: Int {
            lock.withLock { urls.count }
        }
    }

    private struct Failure: Error {}

    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder().appendingPathComponent("pictures")
    }

    private final class Redirect: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var asked: [String] = []
        private static let lock = NSLock()

        static func hosts() -> [String] {
            lock.withLock { asked }
        }

        static func forget() {
            lock.withLock { asked = [] }
        }

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}

        override func startLoading() {
            guard let url = request.url, let host = url.host() else { return }
            Self.lock.withLock { Self.asked.append(host) }
            let next = url.lastPathComponent == "far.png" ? "evil.example" : "cdn.example.com"
            if host == "img.example.com" {
                let target = URL(string: "https://\(next)/p.png")!
                let answer = HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: ["Location": target.absoluteString])!
                client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: answer)
                client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
            } else {
                client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "image/png"])!, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data("png".utf8))
            }
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    func testAPictureLimitedToItsSitesFollowsNoRedirectToAnotherSite() async throws {
        Redirect.forget()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Redirect.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let sites = ["img.example.com", "cdn.example.com"]
        let limited = { (name: String) in URL(string: WebPictures.limited("https://img.example.com/\(name).png", to: sites))! }

        let near = try await WebPictures.download(limited("near"), in: session)
        let far = try? await WebPictures.download(limited("far"), in: session)

        XCTAssertEqual(near, Data("png".utf8))
        XCTAssertNil(far)
        XCTAssertEqual(Redirect.hosts(), ["img.example.com", "cdn.example.com", "img.example.com"])
        XCTAssertEqual((limited("near").absoluteString as NSString).pathExtension, "png")

        _ = try await WebPictures.download(URL(string: "https://img.example.com/far.png")!, in: session)
        XCTAssertEqual(Redirect.hosts().last, "evil.example")
    }

    func testAPictureOnTheWebIsFetchedOnceAndKept() async throws {
        let fetches = Fetches()
        let pictures = WebPictures(folder: folder) { url in
            fetches.add(url)
            return Data("png".utf8)
        }

        let fetched = await pictures.path(of: "https://example.com/a.png?s=64")
        let second = await pictures.path(of: "https://example.com/a.png?s=64")
        let first = try XCTUnwrap(fetched)

        XCTAssertEqual(second, first)
        XCTAssertEqual(fetches.count, 1)
        XCTAssertTrue(first.hasPrefix(folder.path))
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: first)), Data("png".utf8))
    }

    func testTheKeptPicturesStayUnderTheirLimitAndTheNewestStays() async throws {
        let pictures = WebPictures(folder: folder, limit: 10) { _ in Data("123456".utf8) }

        for name in ["a", "b", "c"] { _ = await pictures.path(of: "https://example.com/\(name).png") }
        let newest = await pictures.path(of: "https://example.com/c.png")

        let sizes = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])
            .map { try $0.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 }
        XCTAssertLessThanOrEqual(sizes.reduce(0, +), 10)
        XCTAssertTrue(FileManager.default.fileExists(atPath: try XCTUnwrap(newest)))
    }

    func testAnOutputNamesItsPicturesOnTheWebForARenderToFetch() {
        let frame = "text=a\nicon=https://example.com/a.png\n\nfield=c\ntype=choice\n\noption=x\nparent=c\nicon=https://example.com/x.png\n\ntext=b\nicon=wifi\n"

        XCTAssertEqual(WebPictures.named(in: frame), ["https://example.com/a.png", "https://example.com/x.png"])
    }

    func testAPathStaysAndAFailedOrTooLargeFetchKeepsNothing() async throws {
        let failing = WebPictures(folder: folder) { _ in throw Failure() }
        let large = WebPictures(folder: folder) { _ in Data(count: WebPictures.byteLimit + 1) }

        let path = await failing.path(of: "/tmp/a.png")
        let failed = await failing.path(of: "https://example.com/a.png")
        let tooLarge = await large.path(of: "https://example.com/b.png")

        XCTAssertEqual(path, "/tmp/a.png")
        XCTAssertNil(failed)
        XCTAssertNil(tooLarge)
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [], [])
    }
}
