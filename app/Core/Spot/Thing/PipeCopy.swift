import Foundation

final class PipeCopy: @unchecked Sendable {
    static let limit = 256 << 20
    private let lock = NSLock()
    private var bytes = Data()
    private var isOver = false

    var output: CommandOutput {
        CommandOutput(place: { [self] bytes, isError in
            if !isError { take(bytes) }
        }, drain: { [self] in
            lock.withLock { !isOver }
        })
    }

    func copy(to board: (any MacClipboard)?) {
        let bytes = lock.withLock { isOver ? Data() : self.bytes }
        guard let board, !bytes.isEmpty else { return }
        if let format = PictureFormat(bytes: bytes) {
            try? board.copy(picture: bytes, format: format)
        } else {
            try? board.copy(text: String(decoding: bytes, as: UTF8.self))
        }
    }

    private func take(_ next: Data) {
        lock.withLock {
            guard !isOver else { return }
            guard bytes.count + next.count <= Self.limit else {
                isOver = true
                bytes = Data()
                return
            }
            bytes.append(next)
        }
    }
}
