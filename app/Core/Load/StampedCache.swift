import Foundation

final class StampedCache<Value>: @unchecked Sendable {
    private let limit: Int
    private let lock = NSLock()
    private var kept: [String: (stamp: [Int], value: Value)] = [:]

    init(limit: Int) {
        self.limit = limit
    }

    func value(of key: String, stamp: [Int], made make: () -> Value) -> Value {
        lock.withLock {
            if let found = kept[key], found.stamp == stamp { return found.value }
            let value = make()
            if kept.count >= limit { kept.removeAll() }
            kept[key] = (stamp, value)
            return value
        }
    }
}
