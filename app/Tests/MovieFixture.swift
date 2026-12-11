import AVFoundation
import CoreMedia
import VideoToolbox
import XCTest

enum MovieFixture {
    struct Encoded {
        let config: Data
        let samples: [(bytes: Data, isKey: Bool, decodeTime: Int64, presentationTime: Int64)]
    }

    private final class Segments: NSObject, AVAssetWriterDelegate, @unchecked Sendable {
        private let lock = NSLock()
        private var kept = Data()

        var data: Data { lock.withLock { kept } }

        func assetWriter(_ writer: AVAssetWriter, didOutputSegmentData segmentData: Data, segmentType: AVAssetSegmentType, segmentReport: AVAssetSegmentReport?) {
            lock.withLock { kept.append(segmentData) }
        }
    }

    private final class Samples: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [CMSampleBuffer] = []

        var all: [CMSampleBuffer] { lock.withLock { kept } }

        func keep(_ sample: CMSampleBuffer) {
            lock.withLock { kept.append(sample) }
        }
    }

    private final class Feed: @unchecked Sendable {
        private let input: AVAssetWriterInput
        private let adaptor: AVAssetWriterInputPixelBufferAdaptor
        private let pictures: [CVPixelBuffer]
        private var index = 0

        init(input: AVAssetWriterInput, adaptor: AVAssetWriterInputPixelBufferAdaptor, pictures: [CVPixelBuffer]) {
            self.input = input
            self.adaptor = adaptor
            self.pictures = pictures
        }

        func append() -> Bool {
            while index < pictures.count, input.isReadyForMoreMediaData {
                adaptor.append(pictures[index], withPresentationTime: CMTime(value: Int64(index), timescale: MovieFixture.rate))
                index += 1
            }
            guard index == pictures.count else { return false }
            index += 1
            input.markAsFinished()
            return true
        }
    }

    static let width = 128
    static let height = 96
    static let rate: Int32 = 10
    static let timescale: Int32 = 600

    static func recorded(_ codec: AVVideoCodecType, frames: Int) async throws -> Data {
        let segments = Segments()
        let writer = AVAssetWriter(contentType: .mpeg4Movie)
        writer.outputFileTypeProfile = .mpeg4AppleHLS
        writer.preferredOutputSegmentInterval = CMTime(value: 1, timescale: 1)
        writer.initialSegmentStartTime = .zero
        writer.delegate = segments
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoMaxKeyFrameIntervalDurationKey: 1]
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        writer.add(input)
        XCTAssertTrue(writer.startWriting(), String(describing: writer.error))
        writer.startSession(atSourceTime: .zero)
        let feed = Feed(input: input, adaptor: adaptor, pictures: try (0..<frames).map(picture))
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            input.requestMediaDataWhenReady(on: DispatchQueue(label: "dev.openspot.tests.movie")) {
                if feed.append() { done.resume() }
            }
        }
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed, String(describing: writer.error))
        return segments.data
    }

    static func encoded(frames: Int) throws -> Encoded {
        var made: VTCompressionSession?
        XCTAssertEqual(VTCompressionSessionCreate(allocator: nil, width: Int32(width), height: Int32(height), codecType: kCMVideoCodecType_H264, encoderSpecification: nil, imageBufferAttributes: nil, compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &made), noErr)
        let session = try XCTUnwrap(made)
        defer { VTCompressionSessionInvalidate(session) }
        VTSessionSetProperty(session, key: kVTCompressionPropertyKey_AllowFrameReordering, value: kCFBooleanTrue)
        VTSessionSetProperty(session, key: kVTCompressionPropertyKey_MaxKeyFrameInterval, value: 5 as CFNumber)
        VTSessionSetProperty(session, key: kVTCompressionPropertyKey_ProfileLevel, value: kVTProfileLevel_H264_High_AutoLevel)
        let samples = Samples()
        for index in 0..<frames {
            let status = VTCompressionSessionEncodeFrame(session, imageBuffer: try picture(index), presentationTimeStamp: CMTime(value: Int64(index), timescale: rate), duration: CMTime(value: 1, timescale: rate), frameProperties: nil, infoFlagsOut: nil) { status, _, sample in
                guard status == noErr, let sample else { return }
                samples.keep(sample)
            }
            XCTAssertEqual(status, noErr)
        }
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        let all = samples.all
        let format = try XCTUnwrap(all.first?.formatDescription)
        let atoms = try XCTUnwrap(CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms) as? [String: Any])
        let config = try XCTUnwrap(atoms["avcC"] as? Data)
        let step = Int64(timescale / rate)
        let shown = all.map { $0.presentationTimeStamp.convertScale(timescale, method: .default).value }
        let shift = shown.indices.map { Int64($0) * step - shown[$0] }.max() ?? 0
        return Encoded(config: config, samples: try all.indices.map { index in
            let sample = all[index]
            let bytes = try XCTUnwrap(sample.dataBuffer).dataBytes()
            let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
            let isKey = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool != true
            return (bytes, isKey, Int64(index) * step, shown[index] + max(shift, 0))
        })
    }

    static func fragmented(_ encoded: Encoded, entry: String = "avc1") -> Data {
        let video = box("trak", box("tkhd", full(0, 0, u32(0), u32(0), u32(1), Data(count: 72)))
            + box("mdia", box("mdhd", full(0, 0, u32(0), u32(0), u32(UInt32(timescale)), u32(0), Data(count: 4)))
                + box("hdlr", full(0, 0, u32(0), Data("vide".utf8), Data(count: 12), Data("Video\0".utf8)))
                + box("minf", box("stbl", box("stsd", full(0, 0, u32(1), box(entry, visual(), box(entry == "avc1" ? "avcC" : "vpcC", encoded.config))))))))
        let sound = box("trak", box("tkhd", full(0, 0, u32(0), u32(0), u32(2), Data(count: 72)))
            + box("mdia", box("mdhd", full(0, 0, u32(0), u32(0), u32(48_000), u32(0), Data(count: 4)))
                + box("hdlr", full(0, 0, u32(0), Data("soun".utf8), Data(count: 12), Data("Sound\0".utf8)))))
        let trex = box("mvex", box("trex", full(0, 0, u32(1), u32(1), u32(0), u32(0), u32(0))) + box("trex", full(0, 0, u32(2), u32(1), u32(0), u32(0), u32(0))))
        var stream = box("ftyp", Data("iso5".utf8) + u32(512) + Data("iso5iso6mp41".utf8)) + box("moov", box("mvhd", full(0, 0, Data(count: 96))) + video + sound + trex)
        var start = 0
        while start < encoded.samples.count {
            let next = encoded.samples[(start + 1)...].firstIndex { $0.isKey } ?? encoded.samples.count
            let group = encoded.samples[start..<next]
            start = next
            let noise = Data([1, 2, 3, 4])
            func fragment(dataOffset: UInt32) -> Data {
                let first = group.first!
                let videoRun = full(0, 0xA05, u32(UInt32(group.count)), u32(dataOffset), u32(first.isKey ? 0x0200_0000 : 0x0101_0000), group.map { sample in
                    u32(UInt32(sample.bytes.count)) + u32(UInt32(sample.presentationTime - sample.decodeTime))
                }.reduce(Data(), +))
                let videoTraf = box("traf", box("tfhd", full(0, 0x2_0038, u32(1), u32(UInt32(timescale / rate)), u32(0), u32(0x0101_0000))) + box("tfdt", full(1, 0, u64(UInt64(first.decodeTime)))) + box("trun", videoRun))
                let soundTraf = box("traf", box("tfhd", full(0, 0x2_0018, u32(2), u32(1024), u32(UInt32(noise.count)))) + box("tfdt", full(1, 0, u64(0))) + box("trun", full(0, 0x1, u32(1), u32(dataOffset + UInt32(group.map(\.bytes.count).reduce(0, +))))))
                return box("moof", box("mfhd", full(0, 0, u32(1))) + videoTraf + soundTraf)
            }
            let size = fragment(dataOffset: 0).count
            stream += fragment(dataOffset: UInt32(size + 8)) + box("mdat", group.map(\.bytes).reduce(Data(), +) + noise)
        }
        return stream
    }

    static func box(_ type: String, _ parts: Data...) -> Data {
        let body = parts.reduce(Data(), +)
        return u32(UInt32(body.count + 8)) + Data(type.utf8) + body
    }

    private static func full(_ version: UInt8, _ flags: UInt32, _ parts: Data...) -> Data {
        Data([version]) + u32(flags).suffix(3) + parts.reduce(Data(), +)
    }

    private static func visual() -> Data {
        let parts: [Data] = [
            Data(count: 6), Data([0, 1]), Data(count: 16), u16(UInt16(width)), u16(UInt16(height)),
            u32(0x48_0000), u32(0x48_0000), u32(0), u16(1), Data(count: 32), u16(24), u16(0xFFFF)
        ]
        return parts.reduce(Data(), +)
    }

    private static func u16(_ value: UInt16) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }

    private static func u32(_ value: UInt32) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }

    private static func u64(_ value: UInt64) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }

    private static func picture(_ index: Int) throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &made), kCVReturnSuccess)
        let pixels = try XCTUnwrap(made)
        CVPixelBufferLockBaseAddress(pixels, [])
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(pixels)).assumingMemoryBound(to: UInt8.self)
        let row = CVPixelBufferGetBytesPerRow(pixels)
        for y in 0..<height {
            for x in 0..<width {
                let at = base + y * row + x * 4
                at[0] = UInt8((x + index * 9) & 0xFF)
                at[1] = UInt8((y * 2 + index * 5) & 0xFF)
                at[2] = UInt8((x ^ y + index * 13) & 0xFF)
                at[3] = 0xFF
            }
        }
        CVPixelBufferUnlockBaseAddress(pixels, [])
        return pixels
    }
}
