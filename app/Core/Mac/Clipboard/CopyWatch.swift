import Foundation

@MainActor
final class CopyWatch {
    private(set) var seen: SeenCopy?
    private(set) var lent: LentClipboard?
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

    func lend(_ board: any MacClipboard, _ loan: () throws -> ClipboardLoan) rethrows -> LentClipboard {
        let earlier = lent.flatMap { $0.loan.count == board.count() ? $0 : nil }
        if earlier == nil { look() }
        let made = try loan()
        let next = LentClipboard(loan: ClipboardLoan(kept: earlier?.loan.kept ?? made.kept, count: made.count), seen: earlier.map(\.seen) ?? seen, board: board)
        lent = next
        return next
    }

    func end(_ ended: LentClipboard) {
        if lent?.loan.count == ended.loan.count { lent = nil }
        guard let count = ended.board.end(ended.loan), var earlier = ended.seen else { return }
        earlier.count = count
        seen = earlier
    }

    func endLent() {
        if let lent { end(lent) }
    }
}
