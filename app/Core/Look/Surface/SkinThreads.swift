import Foundation
import Synchronization

enum SkinThreads {
    static func map<Part: Sendable>(_ count: Int, _ work: @Sendable (Int) -> Part) -> [Part] {
        let parts = Mutex([Part?](repeating: nil, count: count))
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let part = work(index)
            parts.withLock { $0[index] = part }
        }
        return parts.withLock { $0.compactMap { $0 } }
    }
}
