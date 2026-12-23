import Foundation
@testable import OpenspotCore

struct DocTable {
    let columns: [String]
    let rows: [[String: String]]

    init(_ lines: [String]) {
        let cells = lines.map { line in
            line.split(separator: "|", omittingEmptySubsequences: false).dropFirst().dropLast().map { $0.trimmingCharacters(in: .whitespaces) }
        }
        let columns = cells.first ?? []
        self.columns = columns
        rows = cells.dropFirst(2).map { Dictionary(zip(columns, $0)) { first, _ in first } }
    }

    static func codes(in text: String) -> [String] {
        RepoDoc.matches("`([^`]+)`", in: text).map { $0[1] }
    }

    func codes(of column: String) -> [String] {
        rows.flatMap { Self.codes(in: $0[column] ?? "") }
    }

    func keys(of column: String) -> [String] {
        rows.compactMap { Self.codes(in: $0[column] ?? "").first }
    }
}
