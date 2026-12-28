import XCTest
@testable import OpenspotCore

@MainActor
final class PagePartsTests: XCTestCase {
    private func row(_ key: String, _ kind: SettingRow.Kind, title: String = "", in group: SettingRow.Group = .own) -> SettingRow {
        SettingRow(spot: "cafe", name: "Cafe", key: key, title: title.isEmpty ? key : title, value: nil, kind: kind, section: nil, icon: "", group: group)
    }

    private var rows: SettingRows {
        SettingRows([
            row("display", .toggle), row("open", .key, title: "Open", in: .shortcut), row("key.toggle", .key, title: "Toggle", in: .shortcut), row("key.note", .key, title: "Note", in: .action),
            row("enabled", .toggle, in: .use), row("folders", .files, in: .reach), row("senders", .items, title: "Senders"), row("alias", .field, in: .alias),
        ] + SpotPlace.settings.map { row($0.key, .toggle, in: .place($0)) } + [row("float", .key, title: "Open at the pointer", in: .shortcut)], taken: TakenKeys())
    }

    func testThePlacesTheSearchAndTheShortcutsAreGroupsOfTheirOwn() {
        let settings = rows.settings(of: "cafe")

        XCTAssertEqual(settings.places.compactMap(\.place), [.desktop, .menu, .menuBar])
        XCTAssertEqual(settings.search.compactMap(\.place?.name), ["Find by name", "Find its items", "Offer in the search field"])
        XCTAssertEqual(settings.shortcuts.map(\.shortcutTitle), ["Open Cafe", "Open at the pointer", "Toggle"])
        XCTAssertEqual(settings.actions.map(\.title), ["Note"])
    }

    func testTheSwitchOfASpotAndTheFoldersItChangesAreNoSettingsOfItsOwn() {
        let settings = rows.settings(of: "cafe")

        XCTAssertEqual(settings.use?.key, "enabled")
        XCTAssertEqual(settings.reach.map(\.key), ["folders"])
        XCTAssertEqual(settings.own.map(\.title), ["Settings", "Senders"])
    }

    func testThePartsOfAPageStandInTheOrderOfAPersonsQuestions() {
        XCTAssertEqual(SpotSettings.Part.allCases.map(\.title), ["Settings", "Notifications", "Where It Shows", "Search", "Shortcuts", "Hidden from Search", "Permissions"])
    }

    func testThePagesOfTheAppGroupTheirRowsByTitleWithTheUntitledFirst() {
        let rows = SettingRows(AppSetting.rows(Dictionary(uniqueKeysWithValues: AppSetting.allCases.map { ($0, "") })), taken: TakenKeys())

        XCTAssertEqual(rows.groups(in: .general).map(\.title), [nil, "Time Limits"])
        XCTAssertEqual(rows.groups(in: .general).map { $0.rows.map(\.key) }, [["login", "auto-update", "slow"], ["restore-within", "undo-within"]])
        XCTAssertEqual(rows.groups(in: .agents).map(\.title), [nil, "Terminal"])
    }

    func testAPickTakesAFileOrAFolderUntilTheSettingNamesItsKinds() {
        XCTAssertEqual([[], ["folder"], ["app"], ["image", "csv"], ["image", "folder"]].map { FilePick(takes: $0).noun }, ["Item", "Folder", "App", "File", "Item"])
        XCTAssertEqual([[], ["folder"], ["image"]].map { FilePick(takes: $0).takesFiles }, [true, false, true])
        XCTAssertEqual([[], ["folder"], ["image"]].map { FilePick(takes: $0).takesFolders }, [true, true, false])
        XCTAssertEqual(FilePick(takes: ["image", "csv"]).types, ["public.image"])
        XCTAssertEqual(FilePick(takes: ["image", "csv"]).endings, ["csv"])
        XCTAssertEqual(FilePick(takes: ["folder"]).types, ["public.folder"])
        XCTAssertEqual(FilePick(takes: []).types + FilePick(takes: []).endings, [])
    }

    func testEachRowOfASpotIsInOneGroupOfItsPage() {
        let settings = rows.settings(of: "cafe")
        let shown = [settings.use, settings.alias].compactMap(\.self) + settings.own.flatMap(\.rows) + settings.places + settings.search
            + settings.shortcuts + settings.actions + settings.reach

        XCTAssertEqual(shown.map(\.key).sorted(), rows.rows(of: "cafe").map(\.key).sorted())
    }

    func testTheFactsNameTheVersionWithItsDateAndTheSizeWithItsFiles() {
        let facts = PageFacts(version: 3, date: "8 Dec", bytes: [1000, 2000])

        XCTAssertEqual(facts.version, "3")
        XCTAssertEqual(facts.date, "8 Dec")
        XCTAssertEqual(facts.size, ByteCountFormatter.string(fromByteCount: 3000, countStyle: .file))
        XCTAssertEqual(facts.files, "2 files")
    }

    func testASpotWithNoVersionSaysNone() {
        let facts = PageFacts(version: nil, date: nil, bytes: [10])

        XCTAssertEqual(facts.version, "None")
        XCTAssertEqual(facts.files, "1 file")
    }

    func testTheActionPlaceShowsTheStateAndLeavesThePanelToItsSwitch() {
        let url = URL(fileURLWithPath: "/tmp")
        let spot = Spot(id: "cafe", name: "Cafe", url: url)
        var yours = HubOwnSpot(spot)
        yours.status.place = .onPanel
        XCTAssertNil(yours.offer)
        yours.status.hasUpdate = true
        XCTAssertEqual(yours.offer, .update)
        yours.status.fix = "Allow"
        XCTAssertEqual(yours.offer, .update)

        var store = HubStoreSpot(spot)
        XCTAssertEqual(store.offer, .get)
        store.isInstalled = true
        store.status.place = .onPanel
        XCTAssertEqual(store.offer, .openInSpots)
        store.status.hasUpdate = true
        XCTAssertEqual(store.offer, .update)
    }
}
