import Foundation

@MainActor
final class CopyWatch {
    private(set) var seen: SeenCopy?
    private let now: @Sendable () -> Date
    private let count: @MainActor () -> Int?
    private let app: @MainActor () -> FrontApp?

    init(now: @escaping @Sendable () -> Date, count: @escaping @MainActor () -> Int?, app: @escaping @MainActor () -> FrontApp?) {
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

    func copyApp() -> FrontApp? {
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

    func take(back earlier: SeenCopy?, over end: () -> Int?) {
        guard let count = end(), var earlier else { return }
        earlier.count = count
        seen = earlier
    }
}
