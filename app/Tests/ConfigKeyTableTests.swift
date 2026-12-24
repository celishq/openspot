import XCTest
@testable import OpenspotCore

final class ConfigKeyTableTests: XCTestCase {
    private func keys(under heading: String) throws -> [String] {
        try RepoDoc("docs/reference/config.md").table("Key", under: heading).keys(of: "Key")
    }

    func testTheTopLevelTableHoldsEachSettingThatTheFileKeeps() throws {
        let settings = AppSetting.allCases.filter { $0.isInConfig && $0 != .stores }.map(\.rawValue)

        XCTAssertEqual(try keys(under: "Top-level keys").sorted(), (settings + ["columns", "setup", SearchChoices.orderKey]).sorted())
    }

    func testTheTableOfASpotHoldsKeysThatTheFileTakes() throws {
        let keys = try keys(under: "Spots")

        XCTAssertEqual(Set(keys), ReservedSetting.choiceKeys.union(["id", "size", "places", "key", "commands", "desktop-place", "desktop-front", "desktop-size"]))
        for key in keys where key != "id" {
            let config = Config(text: "[[spots]]\nid = \"notes\"\n\(key) = true\n")
            XCTAssertFalse(config.faults.contains { $0.contains("\(key) is not a setting") }, key)
        }
    }
}
