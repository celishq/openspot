import CoreGraphics
import Foundation
import ImageIO

final class LivePlay: @unchecked Sendable {
    enum Fault: Error, Equatable {
        case tooLarge
        case unknown
        case codec(String?)
    }

    private enum Format {
        case start
        case pictures(PictureSequence)
        case movie(MovieFragments)
    }

    let key: LiveMediaShelf.Key
    private let limit: Int
    private let shows: @Sendable () -> [LiveMediaShelf.Show]
    private let lock = NSLock()
    private var format = Format.start
    private var waiting: CheckedContinuation<Void, Never>?
    private var pending: Data?
    private var image: CGImage?
    private var kept: [MovieSample] = []
    private var keptBytes = 0
    private var isKeeping = false
    private var isEnded = false

    init(key: LiveMediaShelf.Key, limit: Int, shows: @escaping @Sendable () -> [LiveMediaShelf.Show]) {
        self.key = key
        self.limit = limit
        self.shows = shows
    }

    func join(_ show: LiveMediaShelf.Show, adding add: () -> Void) {
        lock.withLock {
            add()
            if let image { show(.picture(image)) }
            kept.forEach { show(.movie($0)) }
        }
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

    func take(_ chunk: Data) throws(Fault) {
        let taken: Result<Data?, Fault> = lock.withLock {
            Result { () throws(Fault) in
                if case .start = format, let first = chunk.first {
                    format = first == 0 ? .movie(MovieFragments(limit: limit)) : .pictures(PictureSequence(limit: limit))
                }
                switch format {
                case .start:
                    return nil
                case .pictures(var pictures):
                    format = .start
                    defer { format = .pictures(pictures) }
                    do throws(PictureSequence.Fault) { return try pictures.take(chunk) } catch .tooLarge { throw .tooLarge } catch { throw .unknown }
                case .movie(var movie):
                    format = .start
                    defer { format = .movie(movie) }
                    let samples: [MovieSample]
                    do throws(MovieFragments.Fault) { samples = try movie.take(chunk) } catch .tooLarge { throw .tooLarge } catch .codec(let codec) { throw .codec(codec) } catch { throw .unknown }
                    guard !isEnded else { return nil }
                    let shows = shows()
                    for sample in samples {
                        keep(sample)
                        shows.forEach { $0(.movie(sample)) }
                    }
                    return nil
                }
            }
        }
        guard let frame = try taken.get() else { return }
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
            kept = []
            keptBytes = 0
            defer { waiting = nil }
            return waiting
        }?.resume()
    }

    private func keep(_ sample: MovieSample) {
        if sample.isKey {
            kept = []
            keptBytes = 0
            isKeeping = true
        }
        guard isKeeping else { return }
        kept.append(sample)
        keptBytes += sample.bytes.count
        guard keptBytes > limit else { return }
        kept = []
        keptBytes = 0
        isKeeping = false
    }

    private func show(_ frame: Data, to shows: [LiveMediaShelf.Show]) {
        guard let source = CGImageSourceCreateWithData(frame as CFData, nil),
              let decoded = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return }
        guard lock.withLock({
            guard !isEnded else { return false }
            image = decoded
            return true
        }) else { return }
        shows.forEach { $0(.picture(decoded)) }
    }
}
