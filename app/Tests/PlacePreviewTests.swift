import XCTest
@testable import OpenspotCore

@MainActor
final class PlacePreviewTests: PanelCase {
    private var configText: String {
        (try? String(contentsOf: folder.appendingPathComponent("config/config.toml"), encoding: .utf8)) ?? ""
    }

    private func openHub() async throws {
        let keep = "[actions.keep]\ntitle = 'Keep Fruit'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }"
        try script("fruit", toml: "title = 'Fruit'\nplaces = ['card', 'search', 'menubar', 'menu']\n" + keep, "printf 'item=a\\ntitle=Apple pie\\n\\nitem=b\\ntitle=Apple tart\\n\\nitem=c\\ntitle=Banana\\n'")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.openHub()
        model.pick("fruit")
    }

    private var marks: [String] {
        model.runs.menuBarMarks.map(\.id)
    }

    func testEachPlaceGivesOnePreviewOnTheMacOrInThePane() {
        XCTAssertEqual(SpotPlace.allCases.filter { !$0.hasPreview }, [.desktop])
        XCTAssertEqual(Set(SpotPlace.allCases.filter(\.isPreviewInPane)), [.panel, .search, .searchItems, .attachment, .menu])
    }

    func testSearchShowsTheFieldWithTheSpotsNameTypedAndItsRowOverAHiddenPanelUntilThePointerLeaves() async throws {
        try await openHub()
        let placements = model.placements
        let config = configText

        model.previewPlace(.search)

        let demo = try XCTUnwrap(model.placeDemo)
        XCTAssertEqual(demo.query, "Fru")
        XCTAssertEqual(demo.rows.map(\.id), ["fruit"])
        XCTAssertEqual(demo.placements.count, 1)
        XCTAssertTrue(placements.allSatisfy { model.panelShade.hides($0.index) })
        model.previewPlace(nil)
        XCTAssertNil(model.placeDemo)
        XCTAssertFalse(model.panelShade.isOn)
        XCTAssertFalse(model.panelShade.hides(0))
        XCTAssertEqual(model.placements, placements)
        XCTAssertEqual(configText, config)
    }

    func testThePanelRowOfASpotOnThePanelShowsThePlainPanelAndMarksItself() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['card', 'search']", "")
        try await openHub()
        model.pick("sum")
        model.setOnPanel(true, of: ["sum"])

        model.previewPlace(.panel)

