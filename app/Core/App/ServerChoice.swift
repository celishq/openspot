import Foundation
import Synchronization

public final class ServerChoice: Sendable {
    private let chosen: Mutex<ServerOffer>

    public init(build: ServerOffer) {
        chosen = Mutex(build)
    }

    public var servers: ServerOffer {
        chosen.withLock { $0 }
    }

    public func take(_ offer: ServerOffer) {
        chosen.withLock { $0 = offer }
    }
}
