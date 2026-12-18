import Foundation

public struct RemoteSpot: Equatable, Hashable, Sendable {
    public let server: Server
    public let id: String

    init?(url: URL) {
        let parts = url.pathComponents
        guard parts.count >= 3, parts[parts.count - 2] == Server.folder, url.pathExtension.isEmpty else { return nil }
        guard let server = Server(url: url.deletingLastPathComponent().deletingLastPathComponent()) else { return nil }
        self.server = server
        id = url.lastPathComponent
    }

    init?(text: String) {
        guard text.contains("://"), let url = URL(string: text) else { return nil }
        self.init(url: url)
    }

    static func isWritten(_ main: String) -> Bool {
        main.contains("://")
    }

    public var url: URL {
        server.url.appendingPathComponent(Server.folder).appendingPathComponent(id)
    }

    public var host: String {
        server.host
    }

    public var deed: String {
        "Runs on \(host)"
    }
}
