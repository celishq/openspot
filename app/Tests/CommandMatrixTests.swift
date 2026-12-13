import XCTest
@testable import OpenspotCore

final class CommandMatrixTests: XCTestCase {
    private static let header = "| Command | What it does | Use | In a read | Who can run it |"

    private func matrices() throws -> [(page: String, rows: [[String]])] {
        try RepoDoc.pages().filter { $0.path.hasPrefix("docs/reference/commands-") }.compactMap { doc in
            guard let table = doc.text.components(separatedBy: "\n\n").first(where: { $0.hasPrefix(Self.header) }) else { return nil }
            let rows = table.split(separator: "\n").dropFirst(2).map { line in
                line.split(separator: "|", omittingEmptySubsequences: false).dropFirst().dropLast().map { $0.trimmingCharacters(in: .whitespaces) }
            }
            return (doc.path, rows)
        }
    }

    private func rule(of command: String) -> CallRule? {
        for noun in CommandNoun.all {
            for verb in noun.verbs where ([noun.name] + verb.words).joined(separator: " ") == command {
                return verb.rule
            }
        }
        return nil
    }

    func testAtLeastOneCommandPageHasAMatrix() throws {
        XCTAssertFalse(try matrices().isEmpty)
    }

    func testEachRowOfAMatrixSaysTheUseTheReadAndWhoAsTheCodeDoes() throws {
        for (page, rows) in try matrices() {
            for cells in rows {
                let command = String(cells[0].split(separator: "`", omittingEmptySubsequences: false).dropFirst().first ?? "")
                guard let rule = rule(of: command) else {
                    XCTFail("\(page) names \(command), which is no verb")
                    continue
                }
                XCTAssertEqual(cells[2], rule.use.map { "`\($0.rawValue)`" } ?? "None", "\(page): the use of \(command)")
                XCTAssertEqual(cells[3], rule.inShow == .free ? "Works" : "Fails", "\(page): \(command) in a read")
                XCTAssertEqual(cells[4], rule.onlyPerson == nil ? "Any spot" : "Only you", "\(page): who runs \(command)")
            }
        }
    }
}
