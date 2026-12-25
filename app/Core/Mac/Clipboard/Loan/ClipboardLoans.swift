import Foundation

@MainActor
final class ClipboardLoans {
    private struct Open {
        let loan: ClipboardLoan
        let seen: SeenCopy?
        let board: any MacClipboard
    }

    private enum Turn {
        case taken(SeenCopy?)
        case lent(Open)
        case held(Open, until: Task<Void, Never>)

        var seen: SeenCopy? {
            switch self {
            case .taken(let seen): seen
            case .lent(let open), .held(let open, _): open.seen
            }
        }

        var open: Open? {
            switch self {
            case .taken: nil
            case .lent(let open), .held(let open, _): open
            }
        }
    }

    private let watch: CopyWatch
    private let clock: RunClock
    private var turn: Turn?
    private(set) var waiting: [CheckedContinuation<Void, Never>] = []
    private var secret: LentSecret?

    init(watch: CopyWatch, clock: RunClock) {
        self.watch = watch
        self.clock = clock
    }

    func settle() async {
        while turn != nil { await withCheckedContinuation { waiting.append($0) } }
    }

    func take() async {
        while turn != nil { await settle() }
        watch.look()
        turn = .taken(watch.seen)
    }

    func lent(_ loan: ClipboardLoan, on board: any MacClipboard) {
        guard case .taken(let seen) = turn else { return }
        turn = .lent(Open(loan: loan, seen: seen, board: board))
    }

    func hold() {
        guard case .lent(let open) = turn else { return }
        turn = .held(open, until: Task { [weak self, clock] in
            try? await clock.sleep(.seconds(Clipboard.pasteHold), nil)
            if !Task.isCancelled { self?.end() }
        })
    }

    func keep(secret loan: ClipboardLoan, on board: any MacClipboard) {
        let lent = LentSecret(loan: loan, seen: turn?.seen, board: board)
        secret = lent
        release()
        clock.after(Clipboard.secretHold) { [weak self] in
            let count = lent.end()
            Task { @MainActor in self?.expired(lent, at: count) }
        }
    }

    func end(at count: Int? = nil) {
        guard let open = turn?.open else { return }
        if case .held(_, let hold) = turn { hold.cancel() }
        let given = open.board.end(ClipboardLoan(kept: open.loan.kept, count: count ?? open.loan.count))
        release()
        watch.restore(open.seen, at: given)
        guard let secret, let given, open.seen?.count == secret.count else { return }
        secret.move(to: given)
        if secret.isDue { expired(secret, at: secret.end()) }
    }

    func release() {
        turn = nil
        let next = waiting
        waiting = []
        next.forEach { $0.resume() }
    }

    func endAll() {
        end()
        guard let secret else { return }
        self.secret = nil
        watch.restore(secret.seen, at: secret.end())
    }

    private func expired(_ lent: LentSecret, at count: Int?) {
        watch.restore(lent.seen, at: count)
        let isUnderLoan = count == nil && turn?.open != nil && turn?.seen?.count == lent.count
        if secret === lent, !isUnderLoan { secret = nil }
    }
}
