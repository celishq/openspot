import XCTest
@testable import OpenspotCore

final class TypeTableTests: XCTestCase {
    private func isTaken(_ type: String, by keys: Set<String>) -> Bool {
        let value = ConfigDocument.Value.table(["type": .string(type), "options": .strings(["a"])])
        return (try? Manifest.Parameter(name: "a", value: value, keys: keys, place: "a")) != nil
    }

    func testTheTableOfTypesHoldsEachTypeAndSaysWhatTakesIt() throws {
        let table = try RepoDoc("docs/reference/spot-toml.md").table("Type", under: "Types")
        let settingOnly: Set<ValueType.Kind> = [.item, .channel]
        let names = ValueType.Kind.allCases.map { settingOnly.contains($0) ? "[\($0.rawValue)]" : $0.rawValue }

        XCTAssertEqual(table.keys(of: "Type").sorted(), (names + ["shortcut"]).sorted())
        for row in table.rows {
            let type = try XCTUnwrap(DocTable.codes(in: row["Type"] ?? "").first)
            let taken = row["Taken by"] ?? ""
            XCTAssertEqual(isTaken(type, by: Manifest.Parameter.settingKeys), taken == "All" || taken.contains("setting"), type)
            XCTAssertEqual(isTaken(type, by: Manifest.Parameter.inputKeys), taken == "All" || taken.contains("input"), type)
        }
    }
}
