import XCTest
@testable import OpenspotCore

final class ThemeReloadTests: PanelCase {
    private let roomy = Theme(text: "[advanced]\npadding = 20\ncell = 70\n")

    override func tearDown() async throws {
        SpotTokens.take(Theme().layout)
        try await super.tearDown()
    }

    func testTheFirstThemeReachesTheHostEvenWhenItsLayoutIsTheDefault() {
        host.layOuts = []

        model.take(Theme())

        XCTAssertEqual(host.layOuts.count, 1)
    }

    func testAReloadWhileHiddenLaysThePanelAndTheSheetsOutAgain() async throws {
        try await openList()
        let run = try XCTUnwrap(model.runsByID["list"]?.sheetRect)
        let panel = model.panelHeight
        host.dismiss()

        model.take(roomy)

        XCTAssertEqual(host.layOuts, [roomy.layout])
        XCTAssertEqual(model.runsByID["list"]?.sheetRect.height, run.height + 14)
        XCTAssertGreaterThan(model.panelHeight, panel)
        XCTAssertEqual(model.panelHeight, SpotTokens.contentHeight(panelHeight: SpotPlacement.height(of: model.placements)))
    }

    func testAReloadOfTheSizesScrollsThePanelToTheTop() async throws {
        try await openList()
        host.dismiss()
        model.panelScrolled(to: 120)
        model.cardScroll = 120

        model.take(roomy)

        XCTAssertEqual(model.panelScroll, 0)
        XCTAssertEqual(model.cardScroll, 0)
    }

    func testAReloadWhileShownWaitsForTheHide() async throws {
        try await openList()

        model.take(roomy)

        XCTAssertEqual(host.layOuts, [])
        XCTAssertEqual(SpotTokens.padding, 13)
        host.dismiss()
        XCTAssertEqual(host.layOuts, [roomy.layout])
        XCTAssertEqual(SpotTokens.padding, 20)
    }

    func testAReloadThatKeepsTheSizesLaysNothingOut() async throws {
        try await openList()
        host.dismiss()
        model.take(Theme())
        host.layOuts = []

        model.take(Theme(text: "[dark]\nfill = 0.2\n"))

        XCTAssertEqual(host.layOuts, [])
    }

    func testALookChangePaintsAndTellsNoReaderOfTheLayout() async throws {
        try await openList()
        host.dismiss()
        model.take(Theme())
        host.layOuts = []
        let hover = Theme(text: "[dark]\nfill = 0.2\n")
        nonisolated(unsafe) var told = false
        withObservationTracking { _ = (model.panelHeight, model.placements, model.runsByID["list"]?.sheetRect) } onChange: { told = true }

        model.take(hover)

        XCTAssertEqual(host.paints.last, hover.colours)
        XCTAssertEqual(host.layOuts, [])
        XCTAssertFalse(told)
    }

    func testAThemeChangeWhileShownAsksToOpenAgain() async throws {
        try await openList()

        model.take(roomy)
        model.take(roomy)

        XCTAssertEqual(host.confirms, [SpotsModel.openAgain])
    }

    func testAThemeChangeWhileHiddenShowsNoToast() async throws {
        try await openList()
        host.dismiss()

        model.take(roomy)

        XCTAssertEqual(host.confirms, [])
    }

    func testALookChangeWhileShownPaintsAtOnce() async throws {
        try await openList()
        let hover = Theme(text: "[dark]\nfill = 0.2\n")

        model.take(hover)

        XCTAssertEqual(host.paints.last, hover.colours)
    }

    func testARadiusChangeTellsTheHostToDrawTheEdgeAgain() async throws {
        try await openList()
        host.dismiss()
        let round = Theme(text: "[look]\ncorner = 30\n")

        model.take(round)

        XCTAssertEqual(host.layOuts.map(\.radius.card), [30])
        XCTAssertEqual(BackdropFade.current(blur: nil).corner, 30)
    }

    func testABackdropSizeAndPaddingMoveTheFadeOfTheBackdrop() async throws {
        try await openList()
        host.dismiss()
        let wide = Theme(text: "[look]\nbackdrop = \"tint\"\nreach = \"screen\"\n\n[advanced]\nbackdrop-blur = 6\nhalo-size = 84\nhalo-padding = 20\n")

        model.take(wide)

        XCTAssertEqual(host.layOuts.map(\.backdrop.size), [84])
        XCTAssertEqual(SpotTokens.backdrop, wide.layout.backdrop)
        XCTAssertEqual([BackdropFade.current(blur: nil).size, BackdropFade.current(blur: nil).padding], [84, 20])
    }

    func testAChangedBackgroundReachesEachColourThatFollowsIt() async throws {
        try await openList()
        host.dismiss()
        let night = Theme(text: "[dark]\nbackground = \"#282A36\"\nink = \"#F8F8F2\"\n")

        model.take(night)

        let dark = try XCTUnwrap(host.paints.last?.dark)
        XCTAssertEqual(dark.glassTint, ThemeColor(text: "#282A36E6"))
        XCTAssertEqual(dark.onSolid, ThemeColor(text: "#282A36"))
        XCTAssertEqual(dark.window, ThemeColor(text: "#494B54"))
        XCTAssertNotEqual(dark.fill, Theme().colours.dark.fill)
    }

    func testAChangedDensityReachesEachGapAndPadding() async throws {
        try await openList()
        host.dismiss()

        model.take(Theme(text: "[look]\ndensity = 2\n"))

        XCTAssertEqual([SpotTokens.padding, SpotTokens.columnGap, SpotTokens.rowGap, SpotTokens.listRowGap, SpotTokens.menuPadding], [26, 22, 24, 12, 16])
        XCTAssertEqual(SpotTokens.cell, 64)
    }

    func testALayoutHeldUntilTheHideIsTheLastOneTaken() async throws {
        try await openList()
        let round = Theme(text: "[look]\ncorner = 30\n")

        model.take(roomy)
        model.take(round)
        host.dismiss()

        XCTAssertEqual(host.layOuts, [round.layout])
    }
}
