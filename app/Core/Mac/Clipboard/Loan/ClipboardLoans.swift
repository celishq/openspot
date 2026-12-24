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
    private var secret: Open?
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
        secret = Open(loan: loan, seen: seen, board: board)
        clock.after(Clipboard.secretHold) { [weak self] in
            let count = board.end(loan)
            Task { @MainActor in
                self?.watch.restore(seen, at: count)
                if self?.secret?.loan == loan { self?.secret = nil }
            }
        }
    }

    func end(_ loan: ClipboardLoan, seen: SeenCopy?, on board: any MacClipboard) {
        watch.restore(seen, at: board.end(loan))
    }

    func endAll() {
        endPaste()
        guard let secret else { return }
        self.secret = nil
        end(secret.loan, seen: secret.seen, on: secret.board)
    }

    private func endPaste() {
        guard let pasted else { return }
        self.pasted = nil
        hold?.cancel()
        end(pasted.loan, seen: pasted.seen, on: pasted.board)
    }
}
