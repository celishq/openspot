import XCTest
@testable import OpenspotCore

@MainActor
final class PlacePreviewTests: PanelCase {
    private var configText: String {
        (try? String(contentsOf: folder.appendingPathComponent("config/config.toml"), encoding: .utf8)) ?? ""
    }

    private func arrange() async throws {
        let keep = "[actions.keep]\ntitle = 'Keep Fruit'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }"
        try script("fruit", toml: "title = 'Fruit'\nplaces = ['card', 'search', 'menubar', 'menu']\n" + keep, "printf 'item=a\\ntitle=Apple pie\\n\\nitem=b\\ntitle=Apple tart\\n\\nitem=c\\ntitle=Banana\\n'")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.arrange()
        model.pick("fruit")
    }

    private var marks: [String] {
        model.runs.menuBarMarks.map(\.id)
    }

    func testEachPlaceGivesOnePreviewOnTheMacOrInThePane() {
        XCTAssertEqual(PlacePreview(.menuBar), .menuBarIcon)
        XCTAssertEqual(PlacePreview(.float), .floatOutline)
        XCTAssertEqual(PlacePreview(.search), .search)
        XCTAssertEqual(PlacePreview(.searchItems), .searchItems)
        XCTAssertEqual(PlacePreview(.attachment), .field)
        XCTAssertEqual(PlacePreview(.menu), .contextMenu)
        XCTAssertEqual(PlacePreview(.panel), .panel)
        XCTAssertEqual(Set(SpotPlace.allCases.compactMap(PlacePreview.init).filter(\.isInPane)), [.panel, .search, .searchItems, .field, .contextMenu])
    }

    func testSearchShowsTheFieldWithTheSpotsNameTypedAndItsRowOverAHiddenPanelUntilThePointerLeaves() async throws {
        try await arrange()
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
        try await arrange()
        model.pick("sum")
        model.setOnPanel(true, of: ["sum"])

        model.previewPlace(.panel)

        XCTAssertNil(model.placeDemo)
        XCTAssertEqual(model.hub.session.pointedRow, .panel)
        model.previewPlace(.search)
        XCTAssertEqual(model.hub.session.pointedRow, .search)
        model.pick("beta")
        XCTAssertNil(model.hub.session.pointedRow)
    }

    func testThePanelRowOfASpotOffThePanelShowsThePanelWithItsCardWhereTurningItOnPutsIt() async throws {
        try await arrange()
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
        try await arrange()
        try await wait("the items to load") { self.model.runsByID["fruit"]?.list.shown.count == 3 }

        model.previewPlace(.searchItems)

        XCTAssertEqual(model.placeDemo?.query, "App")
        XCTAssertEqual(model.placeDemo?.rows.compactMap(\.item?.title), ["Apple pie", "Apple tart"])
    }

    func testTheSearchFieldPlaceShowsTheSpotsChipInTheFieldAndHidesNoCard() async throws {
        try await arrange()

        model.previewPlace(.attachment)

        XCTAssertNotNil(model.placeDemo?.chip)
        XCTAssertEqual(model.placeDemo?.query, "")
        XCTAssertEqual(model.placeDemo?.rows.count, 0)
        XCTAssertFalse(model.panelShade.hides(0))
    }

    func testAPickOfASpotThatWorksOnlyFromTheSearchShowsItsNameTypedAndItsRowUntilAnotherPick() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", "")
        try await arrange()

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
        try await arrange()
        model.togglePane()

        model.previewPlace(.menuBar)
        XCTAssertFalse(model.hub.isPaneShown)
        model.previewPlace(.search)
        XCTAssertTrue(model.hub.isPaneShown)
        model.togglePane()
        model.previewPlace(nil)
        model.pick("beta")
        XCTAssertFalse(model.hub.isPaneShown)
        model.pick("sum")
        XCTAssertTrue(model.hub.isPaneShown)
    }

    func testTheContextMenuGrowsTheMenuOfAThingTheSpotTakesWithItsAction() async throws {
        try await arrange()

        model.previewPlace(.menu)

        XCTAssertEqual(model.menuDemo?.type, .link)
        XCTAssertTrue(model.menuDemo?.menu.shown.map(\.title).contains("Keep Fruit") == true)
        model.previewPlace(nil)
        XCTAssertNil(model.menuDemo)
    }

    func testTheMenuBarShowsTheSpotsIconWithAPulseUntilThePointerLeavesUnlessItsSwitchIsOn() async throws {
        try await arrange()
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
        try await arrange()

        model.pointPlace(.search)
        XCTAssertNil(model.placeDemo)
        try await wait("the preview after the pause") { self.model.placeDemo != nil }
        model.pointPlace(.menuBar)
        XCTAssertEqual(model.hub.session.pointedRow, .menuBar)
        XCTAssertNil(model.placeDemo)
        model.leavePlace(.menuBar)
        XCTAssertEqual(model.hub.session.pointedRow, .menuBar)
        try await wait("the preview to end") { self.model.hub.session.pointedRow == nil }
    }

    func testAMoveFromOneRowToTheNextPassesThroughNoPreview() async throws {
        try await arrange()
        model.pointPlace(.search)
        try await wait("the preview after the pause") { self.model.hub.session.pointedRow == .search }

        model.leavePlace(.search)
        model.pointPlace(.searchItems)

        XCTAssertEqual(model.hub.session.pointedRow, .searchItems)
    }

    func testRowsWhoseAreasOverlapKeepTheEnteredRowWhenTheOtherReportsItsLeave() async throws {
        try await arrange()
        model.pointPlace(.search)
        try await wait("the preview after the pause") { self.model.hub.session.pointedRow == .search }

        model.pointPlace(.searchItems)
        model.leavePlace(.search)

        XCTAssertEqual(model.hub.session.pointedRow, .searchItems)
        XCTAssertFalse(model.hub.session.hover.isPending)
    }

    func testTheFloatRowShowsNoPreviewAndEndsTheOneShown() async throws {
        try await arrange()
        model.pointPlace(.search)
        try await wait("the preview after the pause") { self.model.hub.session.pointedRow == .search }

        model.pointPlace(.float)

        XCTAssertNil(model.floatOutline)
        try await wait("the preview to end") { self.model.hub.session.pointedRow == nil }
    }

    func testFloatOutlinesWhereTheFloatWouldOpenUntilThePointerLeaves() async throws {
        try await arrange()

        model.previewPlace(.float)

        XCTAssertEqual(model.floatOutline, "fruit")
        XCTAssertFalse(model.runs.floating.contains("fruit"))
        model.previewPlace(nil)
        XCTAssertNil(model.floatOutline)
    }

    func testAPreviewEndsWhenThePickChangesOrTheHubCloses() async throws {
        try await arrange()
        model.previewPlace(.search)

        model.pick("beta")

        XCTAssertNil(model.placeDemo)
        model.pick("fruit")
        model.previewPlace(.menuBar)
        model.previewPlace(.float)
        XCTAssertFalse(marks.contains("fruit"))
        XCTAssertEqual(model.floatOutline, "fruit")
        model.endArranging(moving: false)
        XCTAssertNil(model.floatOutline)
        XCTAssertNil(model.placeDemo)
    }
}
