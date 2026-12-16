import Foundation

public struct StoreFacts: Equatable, Sendable {
    public let version: String
    public let date: String?
    public let size: String
    public let files: String
    public let runs: String
    public let runsLine: String

    init(version: Int?, date: String?, bytes: [Int64], runs: [String]) {
        self.version = version.map { String($0) } ?? "None"
        self.date = date
        size = ByteCountFormatter.string(fromByteCount: bytes.reduce(0, +), countStyle: .file)
        files = bytes.count == 1 ? "1 file" : "\(bytes.count) files"
        let isQuiet = runs.isEmpty || runs == [ReviewSpot.quiet]
        self.runs = isQuiet ? "On Use" : "By Itself"
        runsLine = isQuiet ? "No background work" : runs[0]
    }

    init(history: SignedHistory, date: String?, files: [StoreFile], trust: [ReviewLine]) {
        self.init(version: history.version, date: date ?? history.releases.first?.day, bytes: files.map(\.bytes), runs: trust.first { $0.title == ReviewSpot.runsTitle }?.words ?? [])
    }
}
