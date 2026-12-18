import Foundation

public struct RemoteSpot: Equatable, Hashable, Sendable {
    public let server: Server
    public let id: String

    init?(url: URL) {
        let parts = url.pathComponents
        guard parts.count >= 3, parts[parts.count - 2] == Server.spotsPath, url.pathExtension.isEmpty else { return nil }
        guard let server = Server(url: url.deletingLastPathComponent().deletingLastPathComponent()) else { return nil }
        self.server = server
        id = url.lastPathComponent
    }

    init?(text: String) throws {
        guard text.contains("://") else { return nil }
        guard let url = URL(string: text), let spot = Self(url: url) else {
            throw SpotError.fault("\(Manifest.fileName): \(Manifest.mainKey) takes an https address, or http on localhost, such as main = \"https://example.com/spots/cities\", and got \(text).")
        }
        self = spot
    }

    public var url: URL {
        server.url.appendingPathComponent(Server.spotsPath).appendingPathComponent(id)
    }

    public var host: String {
        server.host
    }

    func manifestText(through fetch: Fetch, signingTo hosts: Set<AuthorizedHost>, as account: AccountStore?) async throws -> String {
        try await server.read("\(Server.spotsPath)/\(id)/\(Manifest.fileName)", through: fetch, signingTo: hosts, as: account)
    }

    func write(as name: String, titled title: String?, in work: URL, through fetch: Fetch, signingTo hosts: Set<AuthorizedHost>, as account: AccountStore?) async throws {
        let text = try Manifest.text(try await manifestText(through: fetch, signingTo: hosts, as: account), of: self, title: title)
        let spot = work.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)
        try text.write(to: spot.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
    }

    public var deed: String {
        "Runs on \(host)"
    }
}
