import XCTest
@testable import OpenspotCore

final class CommandFactsTests: XCTestCase {
    private struct Entry {
        let page: String
        let command: String
        let facts: String?
    }

    private func entries() throws -> [Entry] {
        try RepoDoc.pages().filter { $0.path.hasPrefix("docs/reference/commands-") }.flatMap { doc -> [Entry] in
            let found = RepoDoc.matches(#"(?m)^#{2,3} ([^\n]+)\n\n`openspot [^`\n]*`\n\n([^\n]*)"#, in: doc.text).map { match in
                Entry(page: doc.path, command: match[1], facts: match[2].hasPrefix("Needs ") ? match[2] : nil)
            }
            return found.contains { $0.facts != nil } ? found : []
        }
    }

    private func rule(of command: String) -> CallRule? {
        let words = command.split(separator: " ").map(String.init)
        for count in stride(from: words.count, to: 0, by: -1) {
            for noun in CommandNoun.all {
                for verb in noun.verbs where [noun.name] + verb.words == Array(words.prefix(count)) {
                    return verb.rule
                }
            }
        }
        return nil
    }

    func testAtLeastOneCommandPageStatesTheFactsOfEachCommand() throws {
        XCTAssertFalse(try entries().isEmpty)
    }

    func testTheFactsOfEachCommandSayTheUseTheReadAndWhoAsTheCodeDoes() throws {
        for entry in try entries() {
            guard let rule = rule(of: entry.command) else {
                XCTFail("\(entry.page) names \(entry.command), which is no verb")
                continue
            }
            let use = rule.use.map { "Needs `\($0.rawValue)`." } ?? "Needs no use."
            let read = rule.inShow == .free ? "Works in a read." : "Fails in a read."
            let who = rule.onlyPerson == nil ? "Any spot can run it." : "Only you can run it."
            XCTAssertEqual(entry.facts, [use, read, who].joined(separator: " "), "\(entry.page): \(entry.command)")
        }
    }
}
