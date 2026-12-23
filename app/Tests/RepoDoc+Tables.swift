import XCTest
@testable import OpenspotCore

extension RepoDoc {
    private func section(_ heading: String) -> String {
        var kept: [String] = []
        var level: Int?
        var isFenced = false
        for line in text.components(separatedBy: "\n") {
            if line.hasPrefix("```") { isFenced.toggle() }
            if !isFenced, line.hasPrefix("#") {
                let depth = line.prefix { $0 == "#" }.count
                if let open = level, depth <= open { break }
                if level == nil, line.dropFirst(depth + 1) == heading { level = depth }
            }
            if level != nil { kept.append(line) }
        }
        return kept.joined(separator: "\n")
    }

    func table(_ column: String, under heading: String, file: StaticString = #filePath, line: UInt = #line) throws -> DocTable {
        let tables = Guide.tables(in: section(heading)).map(DocTable.init)
        return try XCTUnwrap(tables.first { $0.columns.first == column }, "\(path) has no table of \(column) under \(heading)", file: file, line: line)
    }
}
