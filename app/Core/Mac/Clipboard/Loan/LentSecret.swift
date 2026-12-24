import Foundation
import Synchronization

final class LentSecret: Sendable {
    let seen: SeenCopy?
    private let board: any MacClipboard
    private let state: Mutex<(loan: ClipboardLoan, isDue: Bool)>

    init(loan: ClipboardLoan, seen: SeenCopy?, board: any MacClipboard) {
        self.seen = seen
        self.board = board
        state = Mutex((loan, false))
    }

    var count: Int {
        state.withLock { $0.loan.count }
    }

    var isDue: Bool {
        state.withLock { $0.isDue }
    }

    func move(to count: Int) {
        state.withLock { $0.loan = ClipboardLoan(kept: $0.loan.kept, count: count) }
    }

    func end() -> Int? {
        let loan = state.withLock { state in
            state.isDue = true
            return state.loan
        }
        return board.end(loan)
    }
}
