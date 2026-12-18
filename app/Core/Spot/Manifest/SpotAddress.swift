import Foundation

public struct SpotAddress: Equatable, Hashable, Sendable {
    private struct Refusal: Decodable {
        let error: String
    }

    static let localHost = "localhost"
    static let folder = "spots"

    public let url: URL

    init?(text: String) {
        guard let url = URL(string: text), let host = url.host(), !host.isEmpty, url.user() == nil, url.password() == nil else { return nil }
        guard url.scheme == "https" || url.scheme == "http" && host == Self.localHost else { return nil }
        self.url = url
    }

    init?(server text: String) {
        guard !text.contains("://") else {
            self.init(text: text)
            return
        }
        let host = text.split(separator: "/").first.map { $0.split(separator: ":").first.map(String.init) ?? "" }
        self.init(text: (host == Self.localHost ? "http://" : "https://") + text)
    }

    static func isWritten(_ main: String) -> Bool {
        main.contains("://")
    }

    public var host: String {
        let host = url.host() ?? ""
        return url.port.map { "\(host):\($0)" } ?? host
    }

    public var deed: String {
        "Runs on \(host)"
    }

    public var spot: String? {
        let parts = url.pathComponents
        guard parts.count >= 3, parts[parts.count - 2] == Self.folder, url.pathExtension.isEmpty else { return nil }
        return parts.last
    }

    func spot(_ id: String) -> SpotAddress? {
        SpotAddress(text: url.appendingPathComponent(Self.folder).appendingPathComponent(id).absoluteString)
    }

    func refusal(status: Int, body: String) -> String {
        let why = (try? JSONDecoder().decode(Refusal.self, from: Data(body.utf8)))?.error ?? ""
        return why.isEmpty ? "\(host) answered \(status)." : why
    }

    func read(_ path: String, through fetch: Fetch) async throws -> String {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await fetch.answer(url.appendingPathComponent(path).absoluteString, method: "GET", headers: [:], body: nil, in: session) {
        case .answered(200, _, _, let body): return body
        case .answered(let status, _, _, let body): throw SpotError.failed(1, refusal(status: status, body: body))
        case .failed(_, let why): throw SpotError.failed(1, why)
        }
    }

    func manifest(from text: String, title: String? = nil) throws -> String {
        var lines = text.components(separatedBy: "\n")
        let quoted = { (value: String) in "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
        for (key, value) in [(Manifest.mainKey, url.absoluteString), ("title", title)] {
            guard let value else { continue }
            let top = lines.firstIndex { $0.trimmingCharacters(in: .whitespaces).hasPrefix("[") } ?? lines.endIndex
            if let index = lines[..<top].firstIndex(where: { $0.replacingOccurrences(of: " ", with: "").hasPrefix(key + "=") }) {
                lines[index] = "\(key) = \(quoted(value))"
            } else {
                lines.insert("\(key) = \(quoted(value))", at: 0)
            }
        }
        var written = lines.joined(separator: "\n")
        if !Manifest(text: written, folder: "\(spot ?? "spot").spot").uses.contains(SpotUse.network.rawValue) {
            written += "\n[\(Manifest.usesKey)]\n\(SpotUse.network.rawValue) = \"Runs on \(host).\"\n"
        }
        let manifest = Manifest(text: written, folder: "\(spot ?? "spot").spot")
        if let failure = manifest.failure { throw SpotError.failed(1, "The spot.toml of \(url.absoluteString) cannot load: \(failure)") }
        guard manifest.address == self else { throw SpotError.failed(1, "The spot.toml of \(url.absoluteString) cannot load.") }
        return written
    }
}
