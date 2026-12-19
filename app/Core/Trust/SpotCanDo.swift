import Foundation

public struct SpotCanDo: Equatable, Sendable {
    public enum Row: String, CaseIterable, Sendable {
        case reads = "Reads"
        case sends = "Sends"
        case runs = "Runs"
        case also = "Also"

        public var none: String {
            self == .runs ? "Only when you use it" : "Nothing"
        }
    }

    static let foldersShown = 3

    public let facts: [ReviewSentence]
    public let keys: [String]

    init(_ facts: [ReviewSentence], besides uses: [ReviewSentence] = []) {
        let ordered = Row.allCases.flatMap { row in facts.filter { $0.row == row } }
        keys = ordered.filter { !uses.contains($0) }.map { "\($0.row.rawValue): \($0.words)" }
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

    static func key(fromOld text: String) -> String {
        let runs = "\(Row.runs.rawValue): "
        guard text.hasPrefix(runs) else { return text }
        let words = String(text.dropFirst(runs.count))
        if let range = words.range(of: " runs by itself ") { return runs + words[..<range.lowerBound] + ": " + words[range.upperBound...] }
        guard words.hasPrefix("Runs by itself ") else { return text }
        let moment = words.dropFirst("Runs by itself ".count)
        return runs + moment.prefix(1).uppercased() + moment.dropFirst()
    }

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
