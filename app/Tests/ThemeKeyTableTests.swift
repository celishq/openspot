import XCTest
@testable import OpenspotCore

final class ThemeKeyTableTests: XCTestCase {
    private func keys(under heading: String) throws -> Set<ThemeKey> {
        let rows = try RepoDoc("docs/reference/theme-keys.md").table("Key", under: heading).rows
        return Set(rows.flatMap { row in
            DocTable.codes(in: row["Section"] ?? "").flatMap { section in
                DocTable.codes(in: row["Key"] ?? "").map { ThemeKey(section: section.trimmingCharacters(in: CharacterSet(charactersIn: "[]")), key: $0) }
            }
        })
    }

    func testTheTableOfChoicesHoldsEachChoiceOfATheme() throws {
        XCTAssertEqual(try keys(under: "The choices"), Set(Theme.choiceKinds.map(\.key)))
    }

    func testTheTableOfExactValuesHoldsEachExactValueOfATheme() throws {
        XCTAssertEqual(try keys(under: "Exact values"), Set(Theme.exactKinds.map(\.key)))
    }
}
