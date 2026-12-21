import Foundation
import Synchronization

public final class ServerChoice: Sendable {
    public let build: OpenspotServers
    private let chosen: Mutex<OpenspotServers>

    public init(build: OpenspotServers) {
        self.build = build
        chosen = Mutex(build)
    }

    public var servers: OpenspotServers {
        chosen.withLock { $0 }
    }

    public func take(_ config: Config) {
        let next = build.chosen(in: config)
        chosen.withLock { $0 = next }
    }
}
