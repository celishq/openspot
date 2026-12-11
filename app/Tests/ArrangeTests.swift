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

        XCTAssertTrue(model.isLibraryOpen)
        XCTAssertEqual(Set(order), ["a", "b"])
        XCTAssertEqual(offPanel, ["alpha", "mango", "zeta"])
    }

    func testEscapeLeavesTheLibraryOpen() async throws {
        try await spots(["a"])

        model.arrange()
        XCTAssertTrue(model.isLibraryOpen)
        XCTAssertFalse(model.handleKey(ActionKey(name: "s")))

        XCTAssertFalse(model.handleKey(escape))
        XCTAssertEqual(model.arranging, .library)
        XCTAssertEqual(host.arranged, [true])
    }

    func testThePanelKeyFocusesAnOpenLibraryAndClosingItGivesTheFloatingPanelBack() async throws {
        try await spots(["a"])
        model.isShown = true
        XCTAssertFalse(model.focusLibrary())

        try await arrangeAndDock()
        XCTAssertTrue(model.focusLibrary())
        XCTAssertEqual(host.libraryFocuses, 1)

        model.endArranging()
        try await wait("the panel lands", until: { host.arranged == [true, false] })
        XCTAssertEqual(host.stows.last, false)
        XCTAssertTrue(model.isShown)
        XCTAssertFalse(model.focusLibrary())
        XCTAssertEqual(host.libraryFocuses, 1)
    }

    func testClosingTheLibraryRaisesThePanelUnseenOverTheCopyAndShowsItAsItsMoveHomeStartsOnTheFrameAfter() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        try await wait("the copy shows in the pane", until: { model.libraryDock == .inLibrary })
        host.motions = []
        host.heldEnds = []

        model.endArranging()

        XCTAssertEqual(host.motions, [nil])
        XCTAssertEqual(model.arranging, .library)
        XCTAssertEqual(model.libraryDock, .leavingPane)
        XCTAssertEqual(host.rooms.last, "raise")
        XCTAssertEqual(host.stows.last, true)
        XCTAssertEqual(host.arranged, [true])
        try await wait("the move home starts on the frame after", until: { model.libraryDock == .movingOut })
        XCTAssertEqual(host.motions, [nil, .dock(isOpen: false)])
        XCTAssertEqual(host.stows.last, false)
        XCTAssertNil(model.arranging)
        XCTAssertEqual(host.arranged, [true, false])
    }

    func testAReopenBeforeTheMoveHomeStartsEndsTheCloseAtOnceAndOpensAgain() async throws {
        try await spots(["a"])
        model.isShown = true
        model.arrange()
        try await wait("the copy shows in the pane", until: { model.libraryDock == .inLibrary })

        model.endArranging()
        model.arrange()

        try await wait("the copy shows in the pane again", until: { model.libraryDock == .inLibrary })
        XCTAssertEqual(host.arranged, [true, false, true])
        XCTAssertTrue(model.isLibraryOpen)
    }

    func testClosingTheLibraryWithItsPaneHiddenLandsThePanelAtHomeWithNoMove() async throws {
        try await spots(["a"])
        model.isShown = true
        try await arrangeAndDock()
        model.togglePane()
        XCTAssertFalse(model.library.isPaneShown)
        host.motions = []
        host.rooms = []

        model.endArranging()

        XCTAssertEqual(host.motions, [.fade])
        XCTAssertEqual(model.libraryDock, .away)
        XCTAssertEqual(host.rooms, ["undock", "close library", "show"])
        XCTAssertEqual(host.docksAtClose, [.inLibrary])
        try await wait("the window closes", until: { host.arranged == [true, false] })
    }

    func testWithThePaneHiddenTheFloatingPanelFadesOutAsTheLibraryOpensAndInAsItClosesWithNoMove() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        try await arrangeAndDock()
        model.showPane(false)
        model.endArranging()
        try await wait("the panel is home", until: { model.libraryDock == .away })
        host.motions = []
        host.docks = []
        host.stows = []
        host.heldEnds = []

        try await arrangeAndDock()

        XCTAssertEqual(host.motions.last, .fade)
        XCTAssertEqual(model.libraryDock, .faded)
        XCTAssertFalse(model.libraryDock.showsPanel)
        XCTAssertTrue(model.libraryDock.fades)
        XCTAssertEqual(host.docks, [])
        XCTAssertEqual(host.stows, [])
        let ends = host.heldEnds ?? []
        host.heldEnds = []
        ends.forEach { $0() }
        try await wait("the faded panel is stowed", until: { host.stows == [true] })
        host.motions = []
        host.rooms = []

        model.endArranging()

        XCTAssertEqual(host.motions, [.fade])
        XCTAssertEqual(model.libraryDock, .away)
        XCTAssertTrue(model.libraryDock.showsPanel)
        XCTAssertTrue(model.libraryDock.fades)
        XCTAssertEqual(host.docksAtStow.last, .away)
        XCTAssertEqual(host.rooms, ["undock", "close library", "show"])
        XCTAssertEqual(host.docks, [])
    }

    func testTheCloseTakesItsPathFromWhereTheDockIs() {
        XCTAssertEqual(LibraryDock.movingIn.leaving(isPaneShown: true), .movingOut)
        XCTAssertEqual(LibraryDock.inLibrary.leaving(isPaneShown: true), .leavingPane)
        XCTAssertEqual(LibraryDock.inLibrary.leaving(isPaneShown: false), .away)
        XCTAssertEqual(LibraryDock.faded.leaving(isPaneShown: false), .away)
        XCTAssertEqual(LibraryDock.away.leaving(isPaneShown: true), .away)
    }

    func testThePanelAndTheCopyNeverBothHideAndOverlapOnlyInThePane() {
        for dock in [LibraryDock.away, .movingIn, .inLibrary, .leavingPane, .movingOut] {
            XCTAssertTrue(dock.showsPanel || dock.showsCopy, "\(dock)")
            XCTAssertEqual(dock.showsPanel && dock.showsCopy, dock == .inLibrary || dock == .leavingPane, "\(dock)")
        }
    }

    func testThePanelGivesWayToItsCopyInTheUpdateThatShowsIt() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        model.arrange()
        try await wait("the window fills while the panel flies", until: { model.library.isFilled })

        host.heldEnds?.forEach { $0() }

        XCTAssertEqual(host.stows, [true])
        XCTAssertEqual(host.docksAtStow, [.inLibrary])
    }

    func testAPanelThatLandsBeforeTheWindowFillsGivesWayWhenItsCopyIsBuilt() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        model.arrange()

        host.heldEnds?.forEach { $0() }

        XCTAssertEqual(model.libraryDock, .inLibrary)
        XCTAssertEqual(host.stows, [])
        try await wait("the copy is built and the panel gives way", until: { host.stows == [true] })
        XCTAssertTrue(model.library.isFilled)
    }

    func testThePanelMovesIntoTheLibraryAndTheCopyShowsOnlyWhenTheMoveEnds() async throws {
        try await spots(["a"])
        model.isShown = true
        host.heldEnds = []

        try await arrangeAndDock()
        XCTAssertEqual(host.arranged, [true])
        XCTAssertEqual(model.libraryDock, .movingIn)
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(model.libraryDock, .inLibrary)
        try await wait("the floating panel is stowed a frame after the flip", until: { host.stows == [true] })

        host.heldEnds = []
        model.endArranging()
        try await wait("the move home starts on the frame after", until: { model.libraryDock == .movingOut })
        XCTAssertEqual(host.stows, [true, false])
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(model.libraryDock, .away)
    }

    func testAReopenDuringTheCloseLandsThePanelBeforeItFliesIntoThePaneAgain() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        try await arrangeAndDock()
        try await wait("the copy shows in the pane", until: { model.libraryDock == .inLibrary })
        host.heldEnds = []
        model.endArranging()
        try await wait("the move home starts on the frame after", until: { model.libraryDock == .movingOut })
        host.rooms = []

        try await arrangeAndDock()
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil

        XCTAssertEqual(host.rooms.filter { $0 != "close library" }, ["undock", "dock", "open library"])
        XCTAssertEqual(host.docks.last, model.library.dockFrame)
        XCTAssertEqual(model.libraryDock, .inLibrary)
    }

    private let content = CGRect(x: 200, y: 100, width: 1400, height: 800)
    private let copy = CGPoint(x: 905, y: 40)

    private func openWindow(_ window: CGRect? = nil, copy origin: CGPoint? = nil) {
        model.keepLibrary(window: window ?? content)
        let origin = origin ?? copy
        model.keepLibraryPanel(corner: CGPoint(x: origin.x + SpotTokens.halo, y: origin.y + SpotTokens.halo))
    }

    private func screenFrame(of origin: CGPoint, in window: CGRect) -> DockFrame {
        DockFrame(frame: CGRect(x: window.minX + origin.x, y: window.maxY - origin.y - SpotTokens.windowHeight, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight))
    }

    private func arrangeAndDock() async throws {
        model.arrange()
        try await wait("the dock starts on the frame after the window opens", until: { model.libraryDock != .away })
    }

    private func dockIn() async throws {
        host.heldEnds = []
        try await arrangeAndDock()
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
    }

    func testTheMoveIntoTheLibraryEndsAtTheScreenFrameOfTheCopyInThePane() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()

        try await dockIn()

        XCTAssertEqual(model.libraryDock, .inLibrary)
        XCTAssertEqual(host.docks, [screenFrame(of: copy, in: content)])
        XCTAssertEqual(host.docks.first?.frame.minX, 200 + 905)
        XCTAssertEqual(host.docks.first?.frame.maxY, 100 + 800 - 40)
    }

    private func copyFrame(corner: CGPoint, scale: CGFloat, in window: CGRect) -> DockFrame {
        let origin = CGPoint(x: corner.x - SpotTokens.halo * scale, y: corner.y - SpotTokens.halo * scale)
        let size = CGSize(width: SpotTokens.windowWidth * scale, height: SpotTokens.windowHeight * scale)
        return DockFrame(frame: CGRect(x: window.minX + origin.x, y: window.maxY - origin.y - size.height, width: size.width, height: size.height), scale: scale)
    }

    func testTheMoveEndsAtTheScaleAndFrameOfTheCopyAtFitAndTheCloseStartsFromThemAt100Percent() async throws {
        try await spots(["a"])
        model.isShown = true
        model.set(columns: 8)
        let corner = CGPoint(x: 1000, y: 60)
        model.keepLibrary(window: content)
        model.keepLibraryPanel(corner: corner)
        model.keepCanvas(pane: CGRect(x: 980, y: 52, width: 320, height: 700))

        try await dockIn()

        let fit = try XCTUnwrap(host.docks.last)
        let fitScale = (320 - 2 * SpotTokens.libraryMargin) / SpotTokens.width(columns: 8)
        XCTAssertEqual(fit.scale, fitScale, accuracy: 0.0001)
        let copy = copyFrame(corner: corner, scale: fit.scale, in: content).frame
        XCTAssertEqual(fit.frame.minX, copy.minX, accuracy: 0.001)
        XCTAssertEqual(fit.frame.minY, copy.minY, accuracy: 0.001)
        XCTAssertEqual(fit.frame.size.width, copy.size.width, accuracy: 0.001)
        XCTAssertEqual(fit.frame.size.height, copy.size.height, accuracy: 0.001)
        let canvas = model.library.canvas.content
        let shown = CGRect(x: 980, y: 52, width: 320, height: 700).intersection(CGRect(x: 976, y: 36, width: canvas.width, height: canvas.height))
        XCTAssertEqual(fit.shown, CGRect(x: 200 + shown.minX, y: 100 + 800 - shown.maxY, width: shown.width, height: shown.height))
        model.zoomCanvas(.full)
        model.endArranging()

        let full = try XCTUnwrap(host.docks.last)
        XCTAssertEqual(full.scale, 1)
        XCTAssertEqual(full.frame, copyFrame(corner: corner, scale: 1, in: content).frame)
        XCTAssertEqual(full.shown.minX, 200 + 980)
        XCTAssertEqual(full.shown.width, 320)
    }

    func testACardDraggedFromThePaneTakesTheCanvasScaleInsideThePaneAndItsRealSizeOutside() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.set(columns: 8)
        model.keepLibrary(window: content)
        model.keepLibraryPanel(corner: CGPoint(x: 1000, y: 60))
        model.keepCanvas(pane: CGRect(x: 976, y: 36, width: 320, height: 700))
        let scale = model.library.scale
        XCTAssertEqual(scale, (320 - 2 * SpotTokens.libraryMargin) / SpotTokens.width(columns: 8), accuracy: 0.0001)

        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertEqual(model.carry?.scale, scale)
        model.dragSpot("a", by: CGSize(width: -600, height: 0))
        XCTAssertEqual(model.carry?.scale, 1)
        model.dragSpot("a", by: CGSize(width: 4, height: 0))
        XCTAssertEqual(model.carry?.scale, scale)
    }

    func testAWindowMovedOrResizedDuringTheMoveRetargetsItsEnd() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        try await arrangeAndDock()
        let moved = CGRect(x: 260, y: 140, width: 1500, height: 800)

        model.keepLibrary(window: moved)
        model.keepLibraryPanel(corner: CGPoint(x: 1095, y: 130))

        XCTAssertEqual(host.docks.last, screenFrame(of: CGPoint(x: 1005, y: 40), in: moved))
        let flights = host.docks.count
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil
        XCTAssertEqual(model.libraryDock, .inLibrary)
        model.keepLibrary(window: content)
        XCTAssertEqual(host.docks.count, flights)
    }

    func testAPaneMeasureDuringTheMoveDoesNotMoveItsEnd() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []

        try await arrangeAndDock()
        model.keepColumns(pane: 420)
        host.heldEnds?.forEach { $0() }

        XCTAssertEqual(host.docks, [screenFrame(of: copy, in: content)])
    }

    func testHidingThePaneClosingOpeningAgainAndShowingThePaneShowsTheCopyWithNoMove() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        try await dockIn()
        model.showPane(false)
        model.endArranging()
        XCTAssertEqual(model.libraryDock, .away)
        host.docks = []
        host.motions = []

        try await arrangeAndDock()
        XCTAssertEqual(model.libraryDock, .faded)
        model.showPane(true)

        XCTAssertEqual(model.libraryDock, .inLibrary)
        XCTAssertEqual(host.docks, [])
        XCTAssertTrue(model.libraryDock.showsCopy)
    }

    func testHidingThePaneDuringTheMoveStowsTheFloatingPanelAtOnce() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        try await arrangeAndDock()

        model.showPane(false)

        XCTAssertEqual(model.libraryDock, .inLibrary)
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil
        XCTAssertEqual(model.libraryDock, .inLibrary)
        try await wait("the floating panel is stowed", until: { host.stows == [true] })
    }

    func testClosingDuringTheMoveAndOpeningAgainEndsInThePane() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        try await arrangeAndDock()
        XCTAssertEqual(model.libraryDock, .movingIn)

        model.endArranging()
        try await wait("the move home starts on the frame after", until: { model.libraryDock == .movingOut })
        try await arrangeAndDock()
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }

        XCTAssertEqual(model.libraryDock, .inLibrary)
        XCTAssertEqual(host.docks, Array(repeating: screenFrame(of: copy, in: content), count: 3))
    }

    func testThePressShowsTheWindowAndThePanelsMoveIntoItStartsOnTheFrameAfter() async throws {
        try await spots(["a"])
        model.isShown = true
        host.heldEnds = []
        host.motions = []

        model.arrange()

        XCTAssertEqual(host.arranged, [true])
        XCTAssertEqual(model.libraryDock, .away)
        XCTAssertEqual(host.motions, [nil])
        try await wait("the dock starts and the window fills in one cut on the frame after it opens", until: { model.libraryDock == .movingIn && model.library.isFilled })
        XCTAssertEqual(host.motions, [nil, .dock(isOpen: true), nil])
    }

    func testWhenTheWindowsPlaceIsKnownThePressStartsTheMoveIntoItBeforeTheWindowOpens() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        host.rooms = []

        model.arrange()

        XCTAssertEqual(model.libraryDock, .movingIn)
        XCTAssertEqual(Array(host.rooms.prefix(2)), ["dock", "open library"])
    }

    func testTheLibraryOpensLightAndFillsItsContentInOneCutOnTheFrameAfter() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        try await arrangeAndDock()
        try await wait("the content shows", until: { model.library.isFilled })
        model.endArranging()
        try await wait("the panel is home", until: { model.libraryDock == .away })

        model.arrange()

        XCTAssertEqual(host.rooms.last, "open library")
        XCTAssertFalse(model.library.isFilled)
        try await wait("the content fills on the frame after", until: { model.library.isFilled })
    }

    func testThePanelTakesItsArrangedLookInThePressSoItFliesAsTheCopyLooks() async throws {
        try await spots(["a"])
        model.isShown = true
        host.motions = []

        model.arrange()

        XCTAssertEqual(host.motions.first, .some(nil))
        XCTAssertEqual(model.arranging, .library)
    }

    func testTheLibrarysPlaceLastsToTheNextLaunchSoItsFirstOpenStartsTheMoveAtThePress() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        try await dockIn()
        model.endArranging(moving: false)
        relaunch()
        await model.reload()
        model.isShown = true
        host.heldEnds = []
        host.rooms = []

        model.arrange()

        XCTAssertEqual(model.libraryDock, .movingIn)
        XCTAssertEqual(Array(host.rooms.prefix(2)), ["dock", "open library"])
        XCTAssertEqual(host.docks.last, screenFrame(of: copy, in: content))
    }

    func testClosingWhileThePanelFliesInTurnsItHomeInThePressWithNoCopyInThePane() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        try await arrangeAndDock()
        host.motions = []

        model.endArranging()

        XCTAssertEqual(model.libraryDock, .movingOut)
        XCTAssertFalse(model.libraryDock.showsCopy)
        XCTAssertEqual(host.motions, [.dock(isOpen: false)])
        XCTAssertEqual(host.rooms.last, "close library")
    }

    func testTheEndOfAFlightThatAnotherReplacedLandsNothing() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.heldEnds = []
        try await arrangeAndDock()
        let first = host.heldEnds ?? []
        host.heldEnds = []

        model.endArranging()
        model.arrange()
        first.forEach { $0() }

        XCTAssertEqual(model.libraryDock, .movingIn)
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(model.libraryDock, .inLibrary)
    }

    func testTheSettingsFactsAreReadAheadSoNoneReachTheLibraryAfterThePress() async throws {
        try await spots(["a"])
        listen(CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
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
        try await wait("the copy shows", until: { model.libraryDock == .inLibrary })
        XCTAssertEqual(book.builds, builds)
        XCTAssertEqual(writes, 0)
    }

    func testTheClosesFirstUpdateRaisesThePanelUnseenAndTheNextStartsItsMoveHomeThenShowsItAndClosesTheWindow() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        try await arrangeAndDock()
        try await wait("the floating panel is stowed", until: { host.stows == [true] })
        host.rooms = []
        host.motions = []
        host.heldEnds = []

        model.endArranging()

        XCTAssertEqual(host.rooms, ["dock", "raise"])
        XCTAssertEqual(host.motions, [nil])
        XCTAssertEqual(host.docks.last, screenFrame(of: copy, in: content))
        try await wait("the move home starts on the frame after", until: { host.rooms == ["dock", "raise", "close library", "show"] })
        XCTAssertEqual(host.docksAtClose, [.leavingPane])
        XCTAssertEqual(host.docksAtStow.last, .movingOut)
        XCTAssertEqual(host.motions, [nil, .dock(isOpen: false)])
        host.heldEnds?.forEach { $0() }
        XCTAssertEqual(host.rooms, ["dock", "raise", "close library", "show", "undock"])
    }

    func testThePanelMovesIntoTheLibraryAndHomeOnTheDockCurveOfItsOwnDuration() async throws {
        try await spots(["a"])
        model.isShown = true
        openWindow()
        host.motions = []
        try await dockIn()
        XCTAssertEqual(host.motions.last, .dock(isOpen: true))

        model.endArranging()

        try await wait("the move home starts on the frame after", until: { host.motions.last == .dock(isOpen: false) })
        XCTAssertEqual(MotionTokens.dock, 0.3 * MotionTokens.slow)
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

    func testClosingTheLibraryTellsNoReaderOfItsSession() async throws {
        try await spots(["a"])
        model.isShown = true
        try await arrangeAndDock()
        nonisolated(unsafe) var told = false
        withObservationTracking({ _ = model.library.session }, onChange: { told = true })

        model.endArranging()

        XCTAssertFalse(told)
    }

    func testACloseInTheMiddleOfACardDragLeavesNoDropToHideOverTheNextOpen() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertTrue(model.library.session.showsHideDrop)

        model.endArranging(moving: false)
        model.arrange()

        XCTAssertFalse(model.library.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
    }

    func testACardPickedUpFromThePaneMakesTheListAndTheDetailsOneDropThatHidesItAndLightsWhileThePointerIsOverIt() async throws {
        try await arrangeWithOff(["c"], on: ["a", "b"])
        model.library.keep(panelCorner: CGPoint(x: 690, y: 90))
        let home = try XCTUnwrap(place(of: "a")).rect
        let panel = SpotTokens.panelOrigin()
        let onList = CGSize(width: 200 - (600 + panel.x + home.midX), height: 0)
        let onDetails = CGSize(width: 500 - (600 + panel.x + home.midX), height: 0)
        XCTAssertFalse(model.library.session.showsHideDrop)

        model.dragSpot("a", by: CGSize(width: 2, height: 0))
        XCTAssertTrue(model.library.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
        let area = model.library.dropArea(in: CGSize(width: 1200, height: 700))
        XCTAssertEqual(area.maxX, 1200 - model.library.paneWidth - SpotTokens.libraryRowPadding)
        XCTAssertEqual(area.minY, SpotTokens.libraryRowPadding)
        model.dragSpot("a", by: onList)
        XCTAssertTrue(model.isOverHideDrop)
        model.dragSpot("a", by: .zero)
        XCTAssertTrue(model.library.session.showsHideDrop)
        XCTAssertFalse(model.isOverHideDrop)
        model.dragSpot("a", by: onDetails)
        XCTAssertTrue(model.isOverHideDrop)
        model.dropSpot(by: onDetails)

        XCTAssertFalse(model.library.session.showsHideDrop)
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

    func testEachChangeOfThePanelInTheLibraryShowsNoToastAndIsUndoneAndRedoneByTheWindowsUndo() async throws {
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

    func testASettingChangedInTheLibraryFlashesItsCardOnceWithNoMotionThatWaitsForAnother() async throws {
        try await arrangeWithOff([], on: ["a", "b"])
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "b" })
        let card = model.placements.first { $0.index == index }
        host.heldEnds = []
        host.motions = []

        model.configChanged(.value(spot: "b", caller: nil), to: model.files.config.readKept())

        XCTAssertEqual(model.library.session.flash.changed, card)
        XCTAssertEqual(model.library.session.flash.flashes, 1)
        XCTAssertFalse(host.motions.contains(.fade))
        XCTAssertGreaterThan(MotionTokens.flash, MotionTokens.fadeOut)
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
