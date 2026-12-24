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

    func testOpenItListsThePanelWithTheOpenKeyThenEachPlaceThenEachCommand() {
        let open = rows.openRows(of: "cafe", hasPanel: true)

        XCTAssertEqual(open.map(\.title), ["Panel", "Menu Bar", "Float", "Toggle"])
        XCTAssertEqual(open.map(\.key?.key), ["open", nil, "float", "command.toggle"])
        XCTAssertEqual(open.map(\.toggle?.key), [nil, "menubar", nil, nil])
        XCTAssertEqual(open.map(\.place), [.panel, .menuBar, .float, nil])
    }

    func testASpotThatWorksOnlyFromSearchHasNoPanelRowAndKeepsItsOpenKeyAsACommand() {
        let open = rows.openRows(of: "cafe", hasPanel: false)

        XCTAssertEqual(open.map(\.title), ["Menu Bar", "Float", "Open", "Toggle"])
    }

    func testAMenuBarRowSaysWhenTheSpotShowsThereOnlyWhileItRuns() {
        let toggle = SettingRow(spot: "cafe", name: "Cafe", key: "menubar", title: "", value: nil, kind: .toggle, section: nil, icon: "", detail: "While It Runs")

        XCTAssertEqual(SpotOpenRow.place(.menuBar, toggle: toggle).title, "Menu Bar While It Runs")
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
