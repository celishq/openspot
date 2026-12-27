import Foundation

public struct SpotCanDo: Equatable, Sendable {
    public enum Row: String, CaseIterable, Sendable {
        case reads = "Reads"
        case sends = "Sends"
        case runs = "Runs"
        case also = "Also"

        public var none: String {
            switch self {
            case .runs: "Only when you use it"
            case .sends: "Nothing of yours"
            case .reads, .also: "Nothing"
            }
        }
    }

    static let foldersShown = 3

    public let facts: [CanDoFact]
    private let owned: [CanDoFact]

    public var keys: [String] {
        owned.map(\.key)
    }

    init(_ facts: [CanDoFact], besides uses: [CanDoFact] = []) {
        let ordered = Row.allCases.flatMap { row in facts.filter { $0.row == row } }
        owned = ordered.filter { !uses.contains($0) }
        let folders = ordered.filter(Self.isFolder)
        guard folders.count > Self.foldersShown, let first = ordered.firstIndex(where: Self.isFolder) else {
            self.facts = ordered
            return
        }
        let named = folders.prefix(Self.foldersShown).map(\.words) + ["and \(folders.count - Self.foldersShown) more"]
        var folded = ordered.filter { !Self.isFolder($0) }
        folded.insert(CanDoFact("folders", symbol: Self.folder, words: "\(folders.count) folders", detail: named.joined(separator: "\n"), row: .reads), at: first)
        self.facts = folded
    }

    static let folder = "folder"
    private static let deprecatedKeys = ["sends.use.browser": "sends.use.open"]

    func added(over kept: [String]) -> [String] {
        let kept = kept.map { Self.deprecatedKeys[$0] ?? $0 }
        if kept.isEmpty { return owned.map(\.line) }
        if kept.contains(where: Self.isKey) { return owned.filter { !kept.contains($0.key) }.map(\.line) }
        guard kept.contains(where: Self.isLine) else { return [] }
        let lines = kept.map(Self.line(fromDeprecated:))
        return owned.map(\.line).filter { !lines.contains($0) }
    }

    private static func isKey(_ text: String) -> Bool {
        Row.allCases.contains { text.hasPrefix("\($0.rawValue.lowercased()).") }
    }

    private static func isLine(_ text: String) -> Bool {
        Row.allCases.contains { text.hasPrefix("\($0.rawValue): ") }
    }

    private static func line(fromDeprecated text: String) -> String {
        let runs = "\(Row.runs.rawValue): "
        guard text.hasPrefix(runs) else { return text }
        let words = String(text.dropFirst(runs.count))
        if let range = words.range(of: " runs by itself ") { return runs + words[..<range.lowerBound] + ": " + words[range.upperBound...] }
        guard words.hasPrefix("Runs by itself ") else { return text }
        let moment = words.dropFirst("Runs by itself ".count)
        return runs + moment.prefix(1).uppercased() + moment.dropFirst()
    }

    private static func isFolder(_ fact: CanDoFact) -> Bool {
        fact.row == .reads && fact.symbol == folder
    }

    public func facts(in row: Row) -> [CanDoFact] {
        facts.filter { $0.row == row }
    }
}
