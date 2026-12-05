import XCTest
@testable import OpenspotCore

final class CatalogSpotTests: BuiltInCase {
    override func setUp() async throws {
        try await super.setUp()
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("zebra.spot/zebra.sh"), toml: "detail = 'Open app'\nicon = 'star'")
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("cpu.spot/cpu.sh"), toml: "[on]\nevery = 5")
    }

    private var catalog: Spot {
        get throws {
            try spot("spots")
        }
    }

    func testItIsAWideCardOnTheDefaultPanelThatAKeywordFinds() throws {
        let spot = try catalog
        let defaults = Config(text: try String(contentsOf: repoSpots.deletingLastPathComponent().appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(spot.name, "Spots")
        XCTAssertEqual(spot.subtitle, "Arrange your spots")
        XCTAssertFalse(spot.triggers.shows)
        XCTAssertEqual(defaults.arrangement.size(of: spot.id), .wide)
        XCTAssertEqual(defaults.arrangement.isOnPanel(of: spot.id), true)
        XCTAssertEqual(spot.keywords, ["arrange", "edit spots"])
    }

    func testAPressOpensEditSpotsInTheApp() async throws {
        _ = try await catalog.perform("edit", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["grid"])
    }

    func testResetPanelPositionPutsThePanelBackInTheMiddle() async throws {
        _ = try await spot("reset-place").perform("reset", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["reset place"])
    }

    func testResetPanelPositionKeepsThePanelOpen() throws {
        XCTAssertEqual(try spot("reset-place").commands.first { $0.title == "Reset" }?.after, .stay)
    }

    func testTheSpotsSpotShowsWithAnEmptyFolder() throws {
        let scan = try SpotsFolder(url: spots, core: repoSpots).scan()

        XCTAssertTrue(scan.spots.contains { $0.id == "openspot/spots" })
        XCTAssertEqual(scan.refused, [])
    }

    func testAListWithRowsNeverWaitsForAFirstAnswerOnASlowRead() {
        var list = ItemList()
        XCTAssertFalse(list.holdsItems)
        list.replace([SpotItem(title: "Apps", run: "apps")])
        XCTAssertTrue(list.holdsItems)
        list.beginLoading()
        XCTAssertTrue(list.holdsItems)
    }

    func testAReviewThatCannotAddShowsTheTextWithNoAddPart() throws {
        let scan = try SpotsFolder(url: spots, core: core).scan()
        let shared = try SpotPackage(sharing: XCTUnwrap(scan.spots.first { $0.id == "apps" }), from: scan)

        let review = try ReviewSpot(spot: shared, folder: spots)
        let sheet = try review.answer(["show"])

        XCTAssertFalse(sheet.contains("text=install"))
        XCTAssertTrue(sheet.contains("apps.sh"))
    }

    func testAnItemIsOnByItsValue() throws {
        XCTAssertEqual(Frame(text: "item=apps\ntitle=Apps\nchecked=true\n").items.first?.isOn, true)
        XCTAssertEqual(Frame(text: "item=apps\ntitle=Apps\non=true\n").items.first?.isOn, false)
    }
}
