import Foundation

final class Acts: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String] = []

    var all: [String] { lock.withLock { kept } }

    func keep(_ act: String) {
        lock.withLock { kept.append(act) }
    }
}
