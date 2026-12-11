import CoreMedia
import OpenspotCore

extension MovieSample {
    func buffer(of format: CMFormatDescription) -> CMSampleBuffer? {
        var block: CMBlockBuffer?
        guard !bytes.isEmpty,
              CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes.count, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: bytes.count, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block) == noErr,
              let block,
              bytes.withUnsafeBytes({ CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: bytes.count) }) == noErr else { return nil }
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: duration, timescale: track.timescale),
            presentationTimeStamp: CMTime(value: decodeTime + compositionOffset, timescale: track.timescale),
            decodeTimeStamp: CMTime(value: decodeTime, timescale: track.timescale)
        )
        var size = bytes.count
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 1, sampleSizeArray: &size, sampleBufferOut: &sample) == noErr else { return nil }
        return sample
    }
}
