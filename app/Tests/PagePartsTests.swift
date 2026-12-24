import XCTest
@testable import OpenspotCore

@MainActor
final class PagePartsTests: XCTestCase {
    private func row(_ key: String, _ kind: SettingRow.Kind, title: String = "") -> SettingRow {
        SettingRow(spot: "cafe", name: "Cafe", key: key, title: title.isEmpty ? key : title, value: nil, kind: kind, section: nil, icon: "")
    }

    private var rows: SettingRows {
        SettingRows([
            row("display", .toggle), row("open", .key, title: "Open"), row("command.toggle", .key, title: "Toggle"),
            row(SpotPlace.menuBar.key, .toggle), row(SpotPlace.float.key, .key),
        ])
    }

    func testOpenItListsThePanelWithTheOpenKeyThenEachPlaceAndNoCommand() {
        let open = rows.openRows(of: "cafe", hasPanel: true)

        XCTAssertEqual(open.map(\.title), ["Panel", "Menu Bar", "Float"])
        XCTAssertEqual(open.map(\.key?.key), ["open", nil, "float"])
        XCTAssertEqual(open.map(\.toggle?.key), [nil, "menubar", nil])
        XCTAssertEqual(open.map(\.place), [.panel, .menuBar, .float])
        XCTAssertEqual(rows.commandRows(of: "cafe", hasPanel: true).map(\.title), ["Toggle"])
    }

    func testASpotThatWorksOnlyFromSearchHasNoPanelRowAndKeepsItsOpenKeyAsACommand() {
        let open = rows.openRows(of: "cafe", hasPanel: false)

        XCTAssertEqual(open.map(\.title), ["Menu Bar", "Float"])
        XCTAssertEqual(rows.commandRows(of: "cafe", hasPanel: false).map(\.title), ["Open", "Toggle"])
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
        let shown = rows.ownRows(of: "cafe") + rows.openRows(of: "cafe", hasPanel: false).compactMap { $0.key ?? $0.toggle }
            + rows.commandRows(of: "cafe", hasPanel: false) + rows.actionRows(of: "cafe")

        XCTAssertEqual(shown.map(\.key).sorted(), rows.rows(of: "cafe").map(\.key).sorted())
    }

    func testTheSettingsHoldOnlyTheSpotsOwnFields() {
        XCTAssertEqual(rows.ownRows(of: "cafe").map(\.key), ["display"])
    }

    func testYourSpotsPageAndAStorePageEachHaveTheirPartsInOneOrder() {
        let url = URL(fileURLWithPath: "/tmp")
        let spot = Spot(id: "cafe", name: "Cafe", url: url)

        XCTAssertEqual(HubListItem(id: "cafe", kind: .spot(spot), title: "Cafe", line: "").parts, [.stage, .title, .banner, .settings, .openIt, .hidden, .permissions, .about])
        XCTAssertEqual(HubListItem(id: "cafe", kind: .store(spot), title: "Cafe", line: "").parts, [.stage, .title, .facts, .about])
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
        var yours = HubListItem(id: "cafe", kind: .spot(spot), title: "Cafe", line: "")
        yours.panel = .on
        XCTAssertNil(yours.offer)
        yours.standing.hasUpdate = true
        XCTAssertEqual(yours.offer, .update)

        var offered = HubListItem(id: "cafe", kind: .store(spot), title: "Cafe", line: "")
        XCTAssertEqual(offered.offer, .get)
        offered.isInstalled = true
        offered.panel = .on
        XCTAssertEqual(offered.offer, .openInSpots)
        offered.standing.hasUpdate = true
        XCTAssertEqual(offered.offer, .update)
    }
}
