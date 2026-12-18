import XCTest
@testable import OpenspotCore

final class SpotUseTableTests: XCTestCase {
    private func rows() throws -> [String: [String]] {
        let text = try RepoDoc("docs/reference/spot-toml.md").text
        let section = text.components(separatedBy: "\n## [uses]\n").dropFirst().first?.components(separatedBy: "\n## ").first ?? ""
        let table = section.components(separatedBy: "\n\n").first { $0.hasPrefix("| Use") } ?? ""
        var found: [String: [String]] = [:]
        for line in table.split(separator: "\n").dropFirst(2) {
            let cells = line.split(separator: "|", omittingEmptySubsequences: false).dropFirst().map { $0.trimmingCharacters(in: .whitespaces) }
            guard let use = cells.first?.split(separator: "`", omittingEmptySubsequences: false).dropFirst().first else { continue }
            found[String(use)] = cells
        }
        return found
    }

    private func calls(of use: SpotUse) -> [(name: String, rule: CallRule)] {
        CommandNoun.all.flatMap { noun in
            noun.verbs.flatMap { verb in verb.rules.filter { $0.use == use }.map { ((["openspot", noun.name] + verb.words).joined(separator: " "), $0) } }
        }
    }

    func testEachUseThatASpotCanNameHasOneRow() throws {
        XCTAssertEqual(Set(try rows().keys), Set(SpotUse.allCases.filter { !SpotUse.appOnly.contains($0) }.map(\.rawValue)))
    }

    func testTheRowOfAUseNamesEachCallThatTheUseOpens() throws {
        let rows = try rows()
        for use in SpotUse.allCases where !SpotUse.appOnly.contains(use) {
            let cell = rows[use.rawValue].map { $0.count > 2 ? $0[2] : "" } ?? ""
            for call in calls(of: use) {
                XCTAssertTrue(cell.contains("`\(call.name.dropFirst("openspot ".count))`"), "the row of \(use.rawValue) does not name \(call.name)")
            }
        }
    }

    func testTheRowOfAUseNamesEachPermissionThatItsCallsNeed() throws {
        let rows = try rows()
        for use in SpotUse.allCases where !SpotUse.appOnly.contains(use) {
            let cell = rows[use.rawValue].map { $0.count > 3 ? $0[3] : "" } ?? ""
            for access in Set(calls(of: use).flatMap { $0.rule.needs.union($0.rule.mayNeed) }) {
                XCTAssertTrue(cell.contains(access.title), "the row of \(use.rawValue) does not name \(access.title)")
            }
        }
    }
}

