import Foundation

final class RedirectingWeb: URLProtocol, @unchecked Sendable {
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
