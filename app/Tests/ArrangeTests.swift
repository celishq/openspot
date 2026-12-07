import XCTest
@testable import OpenspotCore

@MainActor
final class ArrangeTests: PanelCase {
    private var order: [String] {
        model.visible.map(\.id)
    }

    private var shelf: [String] {
        model.shelf.spots.map(\.id)
    }

    private func place(of id: String) -> SpotPlacement? {
        model.visible.firstIndex { $0.id == id }.map { model.placements[$0] }
    }

    private func point(of cell: PanelCell) -> CGPoint {
        let rect = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
        let origin = SpotTokens.panelOrigin()
        return CGPoint(x: origin.x + rect.minX, y: origin.y + rect.minY)
    }


    private func toward(_ cell: PanelCell, of id: String = "zeta") -> CGSize {
        let start = model.shelf.origin(of: id) ?? .zero
        let target = point(of: cell)
        return CGSize(width: target.x - start.x, height: target.y - start.y)
    }

    private func cards(_ indices: [Int]?) -> [ShelfCard] {
        guard let layout = model.shelf.layout else { return [] }
        let spots = model.shelf.spots
        return (indices ?? []).map { ShelfCard(entry: spots[$0], size: layout.sizes[$0], rect: layout.rects[$0], sizes: layout.sizes(at: $0)) }
    }

    private func spots(_ names: [String], title: (String) -> String = { $0.capitalized }) async throws {
        for name in names { try script(name, toml: "title = '\(title(name))'", "") }
        await model.reload()
    }

    private func arrangeWithOff(_ off: [String], on: [String]) async throws {
        model.dragRest = .zero
        for name in off { try TestSpot(toml: "title = '\(name.capitalized)'", body: "").write(to: spots.spotFile(name)) }
        try await spots(on)
        model.shelf.place(screen: CGSize(width: 1440, height: 900), windowOrigin: CGPoint(x: 520, y: 40))
        model.arrange()
    }

    func testArrangeListsYourSpotsOffThePanelByName() async throws {
        try await arrangeWithOff(["zeta", "alpha", "mango"], on: ["a", "b"])

        XCTAssertTrue(model.arranging == .full)
        XCTAssertEqual(Set(order), ["a", "b"])
        XCTAssertEqual(model.shelf.offPanel.map(\.id), ["alpha", "mango", "zeta"])
        XCTAssertEqual(shelf, ["alpha", "mango", "zeta"])
    }

    func testTypingKeepsOnlyTheMatchesInTheSameOrder() async throws {
        try await arrangeWithOff(["snooze", "tabs", "snoozetab", "notes"], on: ["a"])

        model.searchShelf("sn")

        XCTAssertEqual(model.shelf.query, "sn")
        XCTAssertEqual(shelf, ["snooze", "snoozetab"])
        model.searchShelf("")
        XCTAssertEqual(shelf, ["notes", "snooze", "snoozetab", "tabs"])
    }

    func testTheShelfFindsSpotsByWordsInAnyOrderAndByInitialsAsThePanelDoes() async throws {
        model.dragRest = .zero
        try await spots(["wordcount", "soundwave"]) { ["wordcount": "Word Count", "soundwave": "Sound Wave"][$0] ?? $0 }
        for id in ["wordcount", "soundwave"] { model.takeOffPanel(id) }
        model.shelf.place(screen: CGSize(width: 1440, height: 900), windowOrigin: CGPoint(x: 520, y: 40))
        model.arrange()

        model.searchShelf("count word")
        XCTAssertEqual(shelf, ["wordcount"])
        model.searchShelf("sw")
        XCTAssertEqual(shelf, ["soundwave"])
    }

    func testAScrollTellsTheReaderOfTheCardsInSightOnlyWhenOtherCardsComeIntoSight() async throws {
        let off = (0..<120).map { "spot\($0)" }
        try await arrangeWithOff(off, on: ["a"])
        let layout = try XCTUnwrap(model.shelf.layout)
        XCTAssertEqual(model.shelf.inSight, cards(layout.inSight(scroll: 0)))
        XCTAssertLessThan(model.shelf.inSight.count, off.count)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.shelf.inSight } onChange: { changed = true }

        model.shelf.scrolled(to: 4)
        XCTAssertFalse(changed)

