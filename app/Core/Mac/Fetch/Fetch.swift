import Foundation

public struct Fetch: Sendable {
    public static let byteLimit = 2 << 20
    public static let mostLimit = 32 << 20
    private static let chunk = 64 << 10
    private static let split = Data("\n---\n".utf8)
    public static let use = SpotUseCall(name: "fetch", rule: CallRule(use: .network, used: "reached the network"))

    let configuration: URLSessionConfiguration
    let wait: TimeInterval
    public let choice: ServerChoice

    public init(configuration: URLSessionConfiguration = .ephemeral, wait: TimeInterval = 30, api: String = OpenspotServers.of().api) {
        self.init(configuration: configuration, wait: wait, choice: ServerChoice(api: api))
    }

    private init(configuration: URLSessionConfiguration, wait: TimeInterval, choice: ServerChoice) {
        self.configuration = configuration
        self.wait = wait
        self.choice = choice
    }

    func waiting(_ wait: TimeInterval) -> Fetch {
        Fetch(configuration: configuration, wait: wait, choice: choice)
    }

    func sharing(_ choice: ServerChoice) -> Fetch {
        Fetch(configuration: configuration, wait: wait, choice: choice)
    }

    public func session() -> URLSession {
        URLSession(configuration: configuration)
    }

    func answer(_ url: String, method: String, headers: [String: String], body: String?, in session: URLSession, limit: Int = byteLimit, authorize: Authorization? = nil, declared: URL? = nil, within reach: SiteReach = .anySite, soon: (@Sendable (String) -> Void)? = nil) async -> FetchAnswer {
        guard let address = URL(string: url), ["http", "https"].contains(address.scheme?.lowercased() ?? "") else {
            return .failed(.unavailable, "Openspot fetches only an http or https address: \(url).")
        }
        let bytes = body.map { Data($0.utf8) }
        var headers = headers
        do {
            if let authorize {
                headers = Self.headers(headers, signedWith: try await authorize.header(to: address, declared: declared, method: method, body: bytes))
            }
        } catch let refusal as AuthorizationRefusal {
            return .failed(Self.cause(of: refusal), refusal.reason)
        } catch {
            return .failed(.unavailable, SpotError.reason(of: error))
        }
        var request = URLRequest(url: address, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: wait)
        request.httpMethod = method.uppercased()
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        request.httpBody = bytes
        let sent = request
        return await withTaskGroup(of: FetchAnswer.self) { group in
            group.addTask { await read(sent, in: session, limit: limit, within: reach, soon: soon) }
            group.addTask {
                try? await Task.sleep(for: .seconds(wait))
                return .failed(.timeout, "\(address.host() ?? url) did not answer in \(Int(wait)) seconds.")
            }
            let first = await group.next() ?? .failed(.unavailable, "")
            group.cancelAll()
            return first
        }
    }

    private func read(_ request: URLRequest, in session: URLSession, limit: Int, within reach: SiteReach, soon: (@Sendable (String) -> Void)?) async -> FetchAnswer {
        let host = request.url?.host() ?? ""
        do {
            let (bytes, response) = try await session.bytes(for: request, delegate: SiteRedirects(within: reach))
            guard let response = response as? HTTPURLResponse else { return .failed(.unavailable, "\(host) did not answer over http.") }
            guard response.expectedContentLength <= limit else { return Self.overLimit(host, limit) }
            var body = Data()
            var chunk: [UInt8] = []
            chunk.reserveCapacity(Self.chunk)
            for try await byte in bytes {
                chunk.append(byte)
                if let soon, byte == Self.split.last, response.statusCode == 200, (body.suffix(Self.split.count) + chunk.suffix(Self.split.count)).suffix(Self.split.count) == Self.split {
                    body.append(contentsOf: chunk)
                    chunk.removeAll(keepingCapacity: true)
                    soon(String(decoding: body.dropLast(Self.split.count - 1), as: UTF8.self))
                    body = Data()
                    continue
                }
                guard chunk.count == Self.chunk else { continue }
                autoreleasepool { body.append(contentsOf: chunk) }
                chunk.removeAll(keepingCapacity: true)
                if body.count > limit { return Self.overLimit(host, limit) }
            }
            body.append(contentsOf: chunk)
            if body.count > limit { return Self.overLimit(host, limit) }
            let headers = response.allHeaderFields.reduce(into: [String: String]()) { kept, field in
                kept["\(field.key)".lowercased()] = "\(field.value)"
            }
            return .answered(status: response.statusCode, url: response.url?.absoluteString ?? "", headers: headers, body: String(decoding: body, as: UTF8.self))
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff].contains(error.code) {
            return .failed(.offline, "The Mac is offline, so Openspot cannot reach \(host).")
        } catch let error as URLError where error.code == .timedOut {
            return .failed(.timeout, "\(host) did not answer in \(Int(wait)) seconds.")
        } catch {
            return .failed(.unavailable, "\(host) cannot be reached: \(error.localizedDescription)")
        }
    }

    static func headers(_ headers: [String: String], signedWith header: String) -> [String: String] {
        var signed = headers.filter { $0.key.caseInsensitiveCompare(Authorization.header) != .orderedSame }
        signed[Authorization.header] = header
        return signed
    }

    private static func cause(of refusal: AuthorizationRefusal) -> FetchAnswer.Cause {
        switch refusal {
        case .notHttps, .undeclared: .refused
        case .noAccount: .noAccount
        }
    }

    private static func overLimit(_ host: String, _ limit: Int) -> FetchAnswer {
        .failed(.limit, "The answer of \(host) is over \(limit >> 20) MB, the most a fetch takes.")
    }
}
