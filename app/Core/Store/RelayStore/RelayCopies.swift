import Foundation
import Synchronization

final class RelayCopies: Sendable {
    private let running = Mutex<[URL: Task<Void, Error>]>([:])
    private let failures = Mutex<[URL: ServerFault]>([:])
    let ended = Pulse()

    func isRunning(_ copy: RelayCopy) -> Bool {
        running.withLock { $0[copy.folder] != nil }
    }

    func readState(of copy: RelayCopy) -> RelayCopyState {
        if let failure = failures.withLock({ $0[copy.folder] }) { return .failed(failure) }
        return copy.read().map { .kept($0.checked) } ?? .missing
    }

    func refresh(_ copy: RelayCopy, network: StoreNetwork?, now: Date, within limit: TimeInterval) async throws {
        let task = running.withLock { running in
            if let task = running[copy.folder] { return task }
            let task = Task { [self] in
                defer { end(copy) }
                do {
                    guard let network else { throw ServerFault.noNetwork }
                    try await copy.refresh(network: network, now: now, within: limit)
                    failures.withLock { _ = $0.removeValue(forKey: copy.folder) }
                } catch {
                    failures.withLock { $0[copy.folder] = ServerFault(error) }
                    throw error
                }
            }
            running[copy.folder] = task
            return task
        }
        try await task.value
    }

    private func end(_ copy: RelayCopy) {
        running.withLock { _ = $0.removeValue(forKey: copy.folder) }
        ended.beat()
    }
}
