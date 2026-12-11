import CoreMedia
import Foundation
import OpenspotCore
import VideoToolbox

final class SpotMovieSession: @unchecked Sendable {
    typealias Show = @Sendable (CVPixelBuffer, CMTime) -> Void

    private static let pixels: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int]()
    ]

    private static let heldLimit = 16

    let limit: Int
    private let queue = DispatchQueue(label: "dev.openspot.live.movie")
    private let lock = NSLock()
    private var queued = 0
    private var track: MovieTrack?
    private var format: CMVideoFormatDescription?
    private var session: VTDecompressionSession?
    private var needsKey = true
    private var held: [(pixels: CVPixelBuffer, time: CMTime)] = []
    private var show: Show?

    init(limit: Int = LiveMediaShelf.frameLimit) {
        self.limit = limit
    }

    deinit {
        session.map(VTDecompressionSessionInvalidate)
    }

    func take(_ sample: MovieSample, show: @escaping Show) {
        let size = sample.bytes.count
        let isRoom = lock.withLock {
            guard queued + size <= limit else { return false }
            queued += size
            return true
        }
        queue.async { [self] in
            guard isRoom else { return needsKey = true }
            lock.withLock { queued -= size }
            decode(sample, show: show)
        }
    }

    func restart() {
        queue.async { [self] in close() }
    }

    func end(then ended: @escaping @Sendable () -> Void) {
        queue.async { [self] in
            release(upTo: nil)
            close()
            track = nil
            format = nil
            ended()
        }
    }

    private func decode(_ sample: MovieSample, show: @escaping Show) {
        if sample.track != track {
            close()
            track = sample.track
            format = sample.track.format()
        }
        guard !needsKey || sample.isKey, let format, let buffer = sample.buffer(of: format) else { return }
        if session == nil {
            var made: VTDecompressionSession?
            guard VTDecompressionSessionCreate(allocator: nil, formatDescription: format, decoderSpecification: nil, imageBufferAttributes: Self.pixels as CFDictionary, outputCallback: nil, decompressionSessionOut: &made) == noErr else { return }
            session = made
        }
        guard let session else { return }
        needsKey = false
        self.show = show
        let status = VTDecompressionSessionDecodeFrame(session, sampleBuffer: buffer, flags: [], infoFlagsOut: nil) { [self] status, _, image, time, _ in
            guard status == noErr, let image else { return }
            lock.withLock { held.append((image, time)) }
        }
        guard status == noErr else { return close() }
        VTDecompressionSessionWaitForAsynchronousFrames(session)
        release(upTo: buffer.decodeTimeStamp)
    }

    private func release(upTo time: CMTime?) {
        let due = lock.withLock {
            held.sort { $0.time < $1.time }
            let count = held.count - Self.heldLimit
            let cut = time.flatMap { limit in held.firstIndex { $0.time > limit } } ?? held.count
            let end = max(cut, count, 0)
            defer { held.removeFirst(end) }
            return Array(held.prefix(end))
        }
        guard let show else { return }
        due.forEach { show($0.pixels, $0.time) }
    }

    private func close() {
        session.map(VTDecompressionSessionInvalidate)
        session = nil
        needsKey = true
        lock.withLock { held = [] }
    }
}
