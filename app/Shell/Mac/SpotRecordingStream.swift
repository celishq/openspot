import AVFoundation
import OpenspotCore
import ScreenCaptureKit

final class SpotRecordingStream: NSObject, SCStreamOutput, AVAssetWriterDelegate, @unchecked Sendable {
    enum Track {
        case screen
        case sound
        case voice
    }

    private static let segment = CMTime(value: 1, timescale: 1)
    private static let h264Limit = CGSize(width: 4096, height: 2304)

    let queue = DispatchQueue(label: "dev.openspot.recording.stream")
    private let output: FileHandle
    private let tracks: [Track]
    private let ended: @Sendable () -> Void
    private let readerLimit: Int32
    private var writer: AVAssetWriter?
    private var inputs: [Track: AVAssetWriterInput] = [:]
    private var start: CMTime?
    private let lock = NSLock()
    private var broken = false
    private var isFinished = false
    private let mix: SpotAudioMix?
    private var fault: Error?

    init(output: FileHandle, inputs: [ScreenInput], readerLimit: TimeInterval = CommandOutput.readerLimit, ended: @escaping @Sendable () -> Void) {
        self.output = output
        self.ended = ended
        self.readerLimit = Int32(readerLimit * 1000)
        tracks = [.screen] + inputs.compactMap { input in
            switch input {
            case .system: .sound
            case .mic: .voice
            case .camera: nil
            }
        }
        mix = tracks.contains(.sound) && tracks.contains(.voice) ? SpotAudioMix(of: [.sound, .voice]) : nil
        _ = fcntl(output.fileDescriptor, F_SETNOSIGPIPE, 1)
    }

    var isReady: Bool {
        queue.sync { inputs[.screen]?.isReadyForMoreMediaData ?? true }
    }

    func append(_ sample: CMSampleBuffer, to track: Track) {
        nonisolated(unsafe) let sample = sample
        queue.async { [self] in take(sample, track) }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        switch type {
        case .screen:
            let info = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]]
            guard (info?.first?[.status] as? Int).flatMap(SCFrameStatus.init(rawValue:)) == .complete else { return }
            take(sample, .screen)
        case .audio: take(sample, .sound)
        case .microphone: take(sample, .voice)
        @unknown default: return
        }
    }

    func finish() async -> Error? {
        await withCheckedContinuation { (done: CheckedContinuation<Error?, Never>) in
            queue.async { [self] in
                isFinished = true
                guard let writer, writer.status == .writing, !isBroken else {
                    writer?.cancelWriting()
                    try? output.close()
                    return done.resume(returning: fault)
                }
                if let mixed = mix?.flush() { put(mixed, .sound) }
                inputs.values.forEach { $0.markAsFinished() }
                writer.finishWriting { [self] in
                    queue.async {
                        try? self.output.close()
                        done.resume(returning: self.writer?.status == .failed ? self.writer?.error ?? self.fault : self.fault)
                    }
                }
            }
        }
    }

    private var isBroken: Bool {
        lock.withLock { broken }
    }

    func assetWriter(_ writer: AVAssetWriter, didOutputSegmentData segmentData: Data, segmentType: AVAssetSegmentType, segmentReport: AVAssetSegmentReport?) {
        guard !isBroken, !send(segmentData) else { return }
        lock.withLock { broken = true }
        ended()
    }

    private func take(_ sample: CMSampleBuffer, _ track: Track) {
        guard !isFinished, !isBroken, tracks.contains(track), sample.isValid else { return }
        if writer == nil {
            guard track == .screen, let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
            begin(width: CVPixelBufferGetWidth(pixels), height: CVPixelBufferGetHeight(pixels), at: sample.presentationTimeStamp)
        }
        guard let start, sample.presentationTimeStamp >= start, let moved = Self.moved(sample, by: start) else { return }
        guard let mix, track != .screen else { return put(moved, track) }
        if let mixed = mix.add(moved, from: track) { put(mixed, .sound) }
    }

    private func put(_ sample: CMSampleBuffer, _ track: Track) {
        guard !isBroken, let input = inputs[track], input.isReadyForMoreMediaData, !input.append(sample) else { return }
        fail(writer?.error)
    }

    private func fail(_ error: Error?) {
        fault = error ?? CocoaError(.fileWriteUnknown)
        lock.withLock { broken = true }
        ended()
    }

    private func begin(width: Int, height: Int, at time: CMTime) {
        let writer = AVAssetWriter(contentType: .mpeg4Movie)
        writer.outputFileTypeProfile = .mpeg4AppleHLS
        writer.preferredOutputSegmentInterval = Self.segment
        writer.initialSegmentStartTime = .zero
        writer.delegate = self
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: Self.codec(width: width, height: height),
            AVVideoWidthKey: width - width % 2,
            AVVideoHeightKey: height - height % 2,
            AVVideoCompressionPropertiesKey: [AVVideoMaxKeyFrameIntervalDurationKey: Self.segment.seconds]
        ])
        var inputs = [Track.screen: video]
        for track in tracks where track != .screen && (mix == nil || track == .sound) {
            inputs[track] = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48_000,
                AVNumberOfChannelsKey: track == .sound ? 2 : 1
            ])
        }
        for input in inputs.values {
            input.expectsMediaDataInRealTime = true
            writer.add(input)
        }
        guard writer.startWriting() else { return fail(writer.error) }
        writer.startSession(atSourceTime: .zero)
        self.writer = writer
        self.inputs = inputs
        start = time
    }

    static func codec(width: Int, height: Int) -> AVVideoCodecType {
        CGFloat(width) <= h264Limit.width && CGFloat(height) <= h264Limit.height ? .h264 : .hevc
    }

    private func send(_ data: Data) -> Bool {
        data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let count = Darwin.write(output.fileDescriptor, bytes.baseAddress! + offset, bytes.count - offset)
                if count > 0 {
                    offset += count
                } else if count < 0, errno == EAGAIN {
                    var ready = pollfd(fd: output.fileDescriptor, events: Int16(POLLOUT), revents: 0)
                    guard poll(&ready, 1, readerLimit) > 0, ready.revents & Int16(POLLOUT) != 0 else { return false }
                } else if count >= 0 || errno != EINTR {
                    return false
                }
            }
            return true
        }
    }

    private static func moved(_ sample: CMSampleBuffer, by start: CMTime) -> CMSampleBuffer? {
        var count: CMItemCount = 0
        CMSampleBufferGetSampleTimingInfoArray(sample, entryCount: 0, arrayToFill: nil, entriesNeededOut: &count)
        var timing = [CMSampleTimingInfo](repeating: CMSampleTimingInfo(), count: count)
        guard CMSampleBufferGetSampleTimingInfoArray(sample, entryCount: count, arrayToFill: &timing, entriesNeededOut: &count) == noErr else { return nil }
        for index in timing.indices {
            timing[index].presentationTimeStamp = timing[index].presentationTimeStamp - start
            if timing[index].decodeTimeStamp.isValid { timing[index].decodeTimeStamp = timing[index].decodeTimeStamp - start }
        }
        var moved: CMSampleBuffer?
        guard CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: sample, sampleTimingEntryCount: count, sampleTimingArray: &timing, sampleBufferOut: &moved) == noErr else { return nil }
        return moved
    }
}
