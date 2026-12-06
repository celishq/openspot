import Foundation

final class OpenedLinks: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [URL] = []

    var links: [URL] {
        lock.withLock { kept }
    }

    func add(_ link: URL) -> Bool {
        lock.withLock { kept.append(link) }
        return true
    }
}
