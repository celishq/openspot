import Foundation
import Synchronization

public final class StoreChecks: Sendable {
    private let running = Mutex<[URL: Task<Void, Error>]>([:])
    private let listeners = Mutex<[UUID: AsyncStream<Void>.Continuation]>([:])

    public init() {}

    public func isRunning(_ store: RelayStore) -> Bool {
        running.withLock { $0[store.folder] != nil }
    }

    func refresh(_ store: RelayStore, network: StoreNetwork, now: Date, within limit: TimeInterval) async throws {
        let task = running.withLock { running in
            if let task = running[store.folder] { return task }
            let task = Task { [self] in
                defer { end(store) }
                try await store.refresh(network: network, now: now, within: limit)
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
