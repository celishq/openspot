import Foundation

@MainActor
public final class StillLoads {
    public struct Key: Hashable {
        let part: UUID
        let source: AnyHashable

        public init(part: UUID, source: AnyHashable) {
            self.part = part
            self.source = source
        }
    }

    private var due: Set<Key> = []
    private var done: Set<Key> = []
    private var waits: [CheckedContinuation<Void, Never>] = []
    private weak var outer: StillLoads?

    public init() {}

    public func report(to next: StillLoads?) {
        guard next !== outer else { return }
        outer = next
        due.forEach { next?.expect($0) }
    }

    public var isSettled: Bool {
        due.isEmpty
    }

    public func expect(_ key: Key) {
        guard !done.contains(key) else { return }
        due.insert(key)
        outer?.expect(key)
    }

    public func finish(_ key: Key) {
        outer?.finish(key)
        done.insert(key)
        due.remove(key)
        guard due.isEmpty else { return }
        end()
    }

    public func end() {
        let ended = waits
        waits = []
        ended.forEach { $0.resume() }
    }

    public func settled() async {
        guard !isSettled else { return }
        await withCheckedContinuation { waits.append($0) }
    }
}
