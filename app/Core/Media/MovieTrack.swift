import Foundation

public struct MovieTrack: Equatable, Sendable {
    public enum Codec: String, Sendable {
        case h264
        case hevc

        public var configBox: String {
            self == .h264 ? "avcC" : "hvcC"
        }
    }

    public let codec: Codec
    public let config: Data
    public let width: Int
    public let height: Int
    public let timescale: Int32

    public init(codec: Codec, config: Data, width: Int, height: Int, timescale: Int32) {
        self.codec = codec
        self.config = config
        self.width = width
        self.height = height
        self.timescale = timescale
    }
}
