import Foundation

@MainActor
final class CopyWatch {
    private(set) var seen: SeenCopy?
    private var lent: LentClipboard?
    private var held: Task<Void, Never>?
    private let now: @Sendable () -> Date
    private let count: @MainActor () -> Int?
    private let app: @MainActor () -> MacApp?

    init(now: @escaping @Sendable () -> Date, count: @escaping @MainActor () -> Int?, app: @escaping @MainActor () -> MacApp?) {
        self.now = now
        self.count = count
        self.app = app
    }

    @discardableResult
    func look() -> Bool {
        guard let count = count(), seen?.count != count else { return false }
        seen = SeenCopy(count: count, at: now(), app: app())
        return true
    }

    func age() -> TimeInterval? {
        guard count() != nil else { return nil }
        look()
        return seen.map { now().timeIntervalSince($0.at) }
    }

    func isSeen(within limit: TimeInterval) -> Bool {
        age().map { $0 < limit } ?? false
    }

    func copyApp() -> MacApp? {
        look()
        return seen?.app
    }

    func value(of count: Int) -> Thing?? {
        guard let seen, seen.count == count, seen.isRead else { return nil }
        return .some(seen.value)
    }

    func keep(_ value: Thing?, of count: Int) {
        if seen?.count != count { seen = SeenCopy(count: count, at: now(), app: app()) }
        seen?.value = value
        seen?.isRead = true
    }

    func lend() -> SeenCopy? {
        look()
        return seen
    }

    func hold(_ lent: LentClipboard, for seconds: TimeInterval, clock: RunClock) {
        self.lent = lent
        held = Task { [weak self] in
            try? await clock.sleep(.seconds(seconds), nil)
            self?.endLent()
        }
    }

    func settle() async {
        while lent != nil, let held { await held.value }
    }

    func end(_ ended: LentClipboard) {
        guard let count = ended.board.end(ended.loan), var earlier = ended.seen else { return }
        earlier.count = count
        seen = earlier
    }

    func endLent() {
        guard let ended = lent else { return }
        lent = nil
        end(ended)
    }
}
