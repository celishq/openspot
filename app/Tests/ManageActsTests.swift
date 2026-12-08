import XCTest
@testable import OpenspotCore

@MainActor
final class ManageActsTests: PanelCase {
    private let down = ActionKey(name: "down")
    private let space = ActionKey(name: " ")

    override var trash: @Sendable (URL) throws -> Void {
        let trash = folder.appendingPathComponent("trash", isDirectory: true)
        return { url in
            try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }
    }

    private var manage: ManageBook {
        model.manage
    }

    private var offPanel: [String] {
        manage.installed.filter(\.isOffPanel).map(\.id)
    }

    private func arrange(offPanel: [String] = []) async throws {
        for name in ["alpha", "beta", "gamma"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        for name in offPanel {
            _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: name) }
        }
        await model.reload()
        model.arrange()
    }

    func testCommandClickAddsARowShiftClickPicksARangeAndAClickPicksOne() async throws {
        try await arrange()

        model.togglePick("gamma")

        XCTAssertEqual(manage.marked, ["alpha", "gamma"])
        XCTAssertEqual(manage.picked, "gamma")
        XCTAssertEqual(manage.choice.count, 2)
        model.extendPick(to: "alpha")
        XCTAssertEqual(manage.marked, ["alpha", "beta", "gamma"])
        XCTAssertEqual(manage.picked, "alpha")
        model.togglePick("beta")
        XCTAssertEqual(manage.marked, ["alpha", "gamma"])
        model.pick("beta")
        XCTAssertEqual(manage.marked, [])
        XCTAssertEqual(manage.chosen, ["beta"])
        XCTAssertEqual(manage.choice.count, 1)
    }

    func testManyPickedSpotsLeaveAndJoinThePanelAtOnce() async throws {
        try await arrange()
        model.togglePick("beta")

        XCTAssertTrue(manage.choice.removes)
        XCTAssertFalse(manage.choice.adds)
        XCTAssertTrue(manage.choice.trashes)
        model.removeChosenFromPanel()

        XCTAssertEqual(offPanel, ["alpha", "beta"])
        XCTAssertTrue(manage.choice.adds)
        model.addChosenToPanel()
        XCTAssertEqual(offPanel, [])
    }

    func testMoveToTrashTakesEachPickedSpotThatYouCanRemove() async throws {
        try await arrange()
        model.togglePick("beta")

        model.trashChosen()

        XCTAssertFalse(model.hasSpot("alpha"))
        XCTAssertFalse(model.hasSpot("beta"))
    }

    func testCommandOneAndTwoShowSettingsAndAboutAndCommandDeleteMovesThePickedSpotToTheTrash() async throws {
        try await arrange()
        model.pick("beta")

        XCTAssertTrue(model.handleKey(ActionKey(name: "2", isCommand: true)))
        XCTAssertEqual(manage.tab, .about)
        XCTAssertTrue(model.handleKey(ActionKey(name: "1", isCommand: true)))
        XCTAssertEqual(manage.tab, .settings)
        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace", isCommand: true)))
        XCTAssertFalse(model.hasSpot("beta"))
    }

    func testASpotThatComesWithOpenspotCannotBeMovedToTheTrash() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: core.spotFile("cups"), toml: "title = 'Cups'")
        try await arrange()
        try XCTUnwrap(manage.installed.first { $0.id == "cups" })

        model.pick("cups")
        model.togglePick("alpha")

        XCTAssertEqual(manage.choice.count, 2)
        XCTAssertFalse(manage.choice.trashes)
    }

    func testARightClickOnARowOpensTheMenuOfItsCardGrownFromTheRow() async throws {
        try await arrange()
        let row = CGRect(x: 600, y: 200, width: 260, height: 44)
        manage.keep(row: "beta", at: row)

        model.openRowMenu(at: CGPoint(x: row.midX, y: row.midY))

        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertNil(model.menuTarget?.item)
        XCTAssertEqual(model.menuCard, row)
    }

    func testARightClickOpensTheMenuAtThePointerUnderItsRow() async throws {
        try await arrange()
        let row = CGRect(x: 10, y: 200, width: 260, height: 44)
        manage.keep(row: "beta", at: row)
        manage.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        let pointer = CGPoint(x: 120, y: row.midY)

        model.openRowMenu(at: pointer)

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.minX, pointer.x)
        XCTAssertEqual(frame.rect.minY, row.maxY + SpotTokens.placeGap)
        XCTAssertFalse(frame.rect.intersects(row))
    }

    func testARightClickOnARowLowInTheWindowOpensTheMenuOverTheRow() async throws {
        try await arrange()
        let row = CGRect(x: 10, y: 820, width: 260, height: 44)
        manage.keep(row: "beta", at: row)
        manage.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))

        model.openRowMenu(at: CGPoint(x: 120, y: row.midY))

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.maxY, row.minY - SpotTokens.placeGap)
        XCTAssertEqual(frame.stillEdge, .bottom)
    }

    func testTheActionsButtonOpensTheMenuUnderItsToolbarAtTheClickWithinTheWindow() async throws {
        try await arrange()
        manage.keep(row: "beta", at: CGRect(x: 10, y: 200, width: 260, height: 44))
        manage.keep(panelOrigin: CGPoint(x: 900, y: 40))
        manage.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.pick("beta")
        let click = CGPoint(x: 1380 - 900, y: 26 - 40)

        model.showPickedMenu(at: click)

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.minY, SpotTokens.manageToolbar - 40 + SpotTokens.placeGap)
        XCTAssertEqual(frame.rect.maxX, click.x)
        XCTAssertTrue(try XCTUnwrap(manage.bounds).contains(frame.rect))
    }

    func testCommandKAfterARightClickOpensTheMenuFromTheRowAgain() async throws {
        try await arrange()
        let row = CGRect(x: 10, y: 200, width: 260, height: 44)
        manage.keep(row: "beta", at: row)
        manage.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.openRowMenu(at: CGPoint(x: 120, y: row.midY))
        model.closeMenu()

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.minX, row.minX)
    }

    func testARowKeptInTheWindowMeetsAPointOnThePanelWhereverThePanelLies() async throws {
        try await arrange()
        let row = CGRect(x: 600, y: 200, width: 260, height: 44)
        manage.keep(row: "beta", at: row)
        manage.keep(panelOrigin: CGPoint(x: 900, y: -40))

        model.openRowMenu(at: CGPoint(x: row.midX - 900, y: row.midY + 40))

        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertEqual(model.menuCard, row.offsetBy(dx: -900, dy: 40))
    }

    func testCommandKWithTheListFocusedOpensTheMenuOfThePickedRow() async throws {
        try await arrange()
        let row = CGRect(x: 600, y: 250, width: 260, height: 44)
        manage.keep(row: "beta", at: row)
        model.pick("beta")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertEqual(model.menuCard, row)
    }

    func testArrowsMoveThePickOnlyWhileTheListHasFocus() async throws {
        try await arrange()
        model.pick("alpha")

        XCTAssertTrue(model.handleKey(down))
        XCTAssertEqual(manage.picked, "beta")
        model.tap("alpha")
        XCTAssertEqual(manage.picked, "alpha")
        _ = model.handleKey(down)
        XCTAssertEqual(manage.picked, "alpha")
    }

    func testSpaceTakesThePickedSpotOffThePanelAndPutsItBack() async throws {
        try await arrange()
        model.pick("beta")

        XCTAssertTrue(model.handleKey(space))
        XCTAssertEqual(offPanel, ["beta"])
        XCTAssertTrue(model.handleKey(space))
        XCTAssertEqual(offPanel, [])
    }

    func testThePanelButtonOfThePickedSpotSaysWhatItsClickDoesAndDoesIt() async throws {
        try await arrange()
        model.pick("beta")

        XCTAssertEqual(manage.pickedItem?.panelAct, .remove)
        XCTAssertEqual(ManagePanelAct.remove.title, "Remove from Panel")
        model.switchPickedPanel()
        XCTAssertEqual(offPanel, ["beta"])
        XCTAssertEqual(manage.pickedItem?.panelAct, .add)
        XCTAssertEqual(ManagePanelAct.add.title, "Add to Panel")
        model.switchPickedPanel()
        XCTAssertEqual(offPanel, [])
        model.pick(SpotsModel.item(of: .general))
        XCTAssertNil(manage.pickedItem?.panelAct)
    }

    func testPointingAtARowTellsOnlyTheReaderOfTheLight() async throws {
        try await arrange()
        nonisolated(unsafe) var isListTold = false
        nonisolated(unsafe) var isLightTold = false
        withObservationTracking {
            _ = manage.items
            _ = manage.picked
            _ = manage.pickedItem
            _ = manage.chosen
            _ = manage.choice
            _ = manage.tab
        } onChange: { isListTold = true }
        withObservationTracking { _ = manage.light.spot } onChange: { isLightTold = true }

        model.pointRow("beta", isIn: true)

        XCTAssertTrue(isLightTold)
        XCTAssertFalse(isListTold)
        XCTAssertEqual(manage.light.spot, "beta")
        XCTAssertEqual(manage.picked, "alpha")
        model.pointRow("alpha", isIn: true)
        model.pointRow("beta", isIn: false)
        XCTAssertEqual(manage.light.spot, "alpha")
    }

    func testPointingAtAnOffPanelRowLightsTheCellsWhereAddToPanelPutsIt() async throws {
        try await arrange(offPanel: ["gamma"])

        model.pointRow("gamma", isIn: true)

        let lit = Set(manage.light.cells)
        XCTAssertFalse(lit.isEmpty)
        model.addToPanel("gamma")
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "gamma" })
        let placement = try XCTUnwrap(model.placements.first { $0.index == index })
        let placed = Set((0..<placement.size.rows).flatMap { row in
            (0..<placement.size.columns).map { PanelCell(row: placement.row + row, column: placement.column + $0) }
        })
        XCTAssertEqual(lit, placed)
    }

    func testPointingAtACardSelectsItAsThePanelDoesAndLeavesThePickAndItsPage() async throws {
        try await arrange()
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "beta" })
        let rect = try XCTUnwrap(model.placements.first { $0.index == index }).rect
        let page = model.settingsBook.page

        model.point(at: .panel(CGPoint(x: rect.midX, y: rect.midY)))

        XCTAssertEqual(model.selected, index)
        XCTAssertNil(manage.light.spot)
        XCTAssertEqual(manage.picked, "alpha")
        XCTAssertEqual(model.settingsBook.page, page)
    }
}
