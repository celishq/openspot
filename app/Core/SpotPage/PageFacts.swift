import Foundation

public struct PageFacts: Equatable, Sendable {
    public let version: String
    public let date: String?
    public let size: String
    public let files: String

    init(version: Int?, date: String?, bytes: [Int64]) {
        self.version = version.map { String($0) } ?? "None"
        self.date = date
        size = ByteCountFormatter.string(fromByteCount: bytes.reduce(0, +), countStyle: .file)
        files = bytes.count == 1 ? "1 file" : "\(bytes.count) files"
    }
}
