import Foundation
import Synchronization

final class KnownReleases: Sendable {
    static let limit = 200

    private let kept = Mutex<[String: StoreRelease]>([:])

    subscript(event: String) -> StoreRelease? {
        kept.withLock { $0[event] }
    }

    func add(_ releases: [StoreRelease]) {
        kept.withLock { kept in
            if kept.count + releases.count > Self.limit { kept = [:] }
            for release in releases.prefix(Self.limit) { kept[release.id] = release }
        }
    }
}
