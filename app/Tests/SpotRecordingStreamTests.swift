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

    private func sound(seconds: Int, rate: Double, channels: AVAudioChannelCount, loudFrom: Double, loudUntil: Double, from start: Double = 500) -> [CMSampleBuffer] {
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels)!
        let size: AVAudioFrameCount = 1024
        return (0..<(Int(Double(seconds) * rate) / Int(size))).compactMap { index in
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: size)!
            buffer.frameLength = size
            let first = Double(index * Int(size)) / rate
            let level: Float = first >= loudFrom && first < loudUntil ? 0.5 : 0
            for channel in 0..<Int(channels) {
                for frame in 0..<Int(size) {
                    buffer.floatChannelData![channel][frame] = level * sin(Float(index * Int(size) + frame) * 2 * .pi * 440 / Float(rate))
                }
            }
            var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(rate)), presentationTimeStamp: CMTime(seconds: start + first, preferredTimescale: CMTimeScale(rate)), decodeTimeStamp: .invalid)
            var sample: CMSampleBuffer?
            CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil, formatDescription: format.formatDescription, sampleCount: CMItemCount(size), sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample)
            guard let sample, CMSampleBufferSetDataBufferFromAudioBufferList(sample, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: 0, bufferList: buffer.audioBufferList) == noErr else { return nil }
            return sample
        }
    }

    private func loudness(of file: URL, from: Double, until: Double) async throws -> Float {
        let asset = AVURLAsset(url: file)
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600), end: CMTime(seconds: until, preferredTimescale: 600))
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var peak: Float = 0
        while let sample = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
            let data = Data(try block.dataBytes())
            data.withUnsafeBytes { bytes in
                for value in bytes.bindMemory(to: Float.self) { peak = max(peak, abs(value)) }
            }
        }
        return peak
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

        _ = await stream.finish()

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
        _ = await stream.finish()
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
        _ = await stream.finish()
    }

    func testAStreamWithSystemSoundAndTheMicHoldsOneAudioTrackOfBoth() async throws {
        let (end, output) = pipe()
        let received = Received(end)
        let stream = SpotRecordingStream(output: output, inputs: [.system, .mic(nil)]) {}
        let parts = frames(seconds: 4).map { ($0, SpotRecordingStream.Track.screen) }
            + sound(seconds: 4, rate: 48_000, channels: 2, loudFrom: 0, loudUntil: 1.5).map { ($0, .sound) }
            + sound(seconds: 4, rate: 44_100, channels: 1, loudFrom: 2, loudUntil: 4).map { ($0, .voice) }

        for (sample, track) in parts.sorted(by: { $0.0.presentationTimeStamp < $1.0.presentationTimeStamp }) {
            try await wait("room for a sample") { stream.isReady }
            stream.append(sample, to: track)
        }
        let fault = await stream.finish()

        XCTAssertNil(fault)
        try await wait("the end of the stream") { received.hasEnded }
        let file = try temporaryFolder().appendingPathComponent("both.mp4")
        try received.data.write(to: file)
        let asset = AVURLAsset(url: file)
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(video.count, 1)
        XCTAssertEqual(audio.count, 1)
        let sound = try await loudness(of: file, from: 0.2, until: 1.2)
        let voice = try await loudness(of: file, from: 2.4, until: 3.4)
        let silence = try await loudness(of: file, from: 1.7, until: 1.9)
        XCTAssertGreaterThan(sound, 0.2)
        XCTAssertGreaterThan(voice, 0.2)
        XCTAssertLessThan(silence, 0.05)
    }

    func testAWriterFaultEndsTheStreamAndFailsItsFinish() async throws {
        let (end, output) = pipe()
        let received = Received(end)
        let ended = Flag()
        let stream = SpotRecordingStream(output: output, inputs: []) { ended.set() }
        let shown = frames(seconds: 1)

        for frame in shown + shown where !ended.value {
            try await wait("room for a frame") { stream.isReady || ended.value }
            stream.append(frame, to: .screen)
        }

        try await wait("the end the fault caused") { ended.value }
        let fault = await stream.finish()
        XCTAssertNotNil(fault)
        try await wait("the end of the stream") { received.hasEnded }
    }
}
