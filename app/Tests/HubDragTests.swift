import XCTest
@testable import OpenspotCore

@MainActor
final class HubDragTests: PanelCase {
    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("ticker.spot/ticker.sh"), toml: "title = 'Ticker'\nsize = 'wide'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("watch.spot/watch.sh"), toml: "title = 'Watch'\nuses = { full-access = 'Reads your files.' }\n[on]\nevery = 60")
        try keepStore()
    }

    private func openHub() async throws {
        model.dragRest = .zero
        try TestSpot(toml: "title = 'Wide'\nsize = 'wide'", body: "").write(to: spots.spotFile("wide"))
        try script("alpha", toml: "title = 'Alpha'", "")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "wide") }
        await model.reload()
        model.openHub()
    }

    private func keepTile(of id: String, at origin: CGPoint, width: CGFloat) throws -> CGRect {
        let grid = TileLayout(sections: [.init(id: "all", head: 0, tiles: [.init(id: id, line: 0)])], width: width, words: .init(title: 16, line: 14))
        model.hub.keep(grid: grid)
        model.hub.keep(gridOrigin: { origin })
        return try XCTUnwrap(grid.frame(of: id)).offsetBy(dx: origin.x, dy: origin.y)
    }

    private func place(of id: String) -> SpotPlacement? {
        model.visible.firstIndex { $0.id == id }.flatMap { index in model.placements.first { $0.index == index } }
    }

    private func point(at cell: PanelCell) -> CGPoint {
        let panel = SpotTokens.panelOrigin(scrollOffset: model.panelScroll)
        let rect = cell.rect
        return CGPoint(x: panel.x + rect.midX, y: panel.y + rect.midY)
    }

    private var freeCell: PanelCell {
        get throws {
            try XCTUnwrap(model.openRows.freeCells.last { cell in model.openRows.freeCells.contains(PanelCell(row: cell.row, column: cell.column + 1)) })
        }
    }

    func testADragThatStartsWhileThePreviewIsClosedOpensItAndADragWhileItShowsLeavesIt() async throws {
        try await openHub()
        model.showPane(false)
        XCTAssertFalse(model.hub.isPaneShown)

        model.dragItem("wide", to: .zero)

        XCTAssertTrue(model.hub.isPaneShown)
        model.dropItem(at: .zero)
        model.dragItem("wide", to: .zero)
        XCTAssertTrue(model.hub.isPaneShown)
        model.dropItem(at: .zero)
    }

    func testAPointOfATileFindsItsCardOnlyWhereTheCardLies() async throws {
        try await openHub()
        model.show(layout: .grid)
        let tile = try keepTile(of: "wide", at: CGPoint(x: 40, y: 60), width: 180)
        let item = try XCTUnwrap(model.hub.items.first { $0.id == "wide" })
        let fit = try XCTUnwrap(model.cardFit(of: item, tileWidth: tile.width))

        XCTAssertEqual(model.hubCard(atWindow: CGPoint(x: tile.minX + fit.rect.midX, y: tile.minY + fit.rect.midY)), "wide")
        XCTAssertNil(model.hubCard(atWindow: CGPoint(x: tile.midX, y: tile.maxY - 1)))
        XCTAssertNil(model.hubCard(atWindow: CGPoint(x: tile.maxX + 1, y: tile.midY)))
    }

    func testASpotOffThePanelDroppedOnItLandsOnTheCellUnderThePointerAtItsOwnSize() async throws {
        try await openHub()
        let cell = try freeCell

        model.dragItem("wide", to: point(at: cell))

        XCTAssertEqual(model.carry?.entry.id, "wide")
        XCTAssertEqual(model.carry?.isOverPanel, true)
        XCTAssertEqual(model.drag?.placement?.cell, cell)
        XCTAssertEqual(model.drag?.placement?.size, .wide)
        model.dropItem(at: point(at: cell))

        XCTAssertEqual(place(of: "wide")?.cell, cell)
        XCTAssertEqual(place(of: "wide")?.size, .wide)
        XCTAssertNil(model.drag)
    }

    func testACardIsPointedAtAsSoonAsItLandsSoItsHandleShowsBeforeThePointerMoves() async throws {
        try await openHub()
        let cell = try freeCell
        model.dragItem("wide", to: point(at: cell))
        XCTAssertNil(model.pointedCard)

        model.dropItem(at: point(at: cell))

        XCTAssertEqual(model.pointedCard, "wide")
        model.resizeSpot("wide", by: CGSize(width: -SpotTokens.cell, height: 0))
        XCTAssertEqual(model.resize?.id, "wide")
    }

    func testTheLiftedCopyGoesWhenTheMotionsTimeIsUpThoughItsEndIsNeverReported() async throws {
        try await openHub()
        let cell = try freeCell
        model.dragItem("wide", to: point(at: cell))
        host.heldEnds = []
        defer { host.heldEnds = nil }

        model.dropItem(at: point(at: cell))

        XCTAssertEqual(model.carried, "wide")
        try await wait("the copy to go") { self.model.carried == nil && self.model.landing == nil && self.model.hub.session.lifted == nil }
        XCTAssertEqual(place(of: "wide")?.cell, cell)
    }

    func testAResizeThatStartsWhileTheCardLandsTakesTheLiftedCopyAway() async throws {
        try await openHub()
        host.motionLength = { _ in 60 }
        host.heldEnds = []
        defer { host.heldEnds = nil }
        let cell = try freeCell
        model.dragItem("wide", to: point(at: cell))
        model.dropItem(at: point(at: cell))
        XCTAssertEqual(model.carried, "wide")

        model.resizeSpot("wide", by: CGSize(width: -SpotTokens.cell, height: 0))

        XCTAssertNil(model.carried)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.carried)
        XCTAssertEqual(model.resize?.id, "wide")
    }

    func testATileLiftsTheCardItShowsFromItsOwnPlaceAtItsOwnSizeAndGrowsToItsSizeOverThePanel() async throws {
        try await openHub()
        model.show(layout: .grid)
        let item = try XCTUnwrap(model.hub.items.first { $0.id == "wide" })
        let tile = try keepTile(of: "wide", at: CGPoint(x: 30, y: 200), width: 130)
        let fit = try XCTUnwrap(model.cardFit(of: item, tileWidth: tile.width))
        let source = fit.rect.offsetBy(dx: tile.minX, dy: tile.minY)
        let start = CGPoint(x: source.minX + source.width / 4, y: source.midY)
        let full = CGSize(width: SpotTokens.width(columns: 2), height: SpotTokens.height(rows: 1))
        let away = CGPoint(x: start.x + 12, y: start.y + 5)

        model.dragItem("wide", to: away, from: start)

        let carry = try XCTUnwrap(model.carry)
        XCTAssertLessThan(fit.scale, 1)
        XCTAssertEqual(carry.scale, fit.scale, accuracy: 0.001)
        let anchor = CGPoint(x: model.lift.origin.x + carry.grab.x * full.width, y: model.lift.origin.y + carry.grab.y * full.height)
        XCTAssertEqual(anchor.x, away.x, accuracy: 0.01)
        XCTAssertEqual(anchor.y, away.y, accuracy: 0.01)
        XCTAssertEqual(anchor.x - carry.grab.x * full.width * carry.scale, source.minX + 12, accuracy: 0.01)
        XCTAssertEqual(anchor.y - carry.grab.y * full.height * carry.scale, source.minY + 5, accuracy: 0.01)
        model.dragItem("wide", to: point(at: try freeCell), from: start)
        XCTAssertEqual(model.carry?.scale, 1)
        XCTAssertEqual(model.carry?.isOverPanel, true)
    }

    func testAStoreSpotWhoseSamplesDrawNoCardFaceStillFitsTheStageAsItsCard() throws {
        let spot = Spot(id: "plain", name: "Plain", url: try temporaryFolder().appendingPathComponent("plain.sh"))
        let item = HubListItem(id: "plain", kind: .store(spot), title: "Plain", line: "")

        let fit = try XCTUnwrap(model.cardFit(of: item, tileWidth: 130))

        XCTAssertEqual(fit.size, spot.size)
    }

    func testASpotPickedUpFromTheListOrTheDetailsLeavesAnEmptySlotAtItsSourceUntilItIsDropped() async throws {
        try await openHub()
        let away = CGPoint(x: SpotTokens.panelOrigin().x - 2 * SpotTokens.cell, y: 40)
        XCTAssertNil(model.hub.session.lifted)

        model.dragItem("wide", to: away)
        XCTAssertEqual(model.hub.session.lifted, "wide")
        model.dropItem(at: away)

        XCTAssertNil(model.hub.session.lifted)
    }

    func testADropOffThePanelLeavesTheSpotOffIt() async throws {
        try await openHub()
        let away = CGPoint(x: SpotTokens.panelOrigin().x - 2 * SpotTokens.cell, y: 40)

        model.dragItem("wide", to: away)
        XCTAssertEqual(model.carry?.isOverPanel, false)
        XCTAssertNil(model.drag?.placement)
        model.dropItem(at: away)

        XCTAssertNil(place(of: "wide"))
        XCTAssertNil(model.carry)
    }

    func testAStoreSpotDroppedOnThePanelInstallsAndLandsOnTheCellUnderThePointer() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        let cell = try freeCell
        model.show(tab: .store)

        model.dragItem("clock", to: point(at: cell))
        XCTAssertEqual(model.carry?.entry.id, "clock")
        model.dropItem(at: point(at: cell))

        try await wait("clock lands on the cell under the pointer", until: { place(of: "clock")?.cell == cell })
    }

    func testTwoStoreSpotsDroppedWhileTheFirstInstallsEachLandOnTheirOwnCell() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { model.hub.store.contains { $0.id == "ticker" } })
        let wide = try freeCell
        let small = try XCTUnwrap(model.openRows.freeCells.first { $0 != wide && $0 != PanelCell(row: wide.row, column: wide.column + 1) })
        model.show(tab: .store)

        model.dragItem("clock", to: point(at: small))
        model.dropItem(at: point(at: small))
        model.dragItem("ticker", to: point(at: wide))
        model.dropItem(at: point(at: wide))

        try await wait("each lands on its own cell", until: { place(of: "clock")?.cell == small && place(of: "ticker")?.cell == wide })
    }

    func testAStoreSpotDraggedOnThePanelLiftsLightsAndLandsAsYourOwnSpotOfItsSizeDoes() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { model.hub.store.contains { $0.id == "ticker" } })
        let cell = try freeCell

        model.dragItem("wide", to: point(at: cell))
        let own = (lifted: model.hub.session.lifted, isOver: model.carry?.isOverPanel, landing: model.drag?.placement?.rect)
        model.dropItem(at: point(at: cell))
        let landed = try XCTUnwrap(place(of: "wide"))
        XCTAssertTrue(model.takeOff("wide"))
        model.show(tab: .store)
        model.dragItem("ticker", to: point(at: cell))
        let store = (lifted: model.hub.session.lifted, isOver: model.carry?.isOverPanel, landing: model.drag?.placement?.rect)
        model.dropItem(at: point(at: cell))

        XCTAssertEqual(own.lifted, "wide")
        XCTAssertEqual(store.lifted, "ticker")
        XCTAssertEqual(store.isOver, own.isOver)
        XCTAssertEqual(store.landing, own.landing)
        try await wait("ticker lands where wide landed", until: { place(of: "ticker")?.cell == landed.cell && place(of: "ticker")?.size == landed.size })
    }

    func testAStepInsideTheSameCellTellsNoReaderOfTheCarryOrTheLight() async throws {
        try await openHub()
        let cell = try freeCell
        let start = point(at: cell)
        model.dragItem("wide", to: start)
        nonisolated(unsafe) var isTold = false
        withObservationTracking {
            _ = model.carry
            _ = model.drag
            _ = model.hub.session.lifted
            _ = model.visible
        } onChange: { isTold = true }

        model.dragItem("wide", to: CGPoint(x: start.x + 2, y: start.y + 2))

        XCTAssertFalse(isTold)
        XCTAssertEqual(model.lift.origin.x, start.x + 2 - SpotTokens.cell / 2)
    }

    func testEscapeDropsTheCarriedSpotAndTheRestOfTheDragDoesNothing() async throws {
        try await openHub()
        let cell = try freeCell
        model.dragItem("wide", to: point(at: cell))

        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        model.dragItem("wide", to: point(at: cell))
        model.dropItem(at: point(at: cell))

        XCTAssertNil(model.carry)
        XCTAssertNil(place(of: "wide"))
    }

    func testAClosedAndReopenedHubHasNoLiftedRowAndNoPlacePreviewAndADropStillLandsInItsSlot() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        let cell = try freeCell
        let away = CGPoint(x: SpotTokens.panelOrigin().x - 2 * SpotTokens.cell, y: 40)
        model.pick("wide")
        model.previewPlace(.search)
        XCTAssertEqual(model.placeDemo?.rows.map(\.id), ["wide"])
        model.dragItem("wide", to: away)
        XCTAssertEqual(model.hub.session.lifted, "wide")
        model.closeHub(givesPanel: true)
        model.openHub()
        XCTAssertNil(model.hub.session.lifted)
        XCTAssertNil(model.placeDemo)
        model.show(tab: .store)
        try await wait("the store lists clock again", until: { model.hub.items.contains { $0.id == "clock" } })
        model.dragItem("clock", to: point(at: cell))
        model.dropItem(at: point(at: cell))

        model.closeHub(givesPanel: true)
        model.openHub()

        try await wait("clock lands in its slot", until: { place(of: "clock")?.cell == cell })
    }

    func testADropFromTheStoreLeavesThePageThatWasOpen() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { model.hub.store.contains { $0.id == "ticker" } })
        let cell = try freeCell
        model.show(tab: .store)
        model.pick("ticker")
        try await wait("the page of ticker is open", until: { model.hubStore?.page?.id == "ticker" })

        model.dragItem("clock", to: point(at: cell))
        model.dropItem(at: point(at: cell))

        XCTAssertEqual(model.hub.picked, "ticker")
        try await wait("clock lands in its slot", until: { place(of: "clock")?.cell == cell })
        XCTAssertEqual(model.hub.picked, "ticker")
        XCTAssertEqual(model.hubStore?.page?.id, "ticker")
    }

    func testASpotThatInstallsCannotBeDraggedAgain() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        let cell = try freeCell
        model.show(tab: .store)
        model.dragItem("clock", to: point(at: cell))
        model.dropItem(at: point(at: cell))

        model.dragItem("clock", to: away)

        XCTAssertNil(model.drag)
        XCTAssertEqual(model.hub.session.arrivals.map(\.id), ["clock"])
        try await wait("clock lands in its slot", until: { place(of: "clock")?.cell == cell })
    }

    private var away: CGPoint {
        CGPoint(x: SpotTokens.panelOrigin().x - 2 * SpotTokens.cell, y: 40)
    }

    func testAMissedDropFliesBackToWhereTheCardWasPickedUpAndKeepsItsSlotEmptyUntilItLands() async throws {
        try await openHub()
        model.show(layout: .grid)
        let item = try XCTUnwrap(model.hub.items.first { $0.id == "wide" })
        let tile = try keepTile(of: "wide", at: CGPoint(x: 30, y: 200), width: 130)
        let fit = try XCTUnwrap(model.cardFit(of: item, tileWidth: tile.width))
        let start = CGPoint(x: tile.minX + fit.rect.midX, y: tile.minY + fit.rect.midY)
        model.dragItem("wide", to: start, from: start)
        let home = model.lift.origin
        model.dragItem("wide", to: away, from: start)
        XCTAssertNotEqual(model.lift.origin, home)
        host.heldEnds = []

        model.dropItem(at: away)

        XCTAssertNil(model.drag)
        XCTAssertEqual(model.lift.origin, home)
        XCTAssertEqual(model.carry?.scale ?? 0, fit.scale, accuracy: 0.001)
        XCTAssertEqual(model.landing, "wide")
        XCTAssertEqual(model.hub.session.lifted, "wide")
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.carry)
        XCTAssertNil(model.hub.session.lifted)
    }

    func testACardGrabbedInTheDetailsStaysUnderThePointerAndAMissFliesItBackToItsPlace() async throws {
        try await openHub()
        let full = CGSize(width: SpotTokens.width(columns: 2), height: SpotTokens.height(rows: 1))
        let card = CGRect(x: 700, y: 120, width: full.width, height: full.height)
        model.hub.keep(detailsCard: "wide", at: card)
        let start = model.hub.panelPoint(of: CGPoint(x: card.minX + card.width * 0.75, y: card.midY))

        model.dragItem("wide", to: away, from: start)

        let carry = try XCTUnwrap(model.carry)
        XCTAssertEqual(carry.scale, 1, accuracy: 0.001)
        XCTAssertEqual(carry.grab.x, 0.75, accuracy: 0.001)
        XCTAssertEqual(carry.grab.y, 0.5, accuracy: 0.001)
        model.dropItem(at: away)
        XCTAssertEqual(model.lift.origin.x, start.x - carry.grab.x * full.width, accuracy: 0.01)
        XCTAssertEqual(model.lift.origin.y, start.y - carry.grab.y * full.height, accuracy: 0.01)
    }

    func testAMissFliesToWhereTheDetailsCardLiesNowWhenItMovedDuringTheDrag() async throws {
        try await openHub()
        let full = CGSize(width: SpotTokens.width(columns: 2), height: SpotTokens.height(rows: 1))
        let card = CGRect(x: 700, y: 120, width: full.width, height: full.height)
        let moved = card.offsetBy(dx: -90, dy: 0)
        model.hub.keep(detailsCard: "wide", at: card)
        model.dragItem("wide", to: away, from: model.hub.panelPoint(of: CGPoint(x: card.midX, y: card.midY)))
        model.hub.keep(detailsCard: "wide", at: moved)

        model.dropItem(at: away)

        let home = model.hub.panelPoint(of: CGPoint(x: moved.midX, y: moved.midY))
        XCTAssertEqual(model.lift.origin.x, home.x - full.width / 2, accuracy: 0.01)
        XCTAssertEqual(model.lift.origin.y, home.y - full.height / 2, accuracy: 0.01)
    }

    func testCardsOfThePanelMakeRoomForACardFromTheListAndGoBackWhenItLeaves() async throws {
        try await openHub()
        let home = try XCTUnwrap(place(of: "alpha"))

        model.dragItem("wide", to: point(at: home.cell))

        XCTAssertEqual(model.drag?.placement?.cell, home.cell)
        XCTAssertNotEqual(place(of: "alpha")?.cell, home.cell)
        model.dragItem("wide", to: away)
        XCTAssertEqual(place(of: "alpha"), home)
        model.dropItem(at: away)
        XCTAssertNil(place(of: "wide"))
    }

    func testAStoreCardWaitsInItsSlotUntilItsSpotIsInstalled() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        let cell = try XCTUnwrap(place(of: "alpha")).cell
        model.show(tab: .store)
        model.dragItem("clock", to: point(at: cell))

        model.dropItem(at: point(at: cell))

        XCTAssertNil(model.drag)
        XCTAssertEqual(model.hub.session.arrivals.map(\.id), ["clock"])
        XCTAssertEqual(model.hub.session.arrivals.first?.placement.cell, cell)
        XCTAssertNotEqual(place(of: "alpha")?.cell, cell)
        try await wait("clock lands in its slot", until: { place(of: "clock")?.cell == cell })
        try await wait("no card waits", until: { model.hub.session.arrivals.isEmpty })
    }

    func testATileOfACardOnThePanelMovesThatCardAndAMissLeavesItWhereItWas() async throws {
        try await openHub()
        let home = try XCTUnwrap(place(of: "alpha")).cell
        let cell = try freeCell

        model.dragItem("alpha", to: away)
        XCTAssertEqual(model.carry?.entry.id, "alpha")
        model.dropItem(at: away)
        XCTAssertEqual(place(of: "alpha")?.cell, home)

        model.dragItem("alpha", to: point(at: cell))
        model.dropItem(at: point(at: cell))
        XCTAssertEqual(place(of: "alpha")?.cell, cell)
        XCTAssertNil(model.carry)
    }

    func testACardMovedWhileAStoreCardHoldsAnotherCardsPlaceIsTheOneThatMoves() async throws {
        try script("beta", toml: "title = 'Beta'", "")
        try script("gamma", toml: "title = 'Gamma'", "")
        try await openHub()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        let last = PanelCell(row: SpotTokens.leastRows - 1, column: model.panel.columns - 1)
        model.moveSpot("alpha", to: last)
        let gamma = try XCTUnwrap(place(of: "gamma"))
        model.show(tab: .store)
        model.dragItem("clock", to: point(at: last))
        model.dropItem(at: point(at: last))
        XCTAssertEqual(place(of: "alpha")?.row, SpotTokens.leastRows)
        let cell = try XCTUnwrap(model.openRows.freeCells.last { $0.row < last.row - 1 && $0.column == 0 })

        model.moveSpot("beta", to: cell)

        XCTAssertEqual(place(of: "beta")?.cell, cell)
        XCTAssertEqual(place(of: "gamma"), gamma)
        model.dragItem("gamma", to: away)
        model.dropItem(at: point(at: gamma.cell))
        XCTAssertEqual(model.lift.origin.x, SpotTokens.panelOrigin().x + gamma.rect.minX, accuracy: 0.01)
        let beta = try XCTUnwrap(place(of: "beta")).size
        model.packPanel()
        XCTAssertEqual(place(of: "beta")?.size, beta)
        try await wait("clock is installed", until: { model.hub.session.arrivals.isEmpty })
    }

    func testAnInstalledCardShowsWhileAnotherCardIsStillCarried() async throws {
        try await openHub()
        try await wait("Discover lists the store", until: { model.hub.store.contains { $0.id == "ticker" } })
        let wide = try freeCell
        model.moveSpot("alpha", to: try XCTUnwrap(model.openRows.freeCells.first))
        let small = try XCTUnwrap(model.openRows.freeCells.first { $0 != wide && $0 != PanelCell(row: wide.row, column: wide.column + 1) })
        model.show(tab: .store)
        model.dragItem("clock", to: point(at: small))
        model.dropItem(at: point(at: small))

        model.dragItem("ticker", to: point(at: wide))

        try await wait("clock lies in its slot", until: { place(of: "clock")?.cell == small })
        XCTAssertEqual(model.drag?.id, "ticker")
        XCTAssertEqual(model.drag?.placement?.cell, wide)
        model.cancelDrag()
    }

    func testACardPickedUpWhileAnotherFliesHomeGivesThatOneItsTileBack() async throws {
        try await openHub()
        host.heldEnds = []
        model.dragItem("wide", to: away)
        model.dropItem(at: away)
        XCTAssertEqual(model.hub.session.lifted, "wide")

        model.dragSpot("alpha", by: CGSize(width: 1, height: 0))

        XCTAssertNil(model.hub.session.lifted)
        model.dropSpot(by: .zero)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.hub.session.lifted)
    }

    private func dropWatch() async throws -> PanelCell {
        try await openHub()
        try await wait("Discover lists the store", until: { model.hub.store.contains { $0.id == "watch" } })
        let cell = try freeCell
        model.show(tab: .store)
        model.dragItem("watch", to: point(at: cell))
        model.dropItem(at: point(at: cell))
        try await wait("Openspot asks", until: { model.hubStore?.ask != nil })
        return cell
    }

    func testADroppedSpotWithAWarningAsksFirstAndWaitsInItsSlot() async throws {
        let cell = try await dropWatch()

        guard case .install(let review)? = model.hubStore?.ask else { return XCTFail("No question of the install") }
        XCTAssertEqual(review.name, "Watch")
        XCTAssertNotNil(review.author)
        XCTAssertEqual(review.warnings.map(\.words), ["Full access", "Runs by itself"])
        XCTAssertEqual(review.warnings.map(\.detail), ["Reads your files.", "Every 60 seconds"])
        XCTAssertTrue(review.isRisky)
        XCTAssertEqual(model.hub.session.arrivals.map(\.id), ["watch"])
        XCTAssertNil(place(of: "watch"))

        await model.hubStore?.confirm()

        try await wait("watch lands in its slot", until: { place(of: "watch")?.cell == cell && model.hub.session.arrivals.isEmpty })
    }

    func testCancelOfTheQuestionInstallsNothingAndSendsTheCardHome() async throws {
        _ = try await dropWatch()
        host.heldEnds = []
        host.motionLength = { _ in 60 }

        model.hubStore?.dismissAsk()

        try await wait("the slot is free", until: { model.hub.session.arrivals.isEmpty })
        XCTAssertEqual(model.carry?.entry.id, "watch")
        XCTAssertEqual(model.hub.session.lifted, "watch")
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.carry)
        XCTAssertNil(model.hub.session.lifted)
        XCTAssertNil(place(of: "watch"))
        XCTAssertNil(model.hubStore?.ask)
    }

    func testReviewOfTheQuestionOpensThePageAndInstallsNothing() async throws {
        _ = try await dropWatch()

        model.reviewAsked()

        try await wait("its page opens", until: { model.hubStore?.page?.id == "watch" && model.hub.session.arrivals.isEmpty })
        XCTAssertNil(place(of: "watch"))
        XCTAssertNil(model.hubStore?.ask)
    }

    func testASpotThatChangedSinceTheQuestionIsAskedAgainAndNotInstalled() async throws {
        _ = try await dropWatch()
        try "#!/bin/sh\necho two\n".writeScript(to: storeCopy.appendingPathComponent("watch.spot/watch.sh"), toml: "title = 'Watch'\nuses = { full-access = 'Reads your files.' }\n[on]\nevery = 30")
        try storeCopy.appendingPathComponent("watch.spot").signSpot()

        await model.hubStore?.confirm()

        guard case .install(let review)? = model.hubStore?.ask else { return XCTFail("No question of the new version") }
        XCTAssertEqual(review.warnings.last?.detail, "Every 30 seconds")
        XCTAssertEqual(model.hub.session.arrivals.map(\.id), ["watch"])
        XCTAssertNil(place(of: "watch"))
        model.hubStore?.dismissAsk()
        try await wait("no card waits", until: { model.hub.session.arrivals.isEmpty })
    }

    func testTheHubThatClosesOverTheQuestionInstallsNothing() async throws {
        _ = try await dropWatch()
        let store = model.hubStore

        model.closeHub(givesPanel: true)

        XCTAssertNil(store?.ask)
        XCTAssertNil(place(of: "watch"))
    }

    func testASpotThatRunsOnlyWhileItIsInUseHasNoWarningAndOneThatRunsOnItsOwnHas() throws {
        func warnings(_ id: String, _ toml: String) throws -> [String?] {
            try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("made/\(id).spot/\(id).sh"), toml: toml)
            return try ReviewSpot(spot: SpotPackage(paths: ["\(id).spot"], in: folder.appendingPathComponent("made")), folder: spots).warnings.map(\.detail)
        }

        XCTAssertEqual(try warnings("used", "title = 'Used'\nmode = 'stay'"), [])
        XCTAssertEqual(try warnings("alone", "title = 'Alone'\n[on]\nevery = 60"), ["Every 60 seconds"])
    }
}
