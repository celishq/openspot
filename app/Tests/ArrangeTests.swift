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

        XCTAssertTrue(model.arranging == .library)
        XCTAssertEqual(Set(order), ["a", "b"])
        XCTAssertEqual(offPanel, ["alpha", "mango", "zeta"])
    }

    func testEscapeLeavesTheLibraryOpen() async throws {
        try await spots(["a"])

        model.arrange()
        XCTAssertTrue(model.arranging == .library)
        XCTAssertFalse(model.handleKey(ActionKey(name: "s")))

        XCTAssertFalse(model.handleKey(escape))
        XCTAssertEqual(model.arranging, .library)
        XCTAssertEqual(host.arranged, [true])
    }

    func testThePanelKeyFocusesAnOpenLibraryAndClosingItGivesTheFloatingPanelBack() async throws {
        try await spots(["a"])
        model.isShown = true
        XCTAssertFalse(model.focusLibrary())

        model.arrange()
        XCTAssertTrue(model.focusLibrary())
        XCTAssertEqual(host.libraryFocuses, 1)

        model.endArranging()
        XCTAssertEqual(host.docks.last, false)
        try await wait("the panel lands", until: { host.arranged == [true, false] })
        XCTAssertTrue(model.isShown)
        XCTAssertFalse(model.focusLibrary())
        XCTAssertEqual(host.libraryFocuses, 1)
    }

    func testClosingTheLibraryMovesThePanelHomeInTheSameMoveThatEndsTheLibrary() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        try await wait("the panel lands in the pane", until: { model.libraryDock == .docked })
        host.motions = []
        host.heldEnds = []

        model.endArranging()

        XCTAssertEqual(host.motions, [.move])
        XCTAssertNil(model.arranging)
        XCTAssertEqual(model.libraryDock, .movingOut)
        XCTAssertEqual(host.docks.last, false)
        try await wait("the window closes", until: { host.arranged == [true, false] })
    }

    func testClosingTheLibraryWithItsPaneHiddenEndsInTheSameMoveWithThePanelAtHome() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        model.togglePane()
        XCTAssertFalse(model.library.isPaneShown)
        host.motions = []

        model.endArranging()

        XCTAssertEqual(host.motions, [.move])
        XCTAssertFalse(model.libraryDock.isOverPane)
        try await wait("the window closes", until: { host.arranged == [true, false] })
    }

    func testThePanelMovesIntoTheLibraryAndLandsInItsPaneOnlyWhenTheMoveEnds() async throws {
        try await spots(["a"])
        model.isShown = true
        host.heldEnds = []

        model.arrange()
        XCTAssertEqual(host.arranged, [true])
        try await wait("the move starts", until: { model.libraryDock == .movingIn })
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(model.libraryDock, .docked)
        XCTAssertEqual(host.docks, [true])

        host.heldEnds = []
        model.endArranging()
        XCTAssertEqual(model.libraryDock, .movingOut)
        XCTAssertEqual(host.docks, [true, false])
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(model.libraryDock, .away)
    }

    func testAReopenDuringTheCloseLandsThePanelBeforeItFliesAndDocksAgain() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        try await wait("the panel lands in the pane", until: { model.libraryDock == .docked })
        host.heldEnds = []
        model.endArranging()
        host.rooms = []

        model.arrange()
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil

        XCTAssertEqual(host.rooms.filter { $0 != "close library" }, ["land", "open library", "dock from the pane"])
        XCTAssertEqual(host.dockedPlaces.last?.pane, host.flights.last)
        XCTAssertEqual(model.libraryDock, .docked)
    }

    private func openWindow(_ content: CGRect = CGRect(x: 200, y: 100, width: 1400, height: 800), top: CGFloat = 52) {
        model.keepLibrary(window: content, top: top)
    }

    private func flyIn() {
        host.heldEnds = []
        model.arrange()
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
    }

    func testTheMoveIntoTheLibraryEndsWhereThePanelDocks() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()

        flyIn()

        XCTAssertEqual(model.libraryDock, .docked)
        XCTAssertEqual(host.flights, [model.library.place.pane])
        XCTAssertEqual(host.dockedPlaces.map(\.pane), host.flights)
        XCTAssertEqual(host.flights.first?.minX, 200 + LibraryColumns().panelOrigin(in: 1400, top: 52).x)
    }

    func testTheMoveEndsWhereThePanelDocksForAWindowOfAnotherToolbarAndSidebar() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow(CGRect(x: 40, y: 60, width: 1100, height: 700), top: 80)
        model.keepColumns(list: 360)

        flyIn()

        XCTAssertEqual(host.dockedPlaces.map(\.pane), host.flights)
        XCTAssertEqual(host.flights.first?.maxY, 60 + 700 - LibraryColumns().panelOrigin(in: 1100, top: 80).y)
    }

    func testAPaneMeasureDuringTheMoveDoesNotMoveTheDockAwayFromWhereTheMoveWent() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []

        model.arrange()
        model.keepColumns(pane: 420)
        host.heldEnds?.forEach { $0() }

        XCTAssertEqual(host.dockedPlaces.map(\.pane), host.flights)
    }

    func testHidingThePaneClosingAndOpeningAgainThenShowingThePaneDocksThePanelInThePane() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        flyIn()
        model.showPane(false)
        model.endArranging()
        host.dockedPlaces = []

        model.arrange()
        XCTAssertEqual(model.libraryDock, .hidden)
        XCTAssertEqual(host.dockedPlaces, [model.library.place])
        model.showPane(true)

        try await wait("the panel lands in the pane", until: { model.libraryDock == .docked })
        XCTAssertEqual(host.dockedPlaces.last, model.library.place)
        XCTAssertEqual(host.rooms.last, "dock from the pane")
    }

    func testClosingDuringTheMoveAndOpeningAgainEndsDocked() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        model.arrange()
        XCTAssertEqual(model.libraryDock, .movingIn)

        model.endArranging()
        XCTAssertEqual(model.libraryDock, .movingOut)
        model.arrange()
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }

        XCTAssertEqual(model.libraryDock, .docked)
        XCTAssertEqual(host.dockedPlaces.last?.pane, host.flights.last)
        XCTAssertEqual(host.flights.count, 2)
    }

    func testTheWindowShowsAndThePanelsMoveIntoItStartsInThePressThatOpensIt() async throws {
        try await spots(["a"])
        model.isShown = true
        host.heldEnds = []
        host.motions = []

        model.arrange()

        XCTAssertEqual(host.arranged, [true])
        XCTAssertEqual(model.libraryDock, .movingIn)
        XCTAssertEqual(host.motions, [.move, .move])
    }

    func testTheSettingsFactsAreReadAheadSoNoneReachTheLibraryAfterThePress() async throws {
        try await spots(["a"])
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        model.panelWillShow()
        let book = model.settingsBook
        try await wait("the book reads its facts ahead", until: { book.spots.standing("a") != nil && !book.isReading })
        let builds = book.builds
        host.heldEnds = []

        model.arrange()
        nonisolated(unsafe) var writes = 0
        withObservationTracking({
            _ = book.spots
            _ = book.rows
            _ = book.access
            _ = model.library.items
        }, onChange: { writes += 1 })

        XCTAssertTrue(model.library.items.contains { $0.id == "a" })
        try await wait("the move has started", until: { model.libraryDock == .movingIn })
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil
        try await wait("the panel lands", until: { model.libraryDock == .docked })
        XCTAssertEqual(book.builds, builds)
        XCTAssertEqual(writes, 0)
    }

    func testThePanelDocksInTheLibraryAtTheEndOfItsMoveWithNoFrameBetween() async throws {
        try await spots(["a"])
        model.isShown = true
        host.heldEnds = []
        model.arrange()
        XCTAssertEqual(host.rooms, ["open library"])

        host.heldEnds?.forEach { $0() }

        XCTAssertEqual(model.libraryDock, .docked)
        XCTAssertEqual(host.rooms, ["open library", "dock from the pane"])
    }

    func testLeavingTheLibraryShowsTheFloatingPanelOverThePaneBeforeTheWindowClosesAndLandsItWhenTheMoveEnds() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        try await wait("the panel lives in the pane", until: { host.docks == [true] })
        host.rooms = []
        host.heldEnds = []

        model.endArranging()

        XCTAssertEqual(model.libraryDock, .movingOut)
        XCTAssertEqual(host.rooms, ["undock from the pane"])
        try await wait("the window closes a frame later", until: { host.rooms == ["undock from the pane", "close library"] })
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(host.rooms, ["undock from the pane", "close library", "land"])
    }

    func testTheLibraryOpenedAgainBeforeItsWindowClosesKeepsItsWindow() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        try await wait("the panel lives in the pane", until: { host.docks == [true] })
        host.rooms = []

        model.endArranging()
        model.arrange()

        try await wait("the panel lives in the pane again", until: { host.rooms.last == "dock from the pane" })
        XCTAssertFalse(host.rooms.contains("close library"))
    }

    func testHidingThePaneDropsTheTipOfItsCard() async throws {
        try await spots(["a"])
        model.arrange()
        model.tip = SpotTip(id: "a", anchor: .leadingCorner, text: "Turn off")

        model.togglePane()

        XCTAssertFalse(model.library.isPaneShown)
        XCTAssertNil(model.tip)
    }

    func testInArrangeTheSideArrowsMoveTheSelection() async throws {
        try await spots(["a", "b", "c"])
        model.arrange()
        let start = try XCTUnwrap(model.placements.firstIndex { $0.column == 0 })

        model.selected = start
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        let next = model.selected
        XCTAssertNotEqual(next, start)
        XCTAssertTrue(model.handleKey(ActionKey(name: "left")))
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

    func testACardPickedUpFromThePaneMakesTheListAndTheDetailsOneDropThatHidesItAndLightsWhileThePointerIsOverIt() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.library.keep(panelOrigin: CGPoint(x: 600, y: 0))
        let home = try XCTUnwrap(place(of: "a")).rect
        let panel = SpotTokens.panelOrigin()
        let onList = CGSize(width: 200 - (600 + panel.x + home.midX), height: 0)
        let onDetails = CGSize(width: 500 - (600 + panel.x + home.midX), height: 0)
        XCTAssertFalse(model.library.hidesOnDrop)

        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertTrue(model.library.hidesOnDrop)
        XCTAssertFalse(model.isOverHideDrop)
        let area = model.library.dropArea(in: CGSize(width: 1200, height: 700))
        XCTAssertEqual(area.maxX, 1200 - model.library.paneWidth - SpotTokens.libraryRowPadding)
        XCTAssertEqual(area.minY, SpotTokens.libraryRowPadding)
        model.dragSpot("a", by: onList)
        XCTAssertTrue(model.isOverHideDrop)
        model.dragSpot("a", by: .zero)
        XCTAssertTrue(model.library.hidesOnDrop)
        XCTAssertFalse(model.isOverHideDrop)
        model.dragSpot("a", by: onDetails)
        XCTAssertTrue(model.isOverHideDrop)
        model.dropSpot(by: onDetails)

        XCTAssertFalse(model.library.hidesOnDrop)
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

    func testEachChangeOfThePanelInTheLibraryIsToldAndUndoneAndRedoneByTheWindowsUndo() async throws {
        try await arrangeWithOff(["zeta"], on: ["a", "b"])
        let undo = model.settingsBook.undo
        let home = place(of: "b")?.cell

        model.takeOffPanel("a")

        XCTAssertEqual(host.confirms.last, "Removed A from the panel.")
        XCTAssertEqual(undo.undoActionName, "Remove from Panel")
        undo.undo()
        XCTAssertTrue(order.contains("a"))
        undo.redo()
        XCTAssertFalse(order.contains("a"))
        model.addToPanel("zeta")
        XCTAssertEqual(host.confirms.last, "Added Zeta to the panel.")
        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        XCTAssertEqual(host.confirms.last, "Moved B.")
        model.packPanel()
        XCTAssertEqual(host.confirms.last, "Packed the panel.")
        model.set(columns: 6)
        XCTAssertEqual(host.confirms.last, "The panel has 6 columns.")
        undo.undo()
        XCTAssertEqual(model.panel.columns, 4)
        undo.undo()
        undo.undo()
        XCTAssertEqual(place(of: "b")?.cell, home)
        XCTAssertFalse(model.handleKey(ActionKey(name: "z", isCommand: true)))
    }

    func testASettingChangedInTheLibraryRingsItsCardOnceAndTheRingFades() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "b" })
        let card = model.placements.first { $0.index == index }
        host.heldEnds = []

        model.configChanged(.value(spot: "b", caller: nil), to: model.files.config.readKept())

        XCTAssertEqual(model.library.light.changed, card)
        XCTAssertEqual(host.motions.last, .fade)
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
        XCTAssertNil(model.library.light.changed)
        XCTAssertEqual(host.motions.last, .fade)
    }

    func testANewArrangeStartsWithNothingToUndo() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let moved = PanelCell(row: model.panel.rows - 1, column: 0)
        model.moveSpot("b", to: moved)
        XCTAssertTrue(model.settingsBook.undo.canUndo)

        model.endArranging(moving: false)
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
