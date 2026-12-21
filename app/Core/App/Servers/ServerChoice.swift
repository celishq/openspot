import Foundation
import Synchronization

public final class ServerChoice: Sendable {
    private let chosen: Mutex<String>

    public init(api: String) {
        chosen = Mutex(api)
    }

    public var api: String {
        chosen.withLock { $0 }
    }

    public func take(api: String) {
        chosen.withLock { $0 = api }
    }

    var hasLocalAPI: Bool {
        URL(string: api).flatMap(ServerAddress.init(url:)).map { ServerAddress.isLocal($0.text) } ?? false
    }

    func reached(_ url: URL) -> URL {
        let address = url.absoluteString
        let production = OpenspotServers.production.api
        guard address.hasPrefix(production + "/"), let reached = URL(string: api + address.dropFirst(production.count)) else { return url }
        return reached
    }
}
