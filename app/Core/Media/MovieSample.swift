import Foundation

public struct MovieSample: Sendable {
    public let track: MovieTrack
    public let bytes: Data
    public let isKey: Bool
    public let decodeTime: Int64
    public let duration: Int64
    public let compositionOffset: Int64

    public init(track: MovieTrack, bytes: Data, isKey: Bool, decodeTime: Int64, duration: Int64, compositionOffset: Int64) {
        self.track = track
        self.bytes = bytes
        self.isKey = isKey
        self.decodeTime = decodeTime
        self.duration = duration
        self.compositionOffset = compositionOffset
    }
}