        model.shelf.scrolled(to: layout.height)
        XCTAssertTrue(changed)
        XCTAssertEqual(model.shelf.inSight, cards(layout.inSight(scroll: layout.height)))
    }

    func testASearchThatShortensTheShelfShowsItsCardsWithNoScrollOfItsOwn() async throws {
        let off = (0..<120).map { "spot\($0)" }
        try await arrangeWithOff(off, on: ["a"])
        model.shelf.scrolled(to: try XCTUnwrap(model.shelf.layout).height)

        model.searchShelf("spot1")

        XCTAssertFalse(model.shelf.spots.isEmpty)
        XCTAssertEqual(model.shelf.inSight, cards(Array(model.shelf.spots.indices)))
    }

    func testEditSpotsThatEndsKeepsTheCardsInSightWhereTheShelfWasAndOpensAtItsTop() async throws {
        let off = (0..<120).map { "spot\($0)" }
        try await arrangeWithOff(off, on: ["a"])
        let layout = try XCTUnwrap(model.shelf.layout)
        let bottom = layout.lastScroll
        XCTAssertGreaterThan(bottom, 0)
        model.shelf.scrolled(to: bottom)

        model.endArranging(moving: false)
        XCTAssertEqual(model.shelf.scroll, bottom)
        XCTAssertEqual(model.shelf.inSight, cards(model.shelf.layout?.inSight(scroll: bottom)))

        model.arrange()
        XCTAssertEqual(model.shelf.scroll, 0)
        XCTAssertEqual(model.shelf.inSight, cards(model.shelf.layout?.inSight(scroll: 0)))
    }

    func testArrangeOpensFromPanelEditAndEscapeEndsIt() async throws {
        try await spots(["a"])

        model.arrange()
        XCTAssertTrue(model.arranging == .full)
        XCTAssertFalse(model.handleKey(ActionKey(name: "s")))
        model.searchShelf("x")

        XCTAssertTrue(model.handleKey(escape))
        XCTAssertFalse(model.isArranging)
        XCTAssertEqual(model.shelf.query, "")
        XCTAssertEqual(host.arranged, [true, false])
    }

    func testInArrangeTheSideArrowsMoveTheSelectionWhileTheShelfSearchIsEmpty() async throws {
        try await spots(["a", "b", "c"])
        model.arrange()
        let start = try XCTUnwrap(model.placements.firstIndex { $0.column == 0 })

        model.selected = start
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        let next = model.selected
        XCTAssertNotEqual(next, start)
        XCTAssertTrue(model.handleKey(ActionKey(name: "left")))
        XCTAssertEqual(model.selected, start)

        model.searchShelf("x")
        XCTAssertFalse(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.selected, start)
    }

    func testInArrangeCommandAndAnArrowJumpAsFarAsTheArrowsGoThatWay() async throws {
        let names = (1...12).map { "card\($0)" }
        try await spots(names)
        _ = try model.files.config.change { $0.arrangement.arrange(names) }
        await model.reload()
        model.arrange()
        XCTAssertGreaterThan(model.visible.count, 8)
        let ways = ["right": (1, 0), "down": (0, 1), "left": (-1, 0), "up": (0, -1)]
        for start in [0, model.visible.count - 1] {
            for name in ["right", "down", "left", "up"] {
                let (dx, dy) = ways[name]!
                var far = start
                while let next = model.panel.neighbour(of: far, in: model.placements, dx: dx, dy: dy) { far = next }
                model.selected = start

                XCTAssertTrue(model.handleKey(ActionKey(name: name, isCommand: true)))
                XCTAssertEqual(model.selected, far, "\(name) from \(start)")
            }
        }
    }

    func testASpotDraggedOntoAFreeSlotIsPinnedThereInTheSizeOfTheSlot() async throws {
        try await arrangeWithOff(["zeta"], on: ["a"])
        let slot = PanelCell(row: 0, column: 3)

        model.dragShelfSpot("zeta", by: toward(slot))

        XCTAssertEqual(model.carry?.entry.id, "zeta")
        XCTAssertEqual(model.carry?.size, .small)
        XCTAssertEqual(model.pin?.target, .slot(slot, .small))

        model.dropShelfSpot(by: toward(slot))

        XCTAssertNil(model.pin)
        XCTAssertEqual(place(of: "zeta")?.cell, slot)
        XCTAssertEqual(place(of: "zeta")?.size, .small)
        XCTAssertEqual(place(of: "a")?.cell, PanelCell(row: 0, column: 0))
        XCTAssertEqual(shelf, [])
        XCTAssertEqual(model.files.config.read().arrangement.isOnPanel(of: "zeta"), true)
    }

    func testACarriedCardThatChangesItsCellAndSizeTellsNoReaderOfWhichCardIsCarried() async throws {
        try await arrangeWithOff(["zeta"], on: ["a"])
        model.dragShelfSpot("zeta", by: CGSize(width: 10, height: 10))
        XCTAssertEqual(model.carried, "zeta")
        XCTAssertEqual(model.carry?.size, .wide)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.carried } onChange: { changed = true }

        model.dragShelfSpot("zeta", by: toward(PanelCell(row: 0, column: 3)))

        XCTAssertEqual(model.carry?.size, .small)
        XCTAssertFalse(changed)
        host.heldEnds = []
        model.dropShelfSpot(by: toward(PanelCell(row: 0, column: 3)))
        XCTAssertEqual(model.carried, "zeta")
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.carried)
    }

    func testASpotOverTheShelfKeepsItsOwnSizeAndADropThereLeavesItOff() async throws {
        try await arrangeWithOff(["zeta"], on: ["a"])

        model.dragShelfSpot("zeta", by: CGSize(width: 10, height: 10))

        XCTAssertNil(model.pin?.target)
        XCTAssertEqual(model.carry?.size, .wide)

        model.dropShelfSpot(by: CGSize(width: 10, height: 10))

        XCTAssertNil(model.pin)
        XCTAssertEqual(order, ["a"])
        XCTAssertEqual(shelf, ["zeta"])
    }

    func testASpotDraggedOverACardPushesItAsideAndTheDropKeepsBoth() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let cell = try XCTUnwrap(place(of: "b")).cell

        model.dragShelfSpot("zeta", by: toward(cell))

        XCTAssertEqual(model.pin?.target, .slot(cell, .wide))
        XCTAssertNotEqual(place(of: "b")?.cell, cell)
        XCTAssertEqual(model.pin?.landing, SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .wide).rect)

        model.dropShelfSpot(by: toward(cell))

        XCTAssertEqual(Set(order), ["a", "b", "zeta"])
        XCTAssertEqual(place(of: "zeta")?.cell, cell)
        XCTAssertNotEqual(place(of: "b")?.cell, cell)
        XCTAssertEqual(shelf, [])
        XCTAssertNotEqual(model.files.config.read().arrangement.isOnPanel(of: "b"), false)
    }

    func testAfterAPinAndAResizeTheNextSpotStillDragsIn() async throws {
        try await arrangeWithOff(["yak", "zeta"], on: ["a"])
        let slot = PanelCell(row: 1, column: 0)
        model.dragShelfSpot("zeta", by: toward(slot))
        model.dropShelfSpot(by: toward(slot))
        try await wait("zeta lands", until: { model.landing == nil && model.carry == nil })

        model.resizeSpot("zeta", by: CGSize(width: -SpotTokens.cell, height: 0))
        model.dropResize()
        XCTAssertEqual(place(of: "zeta")?.size, .small)
        try await wait("the resize lands", until: { model.gesture == nil && model.landing == nil && model.carry == nil })

        model.dragShelfSpot("yak", by: toward(PanelCell(row: 2, column: 0), of: "yak"))
        XCTAssertEqual(model.pin?.id, "yak")
        XCTAssertNotNil(model.pin?.target)
        model.dropShelfSpot(by: toward(PanelCell(row: 2, column: 0), of: "yak"))
        XCTAssertTrue(order.contains("yak"))

        model.dragSpot("zeta", by: CGSize(width: SpotTokens.cell * 2, height: 0))
        XCTAssertEqual(model.drag?.id, "zeta")
    }

    func testTheCardsGiveWayOnlyOnceThePointerRests() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        model.dragRest = .seconds(30)
        let cell = try XCTUnwrap(place(of: "b")).cell

        model.dragShelfSpot("zeta", by: toward(cell))
        model.dragShelfSpot("zeta", by: toward(PanelCell(row: 0, column: 0)))
        model.dragShelfSpot("zeta", by: toward(cell))

        XCTAssertEqual(place(of: "b")?.cell, cell)
        model.dropShelfSpot(by: toward(cell))

        XCTAssertEqual(place(of: "zeta")?.cell, cell)
        XCTAssertNotEqual(place(of: "b")?.cell, cell)
    }

    func testADragThatLeavesThePanelPutsThePushedCardsBack() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let cell = try XCTUnwrap(place(of: "b")).cell

        model.dragShelfSpot("zeta", by: toward(cell))
        model.dragShelfSpot("zeta", by: CGSize(width: 10, height: 10))

        XCTAssertNil(model.pin?.target)
        XCTAssertEqual(place(of: "b")?.cell, cell)
    }

    func testACardDroppedOutsideThePanelFliesIntoItsShelfSlotNotBackToThePanel() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let away = CGSize(width: -900, height: 40)
        let home = try XCTUnwrap(place(of: "a")).rect.origin
        let panel = SpotTokens.panelOrigin()
        model.dragSpot("a", by: away)
        XCTAssertEqual(model.lift.origin, CGPoint(x: panel.x + home.x + away.width, y: panel.y + home.y + away.height))
        host.heldEnds = []

        model.dropSpot(by: away)

        XCTAssertEqual(order, ["b"])
        XCTAssertEqual(shelf, ["a"])
        XCTAssertEqual(model.landing, "a")
        XCTAssertEqual(model.lift.origin, model.shelf.origin(of: "a"))

        host.heldEnds?.forEach { $0() }

        XCTAssertNil(model.landing)
        XCTAssertNil(model.carry)
    }

    func testACarriedSpotIsOverTheShelfExceptOverAPanelCell() async throws {
        try await arrangeWithOff(["alpha", "zeta"], on: ["a"])
        let slot = PanelCell(row: 0, column: 3)

        model.dragShelfSpot("zeta", by: CGSize(width: 10, height: 10))
        XCTAssertEqual(model.carry?.isOverShelf, true)

        model.dragShelfSpot("zeta", by: toward(slot))
        XCTAssertEqual(model.carry?.isOverShelf, false)

        model.dragShelfSpot("zeta", by: CGSize(width: 10, height: 10))
        host.heldEnds = []
        model.dropShelfSpot(by: CGSize(width: 10, height: 10))
        XCTAssertEqual(model.carry?.isOverShelf, true)

        host.heldEnds?.forEach { $0() }
        model.dragSpot("a", by: .zero)
        XCTAssertEqual(model.carry?.isOverShelf, false)
    }

    func testAShelfSpotDroppedOnTheShelfFliesIntoItsNewSlot() async throws {
        try await arrangeWithOff(["alpha", "zeta"], on: ["a"])
        let alpha = try XCTUnwrap(model.shelf.origin(of: "alpha"))
        let zeta = try XCTUnwrap(model.shelf.origin(of: "zeta"))
        let move = CGSize(width: alpha.x - zeta.x, height: alpha.y - zeta.y)
        model.dragShelfSpot("zeta", by: move)
        host.heldEnds = []

        model.dropShelfSpot(by: move)

        XCTAssertNil(model.pin)
        XCTAssertEqual(model.landing, "zeta")
        XCTAssertEqual(model.lift.origin, alpha)
        XCTAssertEqual(model.shelf.origin(of: "zeta"), alpha)
        XCTAssertNotEqual(model.shelf.origin(of: "alpha"), alpha)

        host.heldEnds?.forEach { $0() }

        XCTAssertNil(model.landing)
        XCTAssertNil(model.carry)
    }

    func testAnAppSpotDraggedOutsideThePanelInArrangeGoesToTheShelf() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/new.sh"), toml: "title = 'New spot'")
        try await arrangeWithOff([], on: ["a"])
        let id = try XCTUnwrap(model.visible.first { $0.spot.name == "New spot" }?.id)
        let away = CGSize(width: -900, height: 40)

        model.dragSpot(id, by: away)
        model.dropSpot(by: away)

        XCTAssertFalse(order.contains(id))
        XCTAssertEqual(shelf, [id])
    }

    private func away(_ id: String, to target: CGPoint) throws -> CGSize {
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == id })
        let rect = model.placements[index].rect
        let origin = SpotTokens.panelOrigin()
        return CGSize(width: target.x - origin.x - rect.minX, height: target.y - origin.y - rect.minY)
    }

    func testAPinnedShelfSpotLeavesItsSlotAndTheOthersHoldStill() async throws {
        try await arrangeWithOff(["alpha", "mango", "zeta"], on: ["a"])
        let alpha = model.shelf.origin(of: "alpha")
        let zeta = model.shelf.origin(of: "zeta")

        model.top("mango")

        XCTAssertEqual(shelf, ["alpha", "zeta"])
        XCTAssertEqual(model.shelf.origin(of: "alpha"), alpha)
        XCTAssertEqual(model.shelf.origin(of: "zeta"), zeta)
    }

    func testACardDroppedOnTheShelfTakesTheSlotUnderIt() async throws {
        try await arrangeWithOff(["alpha", "mango", "zeta"], on: ["a", "b"])
        let alpha = try XCTUnwrap(model.shelf.origin(of: "alpha"))
        let move = try away("b", to: alpha)

        model.dragSpot("b", by: move)
        model.dropSpot(by: move)

        XCTAssertEqual(order, ["a"])
        XCTAssertEqual(model.shelf.origin(of: "b"), alpha)
        XCTAssertNotEqual(model.shelf.origin(of: "alpha"), alpha)
    }

    func testACardDroppedPastTheEndOfASideFallsToItsEnd() async throws {
        try await arrangeWithOff(["alpha"], on: ["a", "b"])
        let alpha = try XCTUnwrap(model.shelf.origin(of: "alpha"))
        let move = try away("b", to: CGPoint(x: alpha.x, y: alpha.y + 600))

        model.dragSpot("b", by: move)
        model.dropSpot(by: move)

        let b = try XCTUnwrap(model.shelf.origin(of: "b"))
        XCTAssertEqual(model.shelf.origin(of: "alpha"), alpha)
        XCTAssertLessThan(b.y, alpha.y + 600)
        XCTAssertGreaterThan(b.y, alpha.y)
    }

    func testAShelfCardResizesInItsSlotAndKeepsTheSizeOnThePanel() async throws {
        try await arrangeWithOff(["alpha", "zeta"], on: ["a"])
        let zeta = try XCTUnwrap(model.shelf.origin(of: "zeta"))
        let down = CGSize(width: 0, height: SpotTokens.cell + SpotTokens.rowGap)

        model.resizeSpot("zeta", by: down)
        XCTAssertEqual(model.resizeSize, .square)
        XCTAssertEqual(model.shelf.size(of: "zeta"), .square)

        model.dropResize()

        XCTAssertNil(model.resizeSize)
        XCTAssertEqual(model.shelf.origin(of: "zeta"), zeta)
        XCTAssertEqual(model.shelf.size(of: "zeta"), .square)
        XCTAssertEqual(model.files.config.read().arrangement.size(of: "zeta"), .square)
        XCTAssertEqual(order, ["a"])
    }

    func testAShelfCardGrowsNoWiderThanItsColumn() async throws {
        try await arrangeWithOff(["zeta"], on: ["a"])
        let layout = try XCTUnwrap(model.shelf.layout)
        let columns = layout[layout.slots[0].side].columns

        model.resizeSpot("zeta", by: CGSize(width: 10_000, height: 10_000))

        XCTAssertLessThanOrEqual(try XCTUnwrap(model.resizeSize).columns, columns)
        XCTAssertEqual(model.shelf.inSight.first?.sizes.allSatisfy { $0.columns <= columns }, true)
        model.cancelResize()
        XCTAssertEqual(model.shelf.size(of: "zeta"), .wide)
    }

    func testAShelfResizeTellsNoReaderOfThePanelsGesture() async throws {
        try await arrangeWithOff(["zeta"], on: ["a"])
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = (model.drag, model.resize, model.pin) } onChange: { changed = true }

        model.resizeSpot("zeta", by: CGSize(width: 0, height: SpotTokens.cell + SpotTokens.rowGap))
        model.dropResize()

        XCTAssertEqual(model.shelf.size(of: "zeta"), .square)
        XCTAssertFalse(changed)
    }

    func testEscDuringAShelfResizePutsTheSizeBackAndKeepsArrange() async throws {
        try await arrangeWithOff(["zeta"], on: ["a"])

        model.resizeSpot("zeta", by: CGSize(width: 0, height: SpotTokens.cell + SpotTokens.rowGap))
        XCTAssertEqual(model.shelf.size(of: "zeta"), .square)

        XCTAssertTrue(model.handleKey(escape))

        XCTAssertTrue(model.arranging == .full)
        XCTAssertNil(model.resizedShelfCard)
        XCTAssertEqual(model.shelf.size(of: "zeta"), .wide)
    }

    func testReopeningArrangePacksTheShelfByNameAgain() async throws {
        try await arrangeWithOff(["alpha", "mango", "zeta"], on: ["a"])
        let alpha = model.shelf.origin(of: "alpha")
        let mango = model.shelf.origin(of: "mango")
        _ = model.top("alpha")
        XCTAssertNotEqual(model.shelf.origin(of: "mango"), alpha)

        model.endArranging()
        model.arrange()

        XCTAssertEqual(shelf, ["mango", "zeta"])
        XCTAssertEqual(model.shelf.origin(of: "mango"), alpha)
        XCTAssertNotEqual(model.shelf.origin(of: "mango"), mango)
    }

    func testASpotThatNobodyPutOnThePanelStaysOffUntilItIsPutOnTop() async throws {
        try TestSpot(toml: "title = 'New'", body: "").write(to: spots.spotFile("new"))
        try await spots(["a", "b"])
        XCTAssertEqual(Set(order), ["a", "b"])

        model.takeOffPanel("a")
        XCTAssertEqual(order, ["b"])

        XCTAssertEqual(model.top("new"), .placed(off: []))
        XCTAssertEqual(Set(order), ["b", "new"])
        XCTAssertEqual(place(of: "new").map { PanelCell(row: $0.row, column: $0.column) }, PanelCell(row: 0, column: 0))

        XCTAssertEqual(model.top("a"), .placed(off: []))
        XCTAssertEqual(order.first, "a")
        XCTAssertEqual(Set(order), ["a", "b", "new"])
        XCTAssertEqual(model.shelf.offPanel.map(\.id), [])
        XCTAssertEqual(model.top("nope"), .unknown)
    }

    func testAFullPanelSwapsTheCardUnderTheDropUnlessItCannotLeave() {
        let panel = PanelLayout(columns: 4, rows: 1)
        let cards = [SpotPlacement(index: 0, row: 0, column: 0, size: .wide), SpotPlacement(index: 1, row: 0, column: 2, size: .wide)]
        let pin = SpotPin(id: "zeta", start: .zero, size: .wide, choices: SpotSize.all, panel: panel, placements: cards, ids: [nil, "b"])

        XCTAssertNil(pin.moved(by: .zero).target)
        XCTAssertEqual(pin.moved(by: CGSize(width: cards[1].rect.minX, height: 0)).target, .swap("b", PanelCell(row: 0, column: 2), .wide))
        XCTAssertEqual(pin.moved(by: CGSize(width: cards[1].rect.minX, height: 0)).layout, cards)
    }

    func testAPinThatFitsPushesTheCardsAsTheHeldDragDoes() {
        let panel = PanelLayout(columns: 4, rows: 2)
        let card = SpotPlacement(index: 0, row: 0, column: 0, size: .wide)
        let pin = SpotPin(id: "zeta", start: .zero, size: .wide, choices: SpotSize.all, panel: panel, placements: [card], ids: [nil])

        let moved = pin.moved(by: .zero)

        XCTAssertEqual(moved.target, .slot(PanelCell(row: 0, column: 0), .wide))
        XCTAssertEqual(moved.layout, [SpotPlacement(index: 0, row: 0, column: 2, size: .wide)])
    }

    func testPackMovesEachCardUpIntoTheGapsInReadingOrder() async throws {
        try await arrangeWithOff([], on: ["a", "b", "c"])
        let home = ["a", "b", "c"].map { place(of: $0)?.cell }
        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        XCTAssertNotEqual(place(of: "b")?.cell, home[1])

        model.packPanel()

        XCTAssertEqual(["a", "c", "b"].map { place(of: $0)?.cell }, home)
    }

    func testUndoTakesBackEachChangeOfTheLayoutMadeInArrange() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let home = place(of: "b")?.cell
        XCTAssertFalse(model.canUndoArrange)

        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        model.takeOffPanel("a")
        XCTAssertFalse(order.contains("a"))

        XCTAssertTrue(model.handleKey(ActionKey(name: "z", isCommand: true)))
        XCTAssertTrue(order.contains("a"))
        model.undoArrange()
        XCTAssertEqual(place(of: "b")?.cell, home)
        XCTAssertFalse(model.canUndoArrange)
    }

    func testANewArrangeStartsWithNothingToUndo() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        XCTAssertTrue(model.canUndoArrange)

        model.endArranging(moving: false)
        model.arrange()

        XCTAssertFalse(model.canUndoArrange)
    }

    func testPlusPutsASpotOfTheShelfInTheFirstFreeCellAndMovesNoOtherCard() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let before = ["a", "b"].map { place(of: $0)?.cell }
        let free = try XCTUnwrap(model.freeCells.first)

        model.addToPanel("zeta")

        XCTAssertEqual(place(of: "zeta")?.cell, free)
        XCTAssertEqual(["a", "b"].map { place(of: $0)?.cell }, before)
        XCTAssertFalse(shelf.contains("zeta"))
    }
}
