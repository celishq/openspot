import Synchronization
import XCTest
@testable import OpenspotCore

final class FakeWeb: URLProtocol, @unchecked Sendable {
    struct Answer: Sendable {
        let status: Int
        let body: Data
        let headers: [String: String]
        var rest: Data?
    }

    static let answers = Mutex<[String: Answer]>([:])
    private struct Held: @unchecked Sendable {
        let load: FakeWeb
        let loop = CFRunLoopGetCurrent()
    }

    private static let held = Mutex<[String: Held]>([:])
    static let asked = Mutex<[URLRequest]>([])

    static var configuration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeWeb.self]
        return configuration
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.asked.withLock { $0.append(request) }
        guard let url = request.url, let answer = Self.answers.withLock({ $0[url.absoluteString] }) else { return }
        guard answer.status > 0 else { return client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)) ?? () }
        let response = HTTPURLResponse(url: url, statusCode: answer.status, httpVersion: "HTTP/1.1", headerFields: answer.headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: answer.body)
        guard answer.rest == nil else {
            let held = Held(load: self)
            return Self.held.withLock { $0[url.absoluteString] = held }
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    static func finish(_ url: String) {
        guard let held = held.withLock({ $0.removeValue(forKey: url) }), let rest = answers.withLock({ $0[url]?.rest }) else { return }
        CFRunLoopPerformBlock(held.loop, CFRunLoopMode.commonModes.rawValue) {
            held.load.client?.urlProtocol(held.load, didLoad: rest)
            held.load.client?.urlProtocolDidFinishLoading(held.load)
        }
        CFRunLoopWakeUp(held.loop)
    }

    override func stopLoading() {}
}
