import Foundation

public struct StoreFacts: Equatable, Sendable {
    public let signers: [Author]
    public let version: String
    public let date: String?
    public let size: String
    public let files: String
    public let runs: String
    public let runsLine: String

    init(signers: [Author], version: String?, updated: String?, bytes: [Int64], runs: [String]) {
        self.signers = signers
        self.version = version ?? "None"
        date = updated.map { $0.hasPrefix(Self.updatedWord) ? String($0.dropFirst(Self.updatedWord.count)) : $0 }
        size = ByteCountFormatter.string(fromByteCount: bytes.reduce(0, +), countStyle: .file)
        files = bytes.count == 1 ? "1 file" : "\(bytes.count) files"
        let isQuiet = runs.isEmpty || runs == [ReviewSpot.quiet]
        self.runs = isQuiet ? "On Use" : "By Itself"
        runsLine = isQuiet ? "No background work" : runs[0]
    }

    public var isSigned: Bool {
        !signers.isEmpty
    }

    public var author: String {
        signers.first?.name ?? "Unsigned"
    }

    private static let updatedWord = "Updated "
}

extension StorePage {
    public var storeFacts: StoreFacts {
        StoreFacts(signers: authors, version: version, updated: updated, bytes: files.map(\.bytes), runs: trust.first { $0.title == ReviewSpot.runsTitle }?.words ?? [])
    }
}
