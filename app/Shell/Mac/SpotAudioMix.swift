import AVFoundation

final class SpotAudioMix {
    private final class Source {
        var converter: AVAudioConverter?
        var first: Int64 = 0
        var channels: [[Float]] = []

        var end: Int64 { first + Int64(channels.first?.count ?? 0) }
    }

    static let rate = 48_000.0
    private static let lag = Int64(rate)
    private static let gap = Int64(rate / 20)

    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
    private let keys: [SpotRecordingStream.Track]
    private var parts: [SpotRecordingStream.Track: Source] = [:]
    private var mixed: Int64?

    init(of keys: [SpotRecordingStream.Track]) {
        self.keys = keys
    }

    func add(_ sample: CMSampleBuffer, from key: SpotRecordingStream.Track) -> CMSampleBuffer? {
        guard keys.contains(key), let frames = Self.frames(of: sample) else { return nil }
        let source = parts[key] ?? Source()
        parts[key] = source
        if source.converter?.inputFormat != frames.format {
            source.converter = AVAudioConverter(from: frames.format, to: AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: frames.format.channelCount)!)
        }
        guard let converted = source.converter.flatMap({ Self.convert(frames, by: $0) }) else { return nil }
        let at = Int64((sample.presentationTimeStamp.seconds * Self.rate).rounded())
        if source.channels.isEmpty || at - source.end > Self.gap {
            if source.channels.isEmpty || at - source.end > Self.lag {
                source.first = at
                source.channels = Array(repeating: [], count: Int(converted.format.channelCount))
            } else {
                let silence = [Float](repeating: 0, count: Int(at - source.end))
                for index in source.channels.indices { source.channels[index] += silence }
            }
        }
        for index in source.channels.indices {
            source.channels[index] += UnsafeBufferPointer(start: converted.floatChannelData![index], count: Int(converted.frameLength))
        }
        mixed = mixed ?? source.first
        let ends = keys.map { parts[$0]?.end ?? 0 }
        return mix(until: max(ends.min()!, ends.max()! - Self.lag))
    }

    func flush() -> CMSampleBuffer? {
        mix(until: keys.compactMap { parts[$0]?.end }.max() ?? 0)
    }

    private func mix(until end: Int64) -> CMSampleBuffer? {
        guard let from = mixed, end > from else { return nil }
        let count = Int(end - from)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)) else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for channel in 0..<2 {
            let out = buffer.floatChannelData![channel]
            out.update(repeating: 0, count: count)
            for source in parts.values where !source.channels.isEmpty {
                let lane = source.channels[min(channel, source.channels.count - 1)]
                let start = max(from, source.first)
                let stop = min(end, source.end)
                guard stop > start else { continue }
                for frame in start..<stop {
                    out[Int(frame - from)] += lane[Int(frame - source.first)]
                }
            }
        }
        for source in parts.values where !source.channels.isEmpty {
            let used = Int(min(max(end - source.first, 0), Int64(source.channels[0].count)))
            for index in source.channels.indices { source.channels[index].removeFirst(used) }
            source.first += Int64(used)
        }
        mixed = end
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(Self.rate)), presentationTimeStamp: CMTime(value: from, timescale: CMTimeScale(Self.rate)), decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil, formatDescription: format.formatDescription, sampleCount: count, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample) == noErr,
              let sample, CMSampleBufferSetDataBufferFromAudioBufferList(sample, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: 0, bufferList: buffer.audioBufferList) == noErr else { return nil }
        return sample
    }

    private static func frames(of sample: CMSampleBuffer) -> AVAudioPCMBuffer? {
        let count = CMSampleBufferGetNumSamples(sample)
        guard count > 0, let description = CMSampleBufferGetFormatDescription(sample),
              let buffer = AVAudioPCMBuffer(pcmFormat: AVAudioFormat(cmAudioFormatDescription: description), frameCapacity: AVAudioFrameCount(count)) else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        return CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, at: 0, frameCount: Int32(count), into: buffer.mutableAudioBufferList) == noErr ? buffer : nil
    }

    private static func convert(_ frames: AVAudioPCMBuffer, by converter: AVAudioConverter) -> AVAudioPCMBuffer? {
        let capacity = AVAudioFrameCount((Double(frames.frameLength) * rate / frames.format.sampleRate).rounded(.up)) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: capacity) else { return nil }
        var given = false
        let status = converter.convert(to: out, error: nil) { _, state in
            guard !given else {
                state.pointee = .noDataNow
                return nil
            }
            given = true
            state.pointee = .haveData
            return frames
        }
        return status == .error ? nil : out
    }
}
