import Foundation
import Synchronization

final class RelayCopies: Sendable {
    private let running = Mutex<[URL: Task<Void, Error>]>([:])
    private let failures = Mutex<[URL: ServerFault]>([:])
    let ended = Pulse()

    func isRunning(_ store: RelayStore) -> Bool {
        running.withLock { $0[store.folder] != nil }
    }

    func readState(of store: RelayStore) -> RelayCopyState {
        if let failure = failures.withLock({ $0[store.folder] }) { return .failed(failure) }
        return store.read().map { .kept($0.checked) } ?? .missing
    }

    func refresh(_ store: RelayStore, network: StoreNetwork?, now: Date, within limit: TimeInterval) async throws {
        let task = running.withLock { running in
            if let task = running[store.folder] { return task }
            let task = Task { [self] in
                defer { end(store) }
                do {
                    guard let network else { throw ServerFault.noNetwork }
                    try await store.refresh(network: network, now: now, within: limit)
                    failures.withLock { _ = $0.removeValue(forKey: store.folder) }
                } catch {
                    failures.withLock { $0[store.folder] = ServerFault(error) }
                    throw error
                }
            }
            running[store.folder] = task
            return task
        }
        try await task.value
    }

    private func end(_ store: RelayStore) {
        running.withLock { _ = $0.removeValue(forKey: store.folder) }
        ended.beat()
    }
}
