import XCTest
@testable import OpenspotCore

@MainActor
final class PagePartsTests: XCTestCase {
    private func row(_ key: String, _ kind: SettingRow.Kind, title: String = "", writes: Bool = false) -> SettingRow {
        SettingRow(spot: "cafe", name: "Cafe", key: key, title: title.isEmpty ? key : title, value: nil, kind: kind, section: nil, icon: "", writes: writes)
    }

    private var rows: SettingRows {
        SettingRows([
            row("display", .toggle), row("open", .key, title: "Open"), row("command.toggle", .key, title: "Toggle"),
            row("enabled", .toggle), row("folders", .files, writes: true), row("alias", .field),
            row(SpotPlace.desktop.key, .toggle), row(SpotPlace.search.key, .toggle), row(SpotPlace.searchItems.key, .toggle), row(SpotPlace.attachment.key, .toggle),
            row(SpotPlace.menuBar.key, .toggle), row(SpotPlace.float.key, .key),
        ], taken: TakenKeys())
    }

    func testThePlacesTheSearchAndTheShortcutsAreGroupsOfTheirOwn() {
        XCTAssertEqual(rows.placeRows(of: "cafe", hasPanel: true).map(\.title), ["Panel", "Desktop", "Menu Bar"])
        XCTAssertEqual(rows.placeRows(of: "cafe", hasPanel: false).map(\.title), ["Desktop", "Menu Bar"])
        XCTAssertEqual(rows.searchRows(of: "cafe").map(\.title), ["Find by name", "Find its items", "Offer in the search field"])
        XCTAssertEqual(rows.shortcutRows(of: "cafe").map(\.shortcutTitle), ["Open Cafe", "Open at the pointer", "Toggle"])
    }

    func testTheSwitchOfASpotAndTheFoldersItChangesAreNoSettingsOfItsOwn() {
        XCTAssertEqual(rows.useRow(of: "cafe")?.key, "enabled")
        XCTAssertEqual(rows.reachRows(of: "cafe").map(\.key), ["folders"])
        XCTAssertEqual(rows.ownRows(of: "cafe").map(\.key), ["display"])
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
        let places = rows.placeRows(of: "cafe", hasPanel: true) + rows.searchRows(of: "cafe")
        let shown = [rows.useRow(of: "cafe"), rows.aliasRow(of: "cafe")].compactMap(\.self) + rows.ownRows(of: "cafe") + rows.reachRows(of: "cafe")
            + places.compactMap(\.toggle) + rows.shortcutRows(of: "cafe") + rows.actionRows(of: "cafe")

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

        var store = HubStoreSpot(spot)
        XCTAssertEqual(store.offer, .get)
        store.isInstalled = true
        store.status.place = .onPanel
        XCTAssertEqual(store.offer, .openInSpots)
        store.status.hasUpdate = true
        XCTAssertEqual(store.offer, .update)
    }
}
