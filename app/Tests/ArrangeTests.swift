import XCTest
@testable import OpenspotCore

@MainActor
final class ArrangeTests: PanelCase {
    private var order: [String] {
        model.visible.map(\.id)
    }

    private var offPanel: [String] {
        model.panelSpots().filter { !$0.isOnPanel }.map(\.id)
    }

    private func place(of id: String) -> SpotPlacement? {
        model.visible.firstIndex { $0.id == id }.map { model.placements[$0] }
    }

    private func spots(_ names: [String], title: (String) -> String = { $0.capitalized }) async throws {
        for name in names { try script(name, toml: "title = '\(title(name))'", "") }
        await model.reload()
    }

    private func arrangeWithOff(_ off: [String], on: [String]) async throws {
        model.dragRest = .zero
        for name in off { try TestSpot(toml: "title = '\(name.capitalized)'", body: "").write(to: spots.spotFile(name)) }
        try await spots(on)
        model.arrange()
    }

    func testArrangeListsYourSpotsOffThePanelByName() async throws {
        try await arrangeWithOff(["zeta", "alpha", "mango"], on: ["a", "b"])

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(Set(order), ["a", "b"])
        XCTAssertEqual(offPanel, ["alpha", "mango", "zeta"])
    }

    func testEscapeLeavesTheHubOpen() async throws {
        try await spots(["a"])

        model.arrange()
        XCTAssertTrue(model.isHubOpen)
        XCTAssertFalse(model.handleKey(ActionKey(name: "s")))

        XCTAssertFalse(model.handleKey(escape))
        XCTAssertEqual(model.arranging, .hub)
        XCTAssertEqual(host.arranged, [true])
    }

    func testEndingArrangeFromInsideGivesThePanelBack() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()

        model.closeHub(givesPanel: true)

