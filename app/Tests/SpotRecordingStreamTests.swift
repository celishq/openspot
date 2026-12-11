import AVFoundation
import XCTest

final class SpotRecordingStreamTests: XCTestCase {
    private final class Received: @unchecked Sendable {
        private let lock = NSLock()
        private var bytes = Data()
        private var isEnded = false

        init(_ descriptor: Int32) {
            Thread.detachNewThread { [self] in
                var chunk = [UInt8](repeating: 0, count: 65_536)
                while true {
                    let count = read(descriptor, &chunk, chunk.count)
                    guard count > 0 else { break }
                    lock.withLock { bytes.append(contentsOf: chunk[..<count]) }
                }
                close(descriptor)
                lock.withLock { isEnded = true }
            }
        }

        var data: Data { lock.withLock { bytes } }
        var hasEnded: Bool { lock.withLock { isEnded } }
    }

    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var isSet = false

        var value: Bool { lock.withLock { isSet } }

        func set() {
            lock.withLock { isSet = true }
        }
    }

    private static let rate: Int32 = 30

    private func frames(seconds: Int, from start: Double = 500) -> [CMSampleBuffer] {
        var format: CMVideoFormatDescription?
        return (0..<(seconds * Int(Self.rate))).compactMap { index in
            var pixels: CVPixelBuffer?
            CVPixelBufferCreate(nil, 64, 48, kCVPixelFormatType_32BGRA, nil, &pixels)
            guard let pixels else { return nil }
            CVPixelBufferLockBaseAddress(pixels, [])
            memset(CVPixelBufferGetBaseAddress(pixels), Int32(index * 3 % 256), CVPixelBufferGetDataSize(pixels))
            CVPixelBufferUnlockBaseAddress(pixels, [])
            if format == nil { CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: pixels, formatDescriptionOut: &format) }
            let time = CMTime(seconds: start, preferredTimescale: 600) + CMTime(value: CMTimeValue(index), timescale: Self.rate)
            var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: Self.rate), presentationTimeStamp: time, decodeTimeStamp: .invalid)
            var sample: CMSampleBuffer?
            CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: pixels, formatDescription: format!, sampleTiming: &timing, sampleBufferOut: &sample)
            return sample
        }
    }

    private func boxes(in data: Data) -> [String] {
        var names: [String] = []
        var offset = data.startIndex
        while offset + 8 <= data.endIndex {
            let size = data[offset..<(offset + 4)].reduce(0) { $0 << 8 | Int($1) }
            names.append(String(decoding: data[(offset + 4)..<(offset + 8)], as: UTF8.self))
            guard size >= 8 else { return names + ["broken"] }
            offset += size
        }
        return offset == data.endIndex ? names : names + ["cut"]
    }

    private func pipe() -> (read: Int32, write: FileHandle) {
        var ends: [Int32] = [-1, -1]
        XCTAssertEqual(Darwin.pipe(&ends), 0)
        return (ends[0], FileHandle(fileDescriptor: ends[1], closeOnDealloc: true))
    }

    func testAStreamIsFragmentedMP4WhoseFragmentsArriveBeforeTheStopAndTheStopEndsIt() async throws {
        let (end, output) = pipe()
        let received = Received(end)
        let stream = SpotRecordingStream(output: output, inputs: []) {}

        for frame in frames(seconds: 3) {
            try await wait("room for a frame") { stream.isReady }
            stream.append(frame, to: .screen)
        }

        try await wait("a fragment before the stop") { self.boxes(in: received.data).contains("moof") }
        XCTAssertEqual(Array(boxes(in: received.data).prefix(2)), ["ftyp", "moov"])
        XCTAssertFalse(received.hasEnded)

        await stream.finish()

        try await wait("the end of the stream") { received.hasEnded }
        let found = boxes(in: received.data)
        XCTAssertEqual(Array(found.prefix(2)), ["ftyp", "moov"])
        XCTAssertGreaterThanOrEqual(found.filter { $0 == "moof" }.count, 2)
        XCTAssertFalse(found.contains("cut") || found.contains("broken"), "\(found)")
    }

    func testAReaderThatStallsPastTheReaderLimitEndsTheStream() async throws {
        let (end, output) = pipe()
        XCTAssertNotEqual(fcntl(output.fileDescriptor, F_SETFL, fcntl(output.fileDescriptor, F_GETFL) | O_NONBLOCK), -1)
        let ended = Flag()
        let stream = SpotRecordingStream(output: output, inputs: [], readerLimit: 0.05) { ended.set() }

        for frame in frames(seconds: 60) where !ended.value {
            try await wait("room for a frame") { stream.isReady }
            stream.append(frame, to: .screen)
        }

        try await wait("the end the stalled reader caused") { ended.value }
        await stream.finish()
        close(end)
    }

    func testAReaderThatQuitsEndsTheStream() async throws {
        let (end, output) = pipe()
        close(end)
        let ended = Flag()
        let stream = SpotRecordingStream(output: output, inputs: []) { ended.set() }

        for frame in frames(seconds: 3) {
            try await wait("room for a frame") { stream.isReady }
            stream.append(frame, to: .screen)
        }

        try await wait("the end the quit reader caused") { ended.value }
        await stream.finish()
    }
}
