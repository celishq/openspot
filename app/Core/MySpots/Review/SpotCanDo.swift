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

    init(_ facts: [ReviewSentence]) {
        self.facts = Row.allCases.flatMap { row in facts.filter { $0.row == row } }
    }

    public func facts(in row: Row) -> [ReviewSentence] {
        facts.filter { $0.row == row }
    }
}
