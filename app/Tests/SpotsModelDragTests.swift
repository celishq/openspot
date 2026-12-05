import XCTest
@testable import OpenspotCore

@MainActor
final class SpotsModelDragTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite = ""
    private var host: FakeHost!
    private var model: SpotsModel!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-drag-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try "[[spots]]\nid = \"coin\"\nsize = \"small\"\n\n[[spots]]\nid = \"timer\"\nsize = \"small\"\n\n[[spots]]\nid = \"d\"\nsize = \"small\"\n"
            .write(to: folder.appendingPathComponent("defaults.toml"), atomically: true, encoding: .utf8)
        suite = "openspot-drag-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let host = FakeHost()
        self.host = host
        model = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2, prepare: { await host.prepare($0, glyphs: $1) }))
        host.model = model
        for name in ["a", "b", "c", "d"] {
            let file = spots.appendingPathComponent("\(name).spot/\(name).sh")
            try "#!/bin/sh\n".writeScript(to: file)
            try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: file.path)
        }
        try await model.reloadOnPanel()
        model.dragRest = .zero
        model.arrange()
    }

    override func tearDown() async throws {
        model.quit()
        SpotTokens.take(SpotTokens.layout.with(columns: SpotTokens.columns))
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private var spots: URL {
        folder.appendingPathComponent("spots", isDirectory: true)
    }

    private var core: URL {
        folder.appendingPathComponent("core", isDirectory: true)
    }

    private var trash: URL {
        folder.appendingPathComponent("trash", isDirectory: true)
    }

    private var files: AppPlaces {
        let trash = trash
        return AppPlaces(
            environment: ["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path, "OPENSPOT_CORE": core.path],
            home: folder,
            defaults: defaults,
            trash: { url in
                try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
            },
            defaultConfig: folder.appendingPathComponent("defaults.toml")
        )
    }

    private var order: [String] {
        model.visible.map(\.id)
    }

    private var cells: [PanelCell] {
        model.placements.map(\.cell)
    }

    private func place(of id: String) -> SpotPlacement {
        model.placements[model.visible.firstIndex { $0.id == id } ?? 0]
    }

    private func move(_ id: String, to cell: PanelCell) -> CGSize {
        let rect = place(of: id).rect
        let target = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
        return CGSize(width: target.minX - rect.minX, height: target.minY - rect.minY)
    }

    private var offInConfig: [String] {
        model.files.config.read().arrangement.choices.filter { $0.isOnPanel == false }.map(\.id).sorted()
    }

    private func savedCells() async -> [String: PanelCell] {
        let host = FakeHost()
        let other = SpotsModel(host: host, files: files)
        await other.reload()
        defer { other.quit() }
        return withExtendedLifetime(host) { Dictionary(uniqueKeysWithValues: other.visible.indices.map { (other.visible[$0].id, other.placements[$0].cell) }) }
    }

    private let row0 = PanelCell(row: 0, column: 0)
    private let home = [PanelCell(row: 0, column: 0), PanelCell(row: 0, column: 2), PanelCell(row: 1, column: 0), PanelCell(row: 1, column: 2)]

    func testTheCardsLieInReadingOrderWithTheSizesTheyChose() {
        XCTAssertEqual(order, ["a", "b", "c", "d"])
        XCTAssertEqual(cells, home)
        XCTAssertEqual(model.placements.map(\.size), [.wide, .wide, .wide, .small])
    }

    func testACardDraggedToAFreeCellLiesThereAndAReleaseSavesItsCell() async {
        let translation = move("d", to: PanelCell(row: 3, column: 1))

        model.dragSpot("d", by: translation)

        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 3, column: 1))
        XCTAssertEqual(order, ["a", "b", "c", "d"])
        let before = await savedCells()
        XCTAssertEqual(before["d"], PanelCell(row: 1, column: 2))

        model.dropSpot(by: translation)

        XCTAssertNil(model.drag)
        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 3, column: 1))
        let after = await savedCells()
        XCTAssertEqual(after["d"], PanelCell(row: 3, column: 1))
        XCTAssertEqual(after["a"], row0)
    }

    func testACardDraggedOverAnotherPushesTheRestOnInReadingOrder() {
        let translation = move("d", to: row0)

        model.dragSpot("d", by: translation)
        model.dropSpot(by: translation)

        XCTAssertEqual(cells, [PanelCell(row: 0, column: 1), PanelCell(row: 1, column: 0), PanelCell(row: 1, column: 2), row0])
        XCTAssertEqual(model.selected, 3)
    }

    func testACardDraggedOverAHoleSmallerThanItTakesTheSizeOfTheHoleWhileHeld() async throws {
        try files.config.change { config in
            config.arrangement.set(size: .square, of: "a")
            config.arrangement.set(cell: PanelCell(row: 4, column: 0), of: "a", columns: 4)
            config.arrangement.set(cell: PanelCell(row: 0, column: 2), of: "b", columns: 4)
            config.arrangement.set(cell: PanelCell(row: 1, column: 0), of: "c", columns: 4)
            config.arrangement.set(cell: PanelCell(row: 1, column: 2), of: "d", columns: 4)
        }
        try await model.reloadOnPanel()
        XCTAssertEqual(place(of: "a"), SpotPlacement(index: 0, row: 4, column: 0, size: .square))

        let translation = move("a", to: row0)
        model.dragSpot("a", by: translation)

        XCTAssertEqual(place(of: "a"), SpotPlacement(index: 0, row: 0, column: 0, size: .wide))
        model.dropSpot(by: translation)
        XCTAssertEqual(files.config.read().arrangement.size(of: "a"), .wide)
    }

    func testADroppedCardLandsUntilItsMotionEnds() {
        host.heldEnds = []
        let translation = move("d", to: PanelCell(row: 2, column: 0))
        model.dragSpot("d", by: translation)

        model.dropSpot(by: translation)

        XCTAssertNil(model.drag)
        XCTAssertEqual(model.landing, "d")
        XCTAssertEqual(model.lift.offset, translation)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.landing)
        XCTAssertEqual(model.lift.offset, .zero)
    }

    func testADragStepTellsNoReaderOfTheLiftsOffset() {
        let translation = move("d", to: PanelCell(row: 2, column: 0))
        model.dragSpot("d", by: .zero)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.lift.offset } onChange: { changed = true }

        model.dragSpot("d", by: translation)

        XCTAssertEqual(model.lift.offset, translation)
        XCTAssertFalse(changed)
    }

    func testACardPutBackByEscapeLandsUntilItsMotionEnds() {
        host.heldEnds = []
        model.dragSpot("d", by: move("d", to: PanelCell(row: 2, column: 0)))

        _ = model.handleKey(ActionKey(name: "escape"))

        XCTAssertEqual(model.landing, "d")
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.landing)
    }

    func testTheCardsWaitForThePointerToRestButAReleaseLandsAtOnce() {
        model.dragRest = .seconds(30)
        let translation = move("d", to: row0)

        model.dragSpot("d", by: translation)

        XCTAssertEqual(place(of: "a").cell, row0)
        model.dropSpot(by: translation)
        XCTAssertEqual(place(of: "d").cell, row0)
    }

    func testTheCardsMakeRoomAfterARealRest() async throws {
        model.dragRest = .milliseconds(100)

        model.dragSpot("d", by: move("d", to: row0))

        try await wait("a gives way") { self.place(of: "a").cell != self.row0 }
    }

    func testTheLiftFollowsThePointerAndComesBackAtTheEnd() {
        model.dragSpot("a", by: CGSize(width: 5, height: 7))

        XCTAssertEqual(model.drag?.id, "a")
        XCTAssertEqual(model.lift.offset, CGSize(width: 5, height: 7))

        model.dropSpot(by: CGSize(width: 5, height: 7))

        XCTAssertNil(model.drag)
        XCTAssertEqual(model.lift.offset, .zero)
    }

    private func holdEditing() {
        model.endArranging()
        model.hold([.command])
        model.point(at: pointOnPanel)
    }

    func testADraggedCardStaysAPaddingInsideTheWindow() {
        holdEditing()
        let rect = model.placements[0].rect
        let inset = SpotTokens.padding

        model.dragSpot("a", by: CGSize(width: -1000, height: -1000))
        XCTAssertEqual(model.lift.offset, CGSize(width: inset - SpotTokens.halo - rect.minX, height: inset - SpotTokens.panelTop - rect.minY))

        model.dragSpot("a", by: CGSize(width: 1000, height: 1000))
        XCTAssertEqual(model.lift.offset, CGSize(
            width: SpotTokens.windowWidth - inset - SpotTokens.halo - rect.maxX,
            height: SpotTokens.windowHeight - inset - SpotTokens.panelTop - rect.maxY
        ))
    }

    func testArrangeOffersItsKeysAndNoHideKey() {
        model.endArranging()
        model.arrange()
        XCTAssertEqual(model.hint, "All your spots are on the panel.   ⇧ Arrows Move   Esc Done")
    }

    func testAShiftArrowMovesTheSelectedCardOneCell() {
        model.selected = 3

        _ = model.handleKey(ActionKey(name: "down", isShift: true))

        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 2, column: 2))
    }

    func testEscapePutsTheCardsBackAndKeepsEditSpots() async {
        let translation = move("d", to: row0)
        model.dragSpot("d", by: translation)

        _ = model.handleKey(ActionKey(name: "escape"))
        model.dropSpot(by: translation)

        XCTAssertTrue(model.isArranging)
        XCTAssertNil(model.drag)
        XCTAssertEqual(cells, home)
        XCTAssertEqual(model.selected, 3)
    }

    func testAReleaseOffThePanelPutsTheCardsBack() async {
        holdEditing()
        model.dragSpot("d", by: move("d", to: row0))

        model.dropSpot(by: CGSize(width: -3 * SpotTokens.panelWidth, height: 0))

        XCTAssertNil(model.drag)
        XCTAssertEqual(cells, home)
        let saved = await savedCells()
        XCTAssertEqual(saved["d"], PanelCell(row: 1, column: 2))
    }

    func testEditSpotsShowsNoShelfAndASpotOffThePanelStaysOff() async throws {
        try files.config.change { $0.arrangement.set(isOnPanel: false, of: "a") }
        try await model.reloadOnPanel()

        XCTAssertEqual(order, ["b", "c", "d"])
    }

    func testThePanelHoldsSevenRowsAndASpotWithNoRoomIsLeftForSearch() async throws {
        model.endArranging()
        for index in 0..<26 {
            try "#!/bin/sh\n".writeScript(to: spots.spotFile("x\(index)"))
        }
        try await model.reloadOnPanel()

        XCTAssertLessThan(model.visible.count, 30)
        XCTAssertEqual(model.placements.map(\.row).max(), SpotTokens.rows - 1)
        XCTAssertLessThan(model.panel.freeCells(around: model.placements).count, 2)
        XCTAssertEqual(model.placements.indices.map { $0 }, model.placements.map(\.index))
    }

    func testATipGoesWhenADragStartsOrEditSpotsEnds() {
        model.tip = SpotTip(id: "d", anchor: .leadingCorner, text: "Turn off")
        model.dragSpot("d", by: move("d", to: row0))
        XCTAssertNil(model.tip)
        model.cancelDrag()

        model.tip = SpotTip(id: "b", anchor: .leadingCorner, text: "Turn off")
        model.endArranging()
        XCTAssertNil(model.tip)
    }

    func testAPanelThatHidesEndsTheDrag() {
        model.dragSpot("d", by: move("d", to: row0))

        model.panelWillHide()

        XCTAssertNil(model.drag)
        XCTAssertNil(model.carry)
        XCTAssertEqual(model.lift.offset, .zero)
    }

    func testOffThePanelTheCardsGoBackToTheirPlacesBeforeTheRelease() {
        model.dragSpot("d", by: move("d", to: row0))
        XCTAssertNotEqual(place(of: "a").cell, row0)

        model.dragSpot("d", by: CGSize(width: 0, height: SpotTokens.windowHeight))

        XCTAssertEqual(place(of: "a").cell, row0)
    }

    func testTheCarriedCardGlidesToItsPlaceSettlingFromItsLiftAndGoesWhenItLands() {
        host.heldEnds = []
        let translation = move("d", to: PanelCell(row: 2, column: 2))
        model.dragSpot("d", by: translation)
        XCTAssertEqual(model.carry?.entry.id, "d")
        XCTAssertEqual(model.carry?.isLanding, false)

        model.dropSpot(by: translation)

        let place = place(of: "d").rect
        XCTAssertEqual(model.lift.origin, CGPoint(x: SpotTokens.halo + place.minX, y: SpotTokens.panelTop + place.minY))
        XCTAssertEqual(model.carry?.entry.id, "d")
        XCTAssertEqual(model.carry?.isLanding, true)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.carry)
    }

    func testACardPutBackGlidesToWhereItStarted() {
        host.heldEnds = []
        let start = model.placements[3].rect
        model.dragSpot("d", by: move("d", to: row0))

        _ = model.handleKey(ActionKey(name: "escape"))

        XCTAssertEqual(model.lift.origin, CGPoint(x: SpotTokens.halo + start.minX, y: SpotTokens.panelTop + start.minY))
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.carry)
    }

    private var down: CGSize {
        CGSize(width: 0, height: SpotTokens.cell + SpotTokens.rowGap)
    }

    private var across: CGSize {
        CGSize(width: 2 * (SpotTokens.cell + SpotTokens.columnGap), height: 0)
    }

    private var savedSize: SpotSize? {
        files.config.read().arrangement.size(of: "c")
    }

    func testACornerPulledAcrossMakesTheCardAStripPushingTheCardItCoversAndAReleaseSavesIt() async {
        model.resizeSpot("c", by: across)

        XCTAssertEqual(model.placements[2].size, .strip)
        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 2, column: 0))
        XCTAssertNil(savedSize)

        model.dropResize()

        XCTAssertNil(model.resize)
        XCTAssertEqual(model.placements[2].size, .strip)
        XCTAssertEqual(savedSize, .strip)
        XCTAssertEqual(model.selected, 2)
        let saved = await savedCells()
        XCTAssertEqual(saved["d"], PanelCell(row: 2, column: 0))
    }

    func testTheResizePointerLiesInTheHandleOfTheCornerItPulls() {
        let corner = CGPoint(x: SpotTokens.resizeHandle, y: SpotTokens.resizeHandle)
        model.resizeSpot("c", by: .zero)
        XCTAssertEqual(model.resizePointer, corner)

        model.resizeSpot("c", by: CGSize(width: -10, height: 0))
        XCTAssertEqual(model.resizePointer, CGPoint(x: corner.x - 10, y: corner.y))

        model.resizeSpot("c", by: down)
        XCTAssertEqual(model.placements[2].size, .square)
        XCTAssertEqual(model.resizePointer, corner)
    }

    func testTheResizePointerKeepsWhereThePersonPressedTheHandle() {
        let grip = CGPoint(x: 10, y: 20)
        model.resizeSpot("c", by: .zero, grip: grip)
        XCTAssertEqual(model.resizePointer, grip)

        model.resizeSpot("c", by: CGSize(width: 5, height: 0), grip: CGPoint(x: 1, y: 1))
        XCTAssertEqual(model.resizePointer, CGPoint(x: 15, y: 20))
    }

    func testEscapePutsTheSizeBackAndSavesNothing() {
        model.resizeSpot("c", by: down)

        _ = model.handleKey(ActionKey(name: "escape"))
        model.dropResize()

        XCTAssertTrue(model.isArranging)
        XCTAssertNil(model.resize)
        XCTAssertEqual(model.placements[2].size, .wide)
        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 1, column: 2))
        XCTAssertNil(savedSize)
    }

    func testAReleaseAtTheSameSizeSavesNothing() {
        model.resizeSpot("c", by: CGSize(width: 5, height: 5))

        model.dropResize()

        XCTAssertNil(model.resize)
        XCTAssertNil(savedSize)
    }

    func testMoreColumnsWidenThePanelAtBothSidesAndKeepEachWidthsOwnCells() async {
        model.moveSpot("d", to: PanelCell(row: 4, column: 3))

        model.set(columns: 8)
        defer { model.panel = PanelLayout() }

        XCTAssertEqual(files.config.read().panel, PanelLayout(columns: 8))
        XCTAssertEqual(SpotTokens.panelWidth, SpotTokens.width(columns: 8))
        XCTAssertEqual(cells, [PanelCell(row: 0, column: 0), PanelCell(row: 0, column: 2), PanelCell(row: 0, column: 4), PanelCell(row: 0, column: 6)])
        model.moveSpot("a", to: PanelCell(row: 3, column: 6))
        model.set(columns: 4)
        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 4, column: 3))
        XCTAssertEqual(place(of: "a").cell, row0)
    }

    private var pointOnPanel: PointerTarget {
        .panel(CGPoint(x: model.placements[0].rect.midX, y: model.placements[0].rect.midY))
    }

    func testThePanelEndsAtItsLastRowAndEditingShowsAllSevenRows() {
        let rows = SpotPlacement.height(of: model.placements)
        XCTAssertEqual(model.panelHeight, SpotTokens.contentHeight(panelHeight: model.panel.height))

        model.endArranging()

        XCTAssertEqual(model.panelHeight, SpotTokens.contentHeight(panelHeight: rows))
    }

    func testAHeldCommandAloneStartsNoEditing() {
        model.endArranging()

        model.hold([.command])

        XCTAssertFalse(model.isArranging)
    }

    func testAPointerMoveOverThePanelWithCommandHeldStartsEditingAndTheReleaseEndsIt() {
        model.endArranging()
        let placements = model.placements

        model.hold([.command])
        model.point(at: pointOnPanel)

        XCTAssertTrue(model.isArranging)
        XCTAssertEqual(model.placements, placements)
        model.hold([])
        XCTAssertFalse(model.isArranging)
    }

    func testACommandReleasedDuringADragEndsEditingOnceTheCardLands() {
        model.endArranging()
        host.heldEnds = []
        model.hold([.command])
        model.point(at: pointOnPanel)
        let translation = move("d", to: PanelCell(row: 3, column: 0))
        model.dragSpot("d", by: translation)

        model.hold([])
        XCTAssertTrue(model.isArranging)
        model.dropSpot(by: translation)
        XCTAssertTrue(model.isArranging)
        host.heldEnds?.forEach { $0() }

        XCTAssertFalse(model.isArranging)
        XCTAssertEqual(place(of: "d").cell, PanelCell(row: 3, column: 0))
    }

    func testArrangeStaysWhenCommandIsReleased() {
        model.endArranging()
        model.arrange()

        model.hold([.command])
        model.hold([])

        XCTAssertTrue(model.isArranging)
    }

    func testACommandHeldOverThePanelWhileASearchShowsStartsNoEditing() {
        model.endArranging()
        model.query = "a"

        model.hold([.command])
        model.point(at: pointOnPanel)

        XCTAssertFalse(model.isArranging)
    }

    private func fillThePanel() async throws {
        model.endArranging()
        for index in 0..<26 {
            try "#!/bin/sh\n".writeScript(to: spots.spotFile("x\(index)"))
        }
        try await model.reloadOnPanel()
        model.arrange()
    }

    func testALiveDragStillPushesWhenASpotIsLeftOut() async throws {
        try await fillThePanel()
        XCTAssertFalse(model.leftOut.isEmpty)
        let first = order[0]
        let last = order[order.count - 1]
        let start = place(of: first).cell

        model.dragSpot(last, by: move(last, to: start))

        XCTAssertEqual(place(of: last).cell, start)
        XCTAssertNotEqual(place(of: first).cell, start)
    }

    func testAReloadDuringADragDropsTheDrag() async throws {
        model.dragSpot("d", by: move("d", to: row0))
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("e"))

        try await model.reloadOnPanel()
        model.dropSpot(by: move("d", to: row0))

        XCTAssertNil(model.drag)
        XCTAssertNotEqual(files.config.read().arrangement.cells(of: "a")?[4], PanelCell(row: 0, column: 1))
    }

    func testAColumnSwitchDuringADragDropsTheDrag() {
        model.dragSpot("d", by: move("d", to: row0))

        model.set(columns: 8)
        defer { model.panel = PanelLayout() }

        XCTAssertNil(model.drag)
    }

    func testAKeyWithCommandEndsTheEditOfAHeldCommandAndAnotherMoveStartsNone() {
        model.endArranging()
        model.hold([.command])
        model.point(at: pointOnPanel)
        XCTAssertTrue(model.isArranging)

        _ = model.handleKey(ActionKey(name: "s", isCommand: true))

        XCTAssertFalse(model.isArranging)
        XCTAssertNil(files.config.read().arrangement.size(of: "a"))
        model.point(at: pointOnPanel)
        XCTAssertFalse(model.isArranging)
        model.hold([])
        model.hold([.command])
        model.point(at: pointOnPanel)
        XCTAssertTrue(model.isArranging)
    }

    func testAHideForgetsAHeldCommand() {
        model.endArranging()
        model.hold([.command])

        model.panelWillHide()
        model.point(at: pointOnPanel)

        XCTAssertFalse(model.isArranging)
    }

    func testTheFreeCellsAreKeptForTheSlotsToDraw() {
        XCTAssertEqual(model.freeCells.count, 4 * SpotTokens.rows - 7)
    }

    func testAPanelThatHidesEndsTheResize() {
        model.resizeSpot("c", by: down)

        model.panelWillHide()

        XCTAssertNil(model.resize)
    }

    func testTheMinusTakesASpotOfTheSpotsFolderOffThePanelAndKeepsItOn() async {
        model.takeOffPanel("a")

        XCTAssertEqual(order, ["b", "c", "d"])
        XCTAssertEqual(offInConfig, ["a"])
        XCTAssertTrue(model.entries.contains { $0.id == "a" })
        let shown = await savedCells()
        XCTAssertEqual(shown.keys.sorted(), ["b", "c", "d"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.spotFile("a").path))
    }

    func testTheMinusTakesACoreSpotOffThePanelAndKeepsItOn() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("timer.spot/timer.sh"))
        try model.files.config.pin("timer", on: true)
        try await model.reloadOnPanel()
        XCTAssertTrue(order.contains("timer"))

        model.takeOffPanel("timer")

        XCTAssertFalse(order.contains("timer"))
        XCTAssertEqual(model.files.config.read().arrangement.isOnPanel(of: "timer"), false)
        XCTAssertTrue(model.entries.contains { $0.id == "timer" })
    }

    func testACardReleasedOverTheStoresWindowTurnsItsSpotOff() {
        let translation = move("a", to: PanelCell(row: 0, column: 1))
        model.dragSpot("a", by: translation)
        host.isPointerOverWindow = true

        model.dropSpot(by: translation)

        XCTAssertFalse(order.contains("a"))
        XCTAssertEqual(offInConfig, ["a"])
    }

    func testNoCardLiftsOutsideEditSpots() {
        model.endArranging()

        model.dragSpot("d", by: move("d", to: row0))
        model.resizeSpot("c", by: down)

        XCTAssertNil(model.drag)
        XCTAssertNil(model.resize)
        XCTAssertEqual(order, ["a", "b", "c", "d"])
        XCTAssertEqual(model.placements[2].size, .wide)
    }
}
