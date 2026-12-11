import CoreGraphics
import Foundation
import ImageIO

final class LiveStream: @unchecked Sendable {
    let key: LiveMediaShelf.Key
    private let shows: @Sendable () -> [LiveMediaShelf.Show]
    private let lock = NSLock()
    private var pictures: PictureStream
    private var waiting: CheckedContinuation<Void, Never>?
    private var pending: Data?
    private var image: CGImage?
    private var isEnded = false

    init(key: LiveMediaShelf.Key, limit: Int, shows: @escaping @Sendable () -> [LiveMediaShelf.Show]) {
        self.key = key
        self.shows = shows
        pictures = PictureStream(limit: limit)
    }

    var latest: CGImage? {
        lock.withLock { image }
    }

    func wanted() async -> Bool {
        await withTaskCancellationHandler {
            await withCheckedContinuation { go in
                let goes = lock.withLock {
                    guard !isEnded, shows().isEmpty else { return true }
                    waiting = go
                    return false
                }
                if goes { go.resume() }
            }
        } onCancel: {
            end()
        }
        guard !lock.withLock({ isEnded }) else { return false }
        if let frame = lock.withLock({ defer { pending = nil }; return pending }) { show(frame, to: shows()) }
        return true
    }

    func take(_ chunk: Data) throws(PictureStream.Fault) {
        let taken: Result<Data?, PictureStream.Fault> = lock.withLock { Result { () throws(PictureStream.Fault) in try pictures.take(chunk) } }
        let frame = try taken.get()
        guard let frame else { return }
        let shows = shows()
        guard !shows.isEmpty else { return lock.withLock { pending = frame } }
        show(frame, to: shows)
    }

    func wake() {
        lock.withLock {
            defer { waiting = nil }
            return waiting
        }?.resume()
    }

    func end() {
        lock.withLock {
            isEnded = true
            pending = nil
            image = nil
            defer { waiting = nil }
            return waiting
        }?.resume()
    }

    private func show(_ frame: Data, to shows: [LiveMediaShelf.Show]) {
        guard let source = CGImageSourceCreateWithData(frame as CFData, nil),
              let decoded = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return }
        guard lock.withLock({
            guard !isEnded else { return false }
            image = decoded
            return true
        }) else { return }
        shows.forEach { $0(decoded) }
    }
}
