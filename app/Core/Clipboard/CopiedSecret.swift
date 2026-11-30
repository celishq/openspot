import Foundation

struct CopiedSecret: Sendable {
    let board: any MacClipboard
    let count: Int

    func clear() {
        board.clear(unchangedSince: count)
    }
}