        XCTAssertNil(model.placeDemo)
        XCTAssertEqual(model.hub.session.pointedPlace?.place, .panel)
        model.previewPlace(.search)
        XCTAssertEqual(model.hub.session.pointedPlace?.place, .search)
        model.pick("beta")
        XCTAssertNil(model.hub.session.pointedPlace?.place)
    }

    func testThePanelRowOfASpotOffThePanelShowsThePanelWithItsCardWhereTurningItOnPutsIt() async throws {
        try await openHub()
        model.setOnPanel(false, of: ["fruit"])
        try await wait("fruit to leave the panel") { !self.model.visible.contains { $0.id == "fruit" } }
        let config = configText

        model.previewPlace(.panel)

        let demo = try XCTUnwrap(model.placeDemo)
        XCTAssertEqual(demo.query, "")
        let shown = Dictionary(uniqueKeysWithValues: zip(demo.rows.map(\.id), demo.placements.map(\.rect)))
        XCTAssertEqual(configText, config)
        model.previewPlace(nil)
        model.setOnPanel(true, of: ["fruit"])
        try await wait("fruit on the panel") { self.model.visible.contains { $0.id == "fruit" } }
        let laid = Dictionary(uniqueKeysWithValues: model.placements.map { (self.model.visible[$0.index].id, $0.rect) })
        XCTAssertEqual(shown, laid)
    }

    func testSearchRowsTypeTheStartOfAnItemAndShowTheSpotsItemsThatHoldIt() async throws {
        try await openHub()
        try await wait("the items to load") { self.model.runsByID["fruit"]?.list.shown.count == 3 }

        model.previewPlace(.searchItems)

        XCTAssertEqual(model.placeDemo?.query, "App")
        XCTAssertEqual(model.placeDemo?.rows.compactMap(\.item?.title), ["Apple pie", "Apple tart"])
    }

    func testTheSearchFieldPlaceShowsTheSpotsChipInTheFieldAndHidesNoCard() async throws {
        try await openHub()

        model.previewPlace(.attachment)

        XCTAssertNotNil(model.placeDemo?.chip)
        XCTAssertEqual(model.placeDemo?.query, "")
        XCTAssertEqual(model.placeDemo?.rows.count, 0)
        XCTAssertFalse(model.panelShade.hides(0))
    }

    func testAPickOfASpotThatWorksOnlyFromTheSearchShowsItsNameTypedAndItsRowUntilAnotherPick() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", "")
        try await openHub()

        model.pick("sum")

        XCTAssertEqual(model.placeDemo?.query, "Sum")
        XCTAssertEqual(model.placeDemo?.rows.map(\.id), ["sum"])
        model.previewPlace(.menuBar)
        XCTAssertNil(model.placeDemo)
        model.previewPlace(nil)
        XCTAssertEqual(model.placeDemo?.query, "Sum")
        model.pick("beta")
        XCTAssertNil(model.placeDemo)
    }

    func testAPickOrAPreviewThatShowsSomethingNewInThePaneOpensItWhenHidden() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", "")
        try await openHub()
        model.togglePane()

        model.previewPlace(.menuBar)
        XCTAssertFalse(model.hub.pane.isShown)
        model.previewPlace(.search)
        XCTAssertTrue(model.hub.pane.isShown)
        model.togglePane()
        model.previewPlace(nil)
        model.pick("beta")
        XCTAssertFalse(model.hub.pane.isShown)
        model.pick("sum")
        XCTAssertTrue(model.hub.pane.isShown)
    }

    func testTheContextMenuGrowsTheMenuOfAThingTheSpotTakesWithItsAction() async throws {
        try await openHub()

        model.previewPlace(.menu)

        XCTAssertEqual(model.menuDemo?.type, .link)
        XCTAssertTrue(model.menuDemo?.menu.shown.map(\.title).contains("Keep Fruit") == true)
        model.previewPlace(nil)
        XCTAssertNil(model.menuDemo)
    }

    func testTheContextMenuSelectsTheRowOfTheSpotWhosePageIsOpen() async throws {
        let save = "[actions.save]\ntitle = 'Save Link'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }"
        try script("links", toml: "title = 'Links'\nplaces = ['menu']\n" + save, "")
        try await openHub()

        model.previewPlace(.menu)
        XCTAssertEqual(model.menuDemo?.menu.selectedRow?.title, "Keep Fruit")
        model.previewPlace(nil)
        model.pick("links")
        model.previewPlace(.menu)

        XCTAssertEqual(model.menuDemo?.menu.selectedRow?.title, "Save Link")
    }

    func testTheMenuBarShowsTheSpotsIconWithAPulseUntilThePointerLeavesUnlessItsSwitchIsOn() async throws {
        try await openHub()
        let config = configText
        XCTAssertFalse(marks.contains("fruit"))

        model.previewPlace(.menuBar)

        XCTAssertTrue(marks.contains("fruit"))
        XCTAssertEqual(model.runs.previewedMark, "fruit")
        model.previewPlace(nil)
        XCTAssertFalse(marks.contains("fruit"))
        XCTAssertNil(model.runs.previewedMark)
        XCTAssertEqual(configText, config)

        _ = try model.files.config.change { $0.arrangement.set(isInMenuBar: true, of: "fruit") }
        await model.reload()
        model.previewPlace(.menuBar)
        model.previewPlace(nil)
        XCTAssertTrue(marks.contains("fruit"))
    }

    func testAPointedRowShowsItsPreviewAfterAPauseAndThePointerLeavingEndsItAfterThePause() async throws {
        try await openHub()

        model.pointPlace(.search)
        XCTAssertNil(model.placeDemo)
        try await wait("the preview after the pause") { self.model.placeDemo != nil }
        model.pointPlace(.menuBar)
        XCTAssertEqual(model.hub.session.pointedPlace?.place, .menuBar)
        XCTAssertNil(model.placeDemo)
        model.leavePlace(.menuBar)
        XCTAssertEqual(model.hub.session.pointedPlace?.place, .menuBar)
        try await wait("the preview to end") { self.model.hub.session.pointedPlace?.place == nil }
    }

    func testTheAliasRowShowsTheWholeWordTypedAndTheSpotsRow() async throws {
        try await openHub()
        _ = try model.add(alias: "berry", to: "fruit", run: nil)

        model.pointAlias()
        try await wait("the preview after the pause") { self.model.placeDemo != nil }

        XCTAssertEqual(model.placeDemo?.query, "berry")
        XCTAssertEqual(model.placeDemo?.rows.map(\.id), ["fruit"])
        XCTAssertNil(model.hub.session.pointedPlace?.place)
        model.leaveAlias()
        try await wait("the preview to end") { self.model.placeDemo == nil }
    }

    func testAPointedAliasRowFollowsTheWordAsItIsSetChangedAndRemoved() async throws {
        try await openHub()

        model.previewAlias()
        XCTAssertEqual(model.placeDemo?.query, "Alias")
        XCTAssertEqual(model.placeDemo?.isPlaceholder, true)
        XCTAssertEqual(model.placeDemo?.rows.map(\.id), ["fruit"])
        _ = try model.add(alias: "berry", to: "fruit", run: nil)
        XCTAssertEqual(model.placeDemo?.query, "berry")
        _ = try model.add(alias: "pear", to: "fruit", run: nil)
        XCTAssertEqual(model.placeDemo?.query, "pear")
        XCTAssertEqual(model.placeDemo?.isPlaceholder, false)
        _ = try model.remove(alias: "pear")
        XCTAssertEqual(model.placeDemo?.isPlaceholder, true)
    }

    func testTryingTheShortcutOfASpotOpensItsSheetInThePanelOverTheHub() async throws {
        try await openHub()
        host.raisesOverHub = true

        model.tryKey(.open, of: "fruit")

        try await wait("the sheet in the panel") { self.model.isPanelOverHub && self.model.openSheetID == "fruit" }
        for _ in 0..<2 {
            try await wait("the panel to show") { self.model.isShown }
            model.endSession()
            XCTAssertTrue(model.isHubOpen)
            XCTAssertNil(model.openSheetID)

            model.tryKey(.open, of: "fruit")

            try await wait("the panel to show again") { self.model.isPanelOverHub && self.model.isShown }
            try await wait("the sheet again") { self.model.openSheetID == "fruit" }
        }
    }

    func testAnAliasOfASpotThatIsOutOfTheSearchShowsNoPreview() async throws {
        try await openHub()
        _ = try model.add(alias: "berry", to: "fruit", run: nil)
        let config = try model.files.config.change { $0.arrangement.set(isInSearch: false, of: "fruit") }
        model.configChanged(.spots(["fruit"]), to: config)

        model.previewAlias()

        XCTAssertNil(model.placeDemo)
    }

    func testAPreviewEndsWhenThePickChangesOrTheHubCloses() async throws {
        try await openHub()
        model.previewPlace(.search)

        model.pick("beta")

        XCTAssertNil(model.placeDemo)
        model.pick("fruit")
        model.previewPlace(.menuBar)
        XCTAssertTrue(marks.contains("fruit"))
        model.closeHub(givesPanel: true)
        XCTAssertFalse(marks.contains("fruit"))
        XCTAssertNil(model.placeDemo)
    }
}
