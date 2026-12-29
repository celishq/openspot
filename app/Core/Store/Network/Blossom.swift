import Foundation

public struct Blossom: BlobServer {
    static let kind = 24242
    static let lifetime: TimeInterval = 300
    static let tries = 3
    static let brokenInTransit: [URLError.Code] = [.cannotParseResponse, .badServerResponse, .networkConnectionLost]

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    public let url: URL
    let wait: TimeInterval
    let pause: TimeInterval

    public init(url: URL, wait: TimeInterval = 120, pause: TimeInterval = 1) {
        self.url = url
        self.wait = wait
        self.pause = pause
    }

    private var host: String {
        url.host() ?? url.absoluteString
    }

    public func address(of sha256: String) -> URL {
        url.appendingPathComponent(sha256)
    }

    var uploads: URL {
        url.appendingPathComponent("upload")
    }

    public static func authorization(of hashes: [String], by key: AccountKey, at date: Date = Date()) throws -> String {
        let tags = [["t", "upload"]] + hashes.map { ["x", $0] } + [["expiration", String(Int(date.addingTimeInterval(lifetime).timeIntervalSince1970))]]
        let event = try NostrEvent.sign(kind: kind, tags: tags, content: "Upload a spot", by: key, at: date)
        return "Nostr " + Data(event.line.utf8).base64EncodedString()
    }

    public func has(_ sha256: String) async throws -> Bool {
        var request = URLRequest(url: address(of: sha256), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: wait)
        request.httpMethod = "HEAD"
        let (data, response) = try await load(request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return true
        case 404: return false
        default: throw ServerFault.unreachable("\(host) did not say whether it has \(sha256): \(Self.reason(of: response, data))")
        }
    }

    public func blob(_ sha256: String) async throws -> Data? {
        let request = URLRequest(url: address(of: sha256), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: wait)
        let (data, response) = try await load(request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 404: return nil
        default: throw ServerFault.unreachable("\(host) did not give the file \(sha256): \(Self.reason(of: response, data))")
        }
    }

    public func upload(_ blobs: [Data], by key: AccountKey) async throws {
        guard !blobs.isEmpty else { return }
        let authorization = try Self.authorization(of: blobs.map(FileHash.hex(of:)), by: key)
        for data in blobs {
            var request = URLRequest(url: uploads, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: wait)
            request.httpMethod = "PUT"
            request.setValue(authorization, forHTTPHeaderField: "Authorization")
            request.httpBody = data
            let (answer, response) = try await load(request)
            guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
                throw ServerFault.rejected(host: host, message: Self.reason(of: response, answer))
            }
            let kept = (try? JSONSerialization.jsonObject(with: answer) as? [String: Any])?["sha256"] as? String
            guard kept == FileHash.hex(of: data) else { throw ServerFault.other("\(host) kept another file than the one Openspot sent.") }
        }
    }

    private static func reason(of response: URLResponse, _ body: Data) -> String {
        let http = response as? HTTPURLResponse
        if let reason = http?.value(forHTTPHeaderField: "X-Reason"), !reason.isEmpty { return reason }
        let text = String(decoding: body.prefix(200), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "status \(http?.statusCode ?? 0)" : text
    }

    private func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        for _ in 1..<Self.tries {
            do {
                return try await answer(to: request)
            } catch let error as URLError where Self.brokenInTransit.contains(error.code) {
                try await Task.sleep(for: .seconds(pause))
            } catch {
                throw unreachable(error)
            }
        }
        do {
            return try await answer(to: request)
        } catch {
            throw unreachable(error)
        }
    }

    private func answer(to request: URLRequest) async throws -> (Data, URLResponse) {
        try await Self.session.data(for: request)
    }

    private func unreachable(_ error: any Error) -> ServerFault {
        .unreachable("\(host) cannot be reached: \(error.localizedDescription)")
    }
}
