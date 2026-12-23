import XCTest
@testable import OpenspotCore

final class CommandFactsTests: XCTestCase {
    private struct Entry {
        let page: String
        let command: String
        let form: String
    }

    private func pages() throws -> [RepoDoc] {
        try RepoDoc.pages().filter { $0.path.hasPrefix("docs/reference/commands-") }
    }

    private func entries() throws -> [Entry] {
        try pages().flatMap { doc in
            RepoDoc.matches(#"(?m)^#{2,3} ([^\n]+)\n\n`openspot ([^`\n]*)`$"#, in: doc.text).map { Entry(page: doc.path, command: $0[1], form: $0[2]) }
        }
    }

    private func rows() throws -> [String] {
        try pages().flatMap { doc in
            let tables = Guide.tables(in: doc.text).map { $0.map(cells) }.filter { $0.first == ["Command", "Use", "In a read", "Who"] }
            XCTAssertEqual(tables.count, 1, "\(doc.path) needs one table of its commands")
            return tables.flatMap { $0.dropFirst(2) }.map { "\(doc.path): \($0.joined(separator: " | "))" }
        }
    }

    private func cells(_ row: String) -> [String] {
        row.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private var verbs: [String: CommandVerb] {
        Dictionary(uniqueKeysWithValues: CommandNoun.all.flatMap { noun in noun.shown.map { (([noun.name] + $0.words).joined(separator: " "), $0) } })
    }

    func testTheTableOfEachPageSaysWhatTheCodeDoesOfEachCommandOnIt() throws {
        let verbs = self.verbs
        let expected = try entries().map { entry in
            let facts = CommandFacts(try XCTUnwrap(verbs[entry.command], "\(entry.page) names \(entry.command), which is no command"))
            let use = facts.use.map { "`\($0.rawValue)`" } ?? "None"
            return "\(entry.page): \(["`\(entry.command)`", use, facts.read.rawValue, facts.who.rawValue].joined(separator: " | "))"
        }
        let rows = try self.rows()

        XCTAssertEqual(rows.filter { !expected.contains($0) }, [], "The code says otherwise")
        XCTAssertEqual(expected.filter { !rows.contains($0) }, [], "No table has this row")
        XCTAssertEqual(rows.count, Set(rows).count)
    }

    func testEachCommandHasOneEntryWithItsFormOfTheCode() throws {
        let documented = try entries().map { "openspot \($0.form)" }
        let forms = verbs.map { name, verb in (["openspot", name] + (verb.form.isEmpty ? [] : [verb.form])).joined(separator: " ") }

        XCTAssertGreaterThan(forms.count, 150)
        XCTAssertEqual(documented.sorted(), forms.sorted())
    }

    func testOnlyTheSpotsOfOpenspotRunACommandThatReachesTheAccountKey() throws {
        let verbs = self.verbs

        XCTAssertEqual(try ["account new", "state forget", "account show"].map { CommandFacts(try XCTUnwrap(verbs[$0])).who }, [.openspot, .you, .spots])
    }

    func testACommandThatOnlyWorksDryInAReadSaysSo() throws {
        let add = CommandFacts(try XCTUnwrap(verbs["calendar add"]))

        XCTAssertEqual(add.line, "Needs `calendar`. Works in a read only with `--dry-run`. Any spot can run it.")
    }
}
