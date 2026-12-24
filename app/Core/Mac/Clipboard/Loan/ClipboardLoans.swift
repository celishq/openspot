import Foundation

@MainActor
final class ClipboardLoans {
    private struct Open {
        let loan: ClipboardLoan
        let seen: SeenCopy?
        let board: any MacClipboard
    }

    private let watch: CopyWatch
    private let clock: RunClock
    private var pasted: Open?
    private var secret: LentSecret?
    private var hold: Task<Void, Never>?

    init(watch: CopyWatch, clock: RunClock) {
        self.watch = watch
        self.clock = clock
    }

    func settle() async {
        while pasted != nil, let hold { await hold.value }
    }

    func begin() -> SeenCopy? {
        endPaste()
        watch.look()
        return watch.seen
    }

    func keep(paste loan: ClipboardLoan, seen: SeenCopy?, on board: any MacClipboard) {
        pasted = Open(loan: loan, seen: seen, board: board)
        hold = Task { [weak self, clock] in
            try? await clock.sleep(.seconds(Clipboard.pasteHold), nil)
            if !Task.isCancelled { self?.endPaste() }
        }
    }

    func keep(secret loan: ClipboardLoan, seen: SeenCopy?, on board: any MacClipboard) {
        let lent = LentSecret(loan: loan, seen: seen, board: board)
        secret = lent
        clock.after(Clipboard.secretHold) { [weak self] in
            let count = lent.end()
            Task { @MainActor in self?.expired(lent, at: count) }
        }
    }

    func end(_ loan: ClipboardLoan, seen: SeenCopy?, on board: any MacClipboard) {
        let count = board.end(loan)
        watch.restore(seen, at: count)
        guard let secret, let count, seen?.count == secret.count else { return }
        secret.move(to: count)
        if secret.isDue { expired(secret, at: secret.end()) }
    }

    func endAll() {
        endPaste()
        guard let secret else { return }
        self.secret = nil
        watch.restore(secret.seen, at: secret.end())
    }

    private func expired(_ lent: LentSecret, at count: Int?) {
        watch.restore(lent.seen, at: count)
        let isUnderPaste = count == nil && pasted != nil && pasted?.seen?.count == lent.count
        if secret === lent, !isUnderPaste { secret = nil }
    }

    private func endPaste() {
        guard let pasted else { return }
        self.pasted = nil
        hold?.cancel()
        end(pasted.loan, seen: pasted.seen, on: pasted.board)
    }
}
