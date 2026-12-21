import Foundation
import Synchronization

public final class ServerChoice: Sendable {
    public let build: ServerOffer
    private let chosen: Mutex<ServerOffer>

    public init(build: ServerOffer) {
        self.build = build
        chosen = Mutex(build)
    }

    public var servers: ServerOffer {
        chosen.withLock { $0 }
    }

    public func take(_ config: Config) {
        let next = build.chosen(in: config)
        chosen.withLock { $0 = next }
    }
}
