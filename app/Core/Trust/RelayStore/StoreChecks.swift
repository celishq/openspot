import Foundation
import Synchronization

public final class StoreChecks: Sendable {
    private let running = Mutex<[URL: Task<Void, Error>]>([:])
    private let failures = Mutex<[URL: StoreFault]>([:])
    private let listeners = Mutex<[UUID: AsyncStream<Void>.Continuation]>([:])

    public init() {}

    public func isRunning(_ store: RelayStore) -> Bool {
        running.withLock { $0[store.folder] != nil }
    }

    public func failure(of store: RelayStore) -> StoreFault? {
        failures.withLock { $0[store.folder] }
    }

    func refresh(_ store: RelayStore, network: StoreNetwork?, now: Date, within limit: TimeInterval) async throws {
        let task = running.withLock { running in
            if let task = running[store.folder] { return task }
            let task = Task { [self] in
                defer { end(store) }
                do {
                    guard let network else { throw StoreFault.noNetwork }
                    try await store.refresh(network: network, now: now, within: limit)
                    failures.withLock { _ = $0.removeValue(forKey: store.folder) }
                } catch {
                    failures.withLock { $0[store.folder] = StoreFault(error) }
                    throw error
                }
            }
            running[store.folder] = task
            return task
        }
        try await task.value
    }

    public func ends() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        listeners.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in self?.listeners.withLock { _ = $0.removeValue(forKey: id) } }
        return stream
    }

    private func end(_ store: RelayStore) {
        running.withLock { _ = $0.removeValue(forKey: store.folder) }
        for listener in listeners.withLock({ Array($0.values) }) { listener.yield() }
    }
}
