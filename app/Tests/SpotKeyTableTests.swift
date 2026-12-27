import XCTest
@testable import OpenspotCore

final class SpotKeyTableTests: XCTestCase {
    private func page() throws -> RepoDoc {
        try RepoDoc("docs/reference/spot-toml.md")
    }

    private func names(_ codes: [String]) -> [String] {
        codes.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "[]\"")).components(separatedBy: ".<")[0] }
    }

    func testTheTableOfKeysHoldsEachKeyOfTheFileOnce() throws {
        let keys = try page().table("Key", under: "Keys").keys(of: "Key")

        XCTAssertEqual(keys.sorted(), Manifest.keys.subtracting(Manifest.appKeys).subtracting([Manifest.usesKey]).sorted())
    }

    func testThePartsAreTheTablesOfTheFile() throws {
        let parts = names(try page().table("Part", under: "spot.toml").keys(of: "Part"))

        XCTAssertEqual(parts.sorted(), Manifest.tables.sorted())
    }

    func testTheTableOfAnActionHoldsEachKeyOfItsOnce() throws {
        let keys = names(try page().table("Key", under: "[actions.\\<id\\>]").keys(of: "Key"))
        let known = Manifest.Action.keys.union(Manifest.Action.appKeys.subtracting(["shortcut", "when"])).union(Manifest.Action.flags)
            .union([Manifest.Action.takesKey, Manifest.Action.timeoutKey, Manifest.Action.usesKey, Manifest.Action.inputs, Manifest.Action.outputs])

        XCTAssertEqual(keys.sorted(), known.sorted())
    }

    func testTheTableOfAnInputSaysWhichKeysASettingAndAnInputTake() throws {
        let rows = try page().table("Key", under: "An input").rows
        let taken = { (words: [String]) in
            Set(rows.filter { words.contains($0["Taken by"] ?? "") }.flatMap { DocTable.codes(in: $0["Key"] ?? "") })
        }

        XCTAssertEqual(taken(["All", "A setting"]), Manifest.Parameter.settingKeys)
        XCTAssertEqual(taken(["All", "An input"]), Manifest.Parameter.inputKeys)
    }

    func testTheTableOfOnHoldsEachKeyThatTakesAValueOfItsOwn() throws {
        let keys = try page().table("Key", under: "[on]").codes(of: "Key").filter { !$0.contains("<") }

        XCTAssertEqual(Set(names(keys)), Set(Manifest.Triggers.keys + SpotEvent.all.filter { $0.days != nil }.map(\.name)))
    }

    func testTheTableOfReservedWordsHoldsTheWordsThatTheAppKeeps() throws {
        let rows = try page().table("Word", under: "Reserved words").rows
        let words = { (place: String) in
            Set(rows.filter { $0["Kept from"] == place }.flatMap { DocTable.codes(in: $0["Word"] ?? "") })
        }
        let settings = words("A setting").filter { !$0.contains("<") }

        XCTAssertEqual(words("Every name").subtracting(["openspot."]), ReservedWord.handlers.union(ReservedWord.keys))
        XCTAssertEqual(settings.filter { !ReservedSetting.isReserved($0) }, [])
        XCTAssertEqual(
            settings.subtracting(ReservedSetting.appKeys),
            Set(SpotPlace.allCases.map(\.key).filter { !ReservedWord.isReserved($0) || $0 == SpotPlace.search.key }).union(ReservedSetting.choiceKeys).union(ReservedWord.settings)
                .union([GlobalKey.Act.float.setting, Config.deprecatedMenuBar, ReservedSetting.icon, ReservedSetting.panelShortcut, ReservedSetting.enabled, ReservedSetting.alias])
        )
    }
}
