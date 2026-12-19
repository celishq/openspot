import Foundation

public struct SpotCanDo: Equatable, Sendable {
    public enum Row: String, CaseIterable, Sendable {
        case reads = "Reads"
        case sends = "Sends"
        case runs = "Runs"
        case also = "Also"
    }

    public static let nothing = "Nothing"
    static let foldersShown = 3

    public let facts: [ReviewSentence]
    public let keys: [String]

    init(_ facts: [ReviewSentence], besides uses: [ReviewSentence] = []) {
        let ordered = Row.allCases.flatMap { row in facts.filter { $0.row == row } }
        keys = ordered.filter { $0.words != ReviewSpot.quiet && !uses.contains($0) }.map { "\($0.row.rawValue): \($0.words)" }
        let folders = ordered.filter(Self.isFolder)
        guard folders.count > Self.foldersShown, let first = ordered.firstIndex(where: Self.isFolder) else {
            self.facts = ordered
            return
        }
        let named = folders.prefix(Self.foldersShown).map(\.words) + ["and \(folders.count - Self.foldersShown) more"]
        var folded = ordered.filter { !Self.isFolder($0) }
        folded.insert(ReviewSentence(symbol: Self.folder, words: "\(folders.count) folders", detail: named.joined(separator: "\n"), row: .reads), at: first)
        self.facts = folded
    }

    static let folder = "folder"

    static func isKey(_ text: String) -> Bool {
        Row.allCases.contains { text.hasPrefix("\($0.rawValue): ") }
    }

    private static func isFolder(_ fact: ReviewSentence) -> Bool {
        fact.row == .reads && fact.symbol == folder
    }

    public func facts(in row: Row) -> [ReviewSentence] {
        facts.filter { $0.row == row }
    }
}