        XCTAssertEqual(host.arranged, [true, false])
        XCTAssertEqual(host.stows, [true, false])
        XCTAssertTrue(model.isShown)
        XCTAssertFalse(model.raisePanel())
    }

    func testTheHubOpensAsAWindowAndThePanelLeavesInThePressWithNoMotion() async throws {
        try await spots(["a"])
        model.isShown = true
        host.rooms = []
        host.motions = []

        model.arrange()

        XCTAssertEqual(host.rooms, ["open hub", "stow"])
        XCTAssertEqual(host.motions, [nil])
        XCTAssertEqual(model.menuHome, .hub)
    }

    func testClosingTheHubLeavesThePanelClosed() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        host.rooms = []

        model.closeHub()

        XCTAssertEqual(host.rooms, ["close hub"])
        XCTAssertEqual(host.dismissals, 1)
        XCTAssertFalse(model.isShown)
        XCTAssertNil(model.arranging)
        XCTAssertEqual(model.menuHome, .panel)
    }

    func testThePanelKeyOverAnOpenHubRaisesThePanelOutOfArrangeAndKeepsTheHubOpen() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        host.rooms = []

        XCTAssertTrue(model.raisePanel())

        XCTAssertTrue(model.isPanelOverHub)
        XCTAssertFalse(model.isHubOpen)
        XCTAssertFalse(model.isArranging)
        XCTAssertEqual(host.rooms, ["show"])
        XCTAssertEqual(model.menuHome, .panel)
        XCTAssertFalse(model.raisePanel())
    }

    func testEachPressWhileTheHubIsInFrontAsksForAStillOfTheCopyAndTheRaiseDrawsNone() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        let draws = host.paneDraws
        model.show(tab: .spots)
        XCTAssertEqual(host.paneDraws, draws + 1)
        let context = try XCTUnwrap(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let still = try XCTUnwrap(context.makeImage())
        model.keepPaneStill(still)

        model.raisePanel()

        XCTAssertEqual(host.paneDraws, draws + 1)
        XCTAssertTrue(model.hub.paneStill === still)
        model.keepPaneStill(try XCTUnwrap(context.makeImage()))
        XCTAssertTrue(model.hub.paneStill === still)
        model.panelWillHide()
        XCTAssertTrue(model.hub.paneStill === still)
        XCTAssertEqual(host.paneDraws, draws + 2)
    }

    func testThePanelRaisedOverTheHubOpensThroughItsOwnShowSoItFadesIn() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        host.rooms = []

        model.raisePanel()

        XCTAssertFalse(model.isShown)
        XCTAssertEqual(host.rooms, ["show"])
    }

    func testHidingThePanelOverTheHubTakesTheHubBackWithThePanelsSearchGone() async throws {
        try await spots(["a", "b"])
        model.isShown = true
        try await openHub()
        model.raisePanel()
        model.isShown = true
        model.query = "b"
        host.rooms = []

        model.panelWillHide()

        XCTAssertTrue(model.isHubOpen)
        XCTAssertFalse(model.isPanelOverHub)
        XCTAssertEqual(model.query, "")
        XCTAssertEqual(Set(order), ["a", "b"])
        XCTAssertEqual(host.rooms, ["stow"])
        XCTAssertTrue(model.isShown)
    }

    func testOpeningSettingsFromThePanelOverTheHubTakesTheHubBackAsItWas() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        let session = model.hub.session
        model.raisePanel()
        model.query = "a"
        host.rooms = []

        model.arrange(at: .spots)

        XCTAssertEqual(host.rooms, ["stow", "open hub"])
        XCTAssertTrue(model.isHubOpen)
        XCTAssertFalse(model.isPanelOverHub)
        XCTAssertEqual(model.query, "")
        XCTAssertTrue(model.hub.session === session)
    }

    func testARevealFromTheHubRaisesThePanelOverItAndLeavesTheHubOpen() async throws {
        try await spots(["a", "b"])
        model.isShown = true
        try await openHub()
        host.rooms = []

        XCTAssertTrue(model.showCard("b"))

        XCTAssertTrue(model.isPanelOverHub)
        XCTAssertEqual(host.rooms, ["show"])
        XCTAssertEqual(model.visible[model.selection.card ?? -1].id, "b")
    }

    func testAPageASpotPushesFromTheHubRaisesThePanelOverIt() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        host.rooms = []

        XCTAssertTrue(model.push(FlowSheet(spot: "a")))

        XCTAssertTrue(model.isPanelOverHub)
        XCTAssertEqual(host.rooms, ["show"])
    }

    func testClosingTheHubUnderThePanelLeavesThePanelUp() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        model.raisePanel()
        model.isShown = true
        host.rooms = []

        model.closeHub()

        XCTAssertEqual(host.rooms, ["close hub"])
        XCTAssertFalse(model.isPanelOverHub)
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertTrue(model.isShown)
        XCTAssertNil(model.arranging)
    }

    func testAReopenRightAfterACloseOpensTheHubAgain() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()

        model.closeHub()
        model.arrange()

        try await wait("the content fills", until: { model.hub.isFilled })
        XCTAssertEqual(host.arranged, [true, false, true])
        XCTAssertTrue(model.isHubOpen)
    }

    func testTheHubOpensLightAndFillsItsContentInOneCutOnTheFrameAfter() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        model.closeHub()

        model.arrange()

        XCTAssertEqual(host.rooms.suffix(2), ["open hub", "stow"])
        XCTAssertFalse(model.hub.isFilled)
        try await wait("the content fills on the frame after", until: { model.hub.isFilled })
    }

    private let content = CGRect(x: 200, y: 100, width: 1400, height: 800)

    private func openHub() async throws {
        model.arrange()
        try await wait("the content fills on the frame after the window opens", until: { model.hub.isFilled })
    }

    func testACardDraggedFromThePaneTakesTheCanvasScaleInsideThePaneAndItsRealSizeOutside() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.set(columns: 8)
        model.keepHub(window: content)
        model.keepHubPanel(corner: CGPoint(x: 1000, y: 60))
        model.keepCanvas(pane: CGRect(x: 976, y: 36, width: 320, height: 700))
        let scale = model.hub.scale
        XCTAssertEqual(scale, (320 - 2 * SpotTokens.hubMargin) / SpotTokens.width(columns: 8), accuracy: 0.0001)

        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertEqual(model.carry?.scale, scale)
        model.dragSpot("a", by: CGSize(width: -600, height: 0))
        XCTAssertEqual(model.carry?.scale, 1)
        model.dragSpot("a", by: CGSize(width: 4, height: 0))
        XCTAssertEqual(model.carry?.scale, scale)
    }


    func testTheSettingsFactsAreReadAheadSoNoneReachTheHubAfterThePress() async throws {
        try await spots(["a"])
        listen(CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
        model.panelWillShow()
        let book = model.settingsBook
        try await wait("the book reads its facts ahead", until: { book.spots.standing("a") != nil && !book.isReading })
        await book.building?.value
        let builds = book.builds
        model.arrange()
        nonisolated(unsafe) var writes = 0
        withObservationTracking({
            _ = book.spots
            _ = book.rows
            _ = book.access
            _ = model.hub.items
        }, onChange: { writes += 1 })

        XCTAssertTrue(model.hub.items.contains { $0.id == "a" })
        try await wait("the copy shows", until: { model.hub.isFilled })
        XCTAssertEqual(book.builds, builds)
        XCTAssertEqual(writes, 0)
    }


    func testHidingThePaneDropsTheTipOfItsCard() async throws {
        try await spots(["a"])
        model.arrange()
        model.tip = SpotTip(id: "a", anchor: .leadingCorner, text: "Turn off")

        model.togglePane()

        XCTAssertFalse(model.hub.isPaneShown)
        XCTAssertNil(model.tip)
    }

    func testInArrangeTheSideArrowsMoveTheSelection() async throws {
        try await spots(["a", "b", "c"])
        model.arrange()
        let start = try XCTUnwrap(model.placements.firstIndex { $0.column == 0 })

        model.selection = .card(start)
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        let next = model.selection.card
        XCTAssertNotEqual(next, start)
        XCTAssertTrue(model.handleKey(ActionKey(name: "left")))
        XCTAssertEqual(model.selection.card, start)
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
                model.selection = .card(start)

                XCTAssertTrue(model.handleKey(ActionKey(name: name, isCommand: true)))
                XCTAssertEqual(model.selection.card, far, "\(name) from \(start)")
            }
        }
    }

    func testACardDroppedOutsideThePanelLeavesItAndItsCarriedCardGoes() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let away = CGSize(width: -900, height: 40)
        let home = try XCTUnwrap(place(of: "a")).rect.origin
        let panel = SpotTokens.panelOrigin()
        model.dragSpot("a", by: away)
        XCTAssertEqual(model.lift.origin, CGPoint(x: panel.x + home.x + away.width, y: panel.y + home.y + away.height))

        model.dropSpot(by: away)

        XCTAssertEqual(order, ["b"])
        XCTAssertEqual(offPanel, ["a"])
        XCTAssertNil(model.carry)
    }

    func testClosingTheHubTellsNoReaderOfItsSession() async throws {
        try await spots(["a"])
        model.isShown = true
        try await openHub()
        nonisolated(unsafe) var told = false
        withObservationTracking({ _ = model.hub.session }, onChange: { told = true })

        model.closeHub(givesPanel: true)

        XCTAssertFalse(told)
    }

    func testACloseInTheMiddleOfACardDragLeavesNoDropToHideOverTheNextOpen() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertTrue(model.hub.session.showsHideDrop)

        model.closeHub(givesPanel: true)
        model.arrange()

        XCTAssertFalse(model.hub.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
    }

    func testACardPickedUpFromThePaneMakesTheListTheDropThatHidesItAndLightsOnlyWhileTheCardIsOverIt() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.hub.keep(panelCorner: CGPoint(x: 690, y: 90))
        let home = try XCTUnwrap(place(of: "a")).rect
        let panel = SpotTokens.panelOrigin()
        let onList = CGSize(width: 200 - (600 + panel.x + home.midX), height: 0)
        let area = model.hub.dropArea(in: CGSize(width: model.hub.windowWidth, height: 700))
        let onDetails = CGSize(width: area.maxX + 40 - (600 + panel.x + home.midX), height: 0)
        XCTAssertFalse(model.hub.session.showsHideDrop)

        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertTrue(model.hub.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
        XCTAssertEqual(area.width, model.hub.split.list - 2 * area.minX)
        model.dragSpot("a", by: onList)
        XCTAssertTrue(model.isOverHideDrop)
        model.dragSpot("a", by: .zero)
        XCTAssertTrue(model.hub.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
        model.dragSpot("a", by: onDetails)
        XCTAssertFalse(model.isOverHideDrop)
        model.dropSpot(by: onDetails)
        XCTAssertFalse(offPanel.contains("a"))
        model.dragSpot("a", by: onList)
        model.dropSpot(by: onList)

        XCTAssertFalse(model.hub.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
        XCTAssertTrue(offPanel.contains("a"))
    }

    func testAnAppSpotDraggedOutsideThePanelInArrangeLeavesIt() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/new.sh"), toml: "title = 'New spot'")
        try await arrangeWithOff([], on: ["a"])
        let id = try XCTUnwrap(model.visible.first { $0.spot.name == "New spot" }?.id)
        let away = CGSize(width: -900, height: 40)

        model.dragSpot(id, by: away)
        model.dropSpot(by: away)

        XCTAssertFalse(order.contains(id))
        XCTAssertEqual(offPanel, [id])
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
        XCTAssertEqual(offPanel, [])
        XCTAssertEqual(model.top("nope"), .unknown)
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
        XCTAssertFalse(model.settingsBook.undo.canUndo)

        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        model.takeOffPanel("a")
        XCTAssertFalse(order.contains("a"))

        model.undoArrange()
        XCTAssertTrue(order.contains("a"))
        model.undoArrange()
        XCTAssertEqual(place(of: "b")?.cell, home)
        XCTAssertFalse(model.settingsBook.undo.canUndo)
    }

    func testEachChangeOfThePanelInTheHubShowsNoToastAndIsUndoneAndRedoneByTheWindowsUndo() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let undo = model.settingsBook.undo
        let home = place(of: "b")?.cell

        model.takeOffPanel("a")
        XCTAssertEqual(undo.undoActionName, "Remove from Panel")
        undo.undo()
        XCTAssertTrue(order.contains("a"))
        undo.redo()
        XCTAssertFalse(order.contains("a"))
        model.addToPanel("zeta")
        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        model.packPanel()
        model.set(columns: 6)
        XCTAssertEqual(host.confirms, [])
        undo.undo()
        XCTAssertEqual(model.panel.columns, 4)
        undo.undo()
        undo.undo()
        XCTAssertEqual(place(of: "b")?.cell, home)
        XCTAssertFalse(model.handleKey(ActionKey(name: "z", isCommand: true)))
    }

    func testASettingChangedInTheHubFlashesItsCardOnceWithNoMotionThatWaitsForAnother() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "b" })
        let card = model.placements.first { $0.index == index }
        host.heldEnds = []
        host.motions = []

        model.configChanged(.value(spot: "b", caller: nil), to: model.files.config.readKept())

        XCTAssertEqual(model.hub.session.flash.changed, card)
        XCTAssertEqual(model.hub.session.flash.flashes, 1)
        XCTAssertFalse(host.motions.contains(.fade))
        XCTAssertGreaterThan(MotionTokens.flash, MotionTokens.fadeOut)
    }

    func testANewArrangeStartsWithNothingToUndo() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let moved = PanelCell(row: model.panel.rows - 1, column: 0)
        model.moveSpot("b", to: moved)
        XCTAssertTrue(model.settingsBook.undo.canUndo)

        model.closeHub(givesPanel: true)
        model.arrange()
        model.undoArrange()

        XCTAssertEqual(place(of: "b")?.cell, moved)
    }

    func testPlusPutsASpotOffThePanelInTheFirstFreeCellAndMovesNoOtherCard() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let before = ["a", "b"].map { place(of: $0)?.cell }
        let free = try XCTUnwrap(model.freeCells.first)

        model.addToPanel("zeta")

        XCTAssertEqual(place(of: "zeta")?.cell, free)
        XCTAssertEqual(["a", "b"].map { place(of: $0)?.cell }, before)
        XCTAssertFalse(offPanel.contains("zeta"))
    }
}
