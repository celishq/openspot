import XCTest
@testable import OpenspotCore

@MainActor
final class SpotPageTests: XCTestCase {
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
        XCTAssertEqual(open.map(\.isPanel), [true, false, false, false])
    }

    func testASpotThatWorksOnlyFromSearchHasNoPanelRowAndKeepsItsOpenKeyAsACommand() {
        let open = rows.openRows(of: "cafe", hasPanel: false)

        XCTAssertEqual(open.map(\.title), ["Menu Bar", "Float", "Open", "Toggle"])
    }

    func testTheSettingsHoldOnlyTheSpotsOwnFields() {
        XCTAssertEqual(rows.ownRows(of: "cafe").map(\.key), ["display"])
    }

    func testYourSpotsPageAndAStorePageEachHaveTheirPartsInOneOrder() {
        let url = URL(fileURLWithPath: "/tmp")
        let spot = Spot(id: "cafe", name: "Cafe", url: url)

        XCTAssertEqual(LibraryListItem(id: "cafe", kind: .spot(spot), title: "Cafe", line: "").parts, [.stage, .title, .banner, .settings, .openIt, .hidden, .permissions, .about])
        XCTAssertEqual(LibraryListItem(id: "cafe", kind: .store(spot), title: "Cafe", line: "").parts, [.stage, .title, .facts, .about])
    }

    func testTheFactsNameEachSignerTheVersionWithItsDateTheSizeWithItsFilesAndWhenItRuns() {
        let owner = Author(account: "a1", handle: "mira", chop: .plain, isConfirmed: true)
        let other = Author(account: "b2", handle: "tom", chop: .plain, isConfirmed: true)

        let facts = StoreFacts(signers: [owner, other], version: "3", updated: "Updated 8 Dec", bytes: [1000, 2000], runs: ["Every 60 seconds"])

        XCTAssertEqual(facts.author, "@mira")
        XCTAssertEqual(facts.signers.map(\.account), ["a1", "b2"])
        XCTAssertEqual(facts.version, "3")
        XCTAssertEqual(facts.date, "8 Dec")
        XCTAssertEqual(facts.size, ByteCountFormatter.string(fromByteCount: 3000, countStyle: .file))
        XCTAssertEqual(facts.files, "2 files")
        XCTAssertEqual(facts.runs, "By Itself")
        XCTAssertEqual(facts.runsLine, "Every 60 seconds")
    }

    func testAnUnsignedSpotSaysUnsignedAndAQuietOneRunsOnUse() {
        let facts = StoreFacts(signers: [], version: nil, updated: nil, bytes: [10], runs: [ReviewSpot.quiet])

        XCTAssertFalse(facts.isSigned)
        XCTAssertEqual(facts.author, "Unsigned")
        XCTAssertEqual(facts.files, "1 file")
        XCTAssertEqual(facts.runs, "On Use")
    }

    func testTheActionPlaceShowsTheStateAndLeavesThePanelToItsSwitch() {
        let url = URL(fileURLWithPath: "/tmp")
        let spot = Spot(id: "cafe", name: "Cafe", url: url)
        var yours = LibraryListItem(id: "cafe", kind: .spot(spot), title: "Cafe", line: "")
        yours.panel = .on
        XCTAssertNil(yours.offer)
        yours.standing.hasUpdate = true
        XCTAssertEqual(yours.offer, .update)

        var offered = LibraryListItem(id: "cafe", kind: .store(spot), title: "Cafe", line: "")
        XCTAssertEqual(offered.offer, .get)
        offered.isInstalling = true
        XCTAssertEqual(offered.offer, .installing)
        offered.isInstalled = true
        offered.panel = .on
        XCTAssertEqual(offered.offer, .openInLibrary)
        offered.standing.hasUpdate = true
        XCTAssertEqual(offered.offer, .update)
    }
}
