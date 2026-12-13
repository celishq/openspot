import CoreMedia
import OpenspotCore

extension MovieTrack {
    func format() -> CMVideoFormatDescription? {
        let atoms = [codec.configBox: config] as CFDictionary
        let extensions = [kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms: atoms] as CFDictionary
        let type = codec == .h264 ? kCMVideoCodecType_H264 : kCMVideoCodecType_HEVC
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreate(allocator: nil, codecType: type, width: Int32(width), height: Int32(height), extensions: extensions, formatDescriptionOut: &format) == noErr else { return nil }
        return format
    }
}
