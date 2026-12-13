import Foundation
import Synchronization

public final class RelayCopies: Sendable {
    private let running = Mutex<[URL: Task<Void, Error>]>([:])
    private let failures = Mutex<[URL: StoreFault]>([:])
    private let listeners = Mutex<[UUID: AsyncStream<Void>.Continuation]>([:])

    public init() {}

    public func isRunning(_ copy: RelayCopy) -> Bool {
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
                    guard let network else { throw StoreFault.noNetwork }
                    try await copy.refresh(network: network, now: now, within: limit)
                    failures.withLock { _ = $0.removeValue(forKey: copy.folder) }
                } catch {
                    failures.withLock { $0[copy.folder] = StoreFault(error) }
                    throw error
                }
            }
            running[copy.folder] = task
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

    private func end(_ copy: RelayCopy) {
        running.withLock { _ = $0.removeValue(forKey: copy.folder) }
        for listener in listeners.withLock({ Array($0.values) }) { listener.yield() }
    }
}
